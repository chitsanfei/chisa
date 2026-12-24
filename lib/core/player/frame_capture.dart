import 'dart:io';
import 'dart:typed_data';

import 'package:fvp/fvp.dart';
import 'package:gal/gal.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

/// 截图结果：成功 / 无相簿权限 / 当前源或平台不支持 / 失败。
enum FrameCaptureStatus { saved, permissionDenied, unsupported, failed }

class FrameCaptureResult {
  const FrameCaptureResult(this.status, {this.pngBytes});

  final FrameCaptureStatus status;

  /// 编码后的 PNG 字节；成功或权限被拒时可用于预览，临时文件在返回前已清理。
  final Uint8List? pngBytes;

  bool get isSaved => status == FrameCaptureStatus.saved;
}

class RawFrame {
  const RawFrame({
    required this.width,
    required this.height,
    required this.rgba,
  });

  final int width;
  final int height;
  final Uint8List rgba;
}

typedef RawFrameCapture = Future<RawFrame?> Function(
  VideoPlayerController controller,
);
typedef GalleryPermissionCheck = Future<bool> Function();

/// 从正在播放的**单一来源**抓取真实解码帧并保存到系统相簿。
///
/// - 帧来自 FVP/libmdk 的 `snapshot()`（当前渲染帧 RGBA），不是 Widget 截屏；
/// - 网络源与本地离线文件一样处理，截的是当前 `VideoPlayerController` 的帧；
/// - 不做跨清晰度/跨来源拼接；DRM、`tunnel` 直通或硬件读回失败时 `snapshot()`
///   返回空，按「不支持」处理，不会回退成黑图；
/// - Android / iOS 通过 `gal` 写入相簿：Android 10+ 无需存储权限，Android 9 及
///   以下需要 `WRITE_EXTERNAL_STORAGE`；iOS 需要 `NSPhotoLibraryAddUsageDescription`。
/// - 同一时间只允许一次截图，避免连续点击叠加占用内存；
/// - 写到临时目录的 PNG 在成功、权限被拒、保存失败或写入失败后都会删除，
///   不遗留在缓存里；返回结果不再暴露已删除的临时路径；
/// - FVP 0.41.0 的 Dart 层契约是 RGBA、row-major，但底层 `stride` 可能因对齐
///   大于 width × 4。本服务按返回字节数推断 stride（必须整行对齐且不小于
///   width × 4），按行裁剪填充后编码 PNG；通道顺序按 RGBA 处理。
class FrameCaptureService {
  FrameCaptureService({
    RawFrameCapture? captureRaw,
    GalleryPermissionCheck? checkGalleryPermission,
    Future<void> Function(String path)? putImage,
    Future<Directory> Function()? resolveTempDirectory,
    Future<void> Function(File file, Uint8List bytes)? writeTempFile,
    this.supportedOverride,
    DateTime Function()? clock,
  }) : _captureRaw = captureRaw ?? _captureRenderedFrame,
       _checkGalleryPermission = checkGalleryPermission ?? _requestGallery,
       _putImage = putImage ?? _putImageToGallery,
       _resolveTempDirectory = resolveTempDirectory ?? getTemporaryDirectory,
       _writeTempFile = writeTempFile ?? _writeTempPng,
       _clock = clock ?? DateTime.now;

  final RawFrameCapture _captureRaw;
  final GalleryPermissionCheck _checkGalleryPermission;
  final Future<void> Function(String path) _putImage;
  final Future<Directory> Function() _resolveTempDirectory;
  final Future<void> Function(File file, Uint8List bytes) _writeTempFile;
  final bool? supportedOverride;
  final DateTime Function() _clock;

  /// 输出分辨率上限：1080p，和播放器纹理上限一致，避免大帧编码 OOM。
  static const int maxWidth = 1920;
  static const int maxHeight = 1080;

  bool _busy = false;

  bool get _supported =>
      supportedOverride ?? (Platform.isAndroid || Platform.isIOS);

  Future<FrameCaptureResult> captureAndSave(
    VideoPlayerController controller,
  ) async {
    if (_busy) return const FrameCaptureResult(FrameCaptureStatus.failed);
    if (!_supported) {
      return const FrameCaptureResult(FrameCaptureStatus.unsupported);
    }
    final value = controller.value;
    if (!value.isInitialized ||
        value.hasError ||
        controller.dataSource.isEmpty) {
      return const FrameCaptureResult(FrameCaptureStatus.failed);
    }

    _busy = true;
    File? tempFile;
    try {
      final frame = await _captureRaw(controller);
      if (frame == null || frame.width <= 0 || frame.height <= 0) {
        return const FrameCaptureResult(FrameCaptureStatus.unsupported);
      }
      final stride = _resolveStride(frame);
      if (stride == null) {
        return const FrameCaptureResult(FrameCaptureStatus.unsupported);
      }

      final image = img.Image.fromBytes(
        width: frame.width,
        height: frame.height,
        bytes: frame.rgba.buffer,
        bytesOffset: frame.rgba.offsetInBytes,
        rowStride: stride,
        numChannels: 4,
        order: img.ChannelOrder.rgba,
      );
      final png = Uint8List.fromList(img.encodePng(image));

      final temp = await _resolveTempDirectory();
      final dir = Directory(
        '${temp.path}${Platform.pathSeparator}chisa_frames',
      );
      if (!await dir.exists()) await dir.create(recursive: true);
      final stamp = _clock();
      String two(int value) => value.toString().padLeft(2, '0');
      String three(int value) => value.toString().padLeft(3, '0');
      final name =
          'chisa_${stamp.year}${two(stamp.month)}${two(stamp.day)}_'
          '${two(stamp.hour)}${two(stamp.minute)}${two(stamp.second)}_'
          '${three(stamp.millisecond)}.png';
      final file = File('${dir.path}${Platform.pathSeparator}$name');
      // 先登记再写入：即使只写了一半就抛错，finally 也能删掉残留文件。
      tempFile = file;
      await _writeTempFile(file, png);

      if (!await _checkGalleryPermission()) {
        return FrameCaptureResult(
          FrameCaptureStatus.permissionDenied,
          pngBytes: png,
        );
      }
      await _putImage(file.path);
      return FrameCaptureResult(FrameCaptureStatus.saved, pngBytes: png);
    } on GalException catch (error) {
      if (error.type == GalExceptionType.permissionDenied) {
        return const FrameCaptureResult(FrameCaptureStatus.permissionDenied);
      }
      return const FrameCaptureResult(FrameCaptureStatus.failed);
    } on StateError {
      // 非 FVP 平台（桌面 / 测试 / 注册失败）没有 snapshot 扩展。
      return const FrameCaptureResult(FrameCaptureStatus.unsupported);
    } catch (_) {
      return const FrameCaptureResult(FrameCaptureStatus.failed);
    } finally {
      _busy = false;
      // 相簿已经拿到副本（或权限被拒），临时帧文件不留在缓存目录里。
      if (tempFile != null) {
        try {
          if (await tempFile.exists()) await tempFile.delete();
          final dir = tempFile.parent;
          if (await dir.exists() && await dir.list().isEmpty) {
            await dir.delete();
          }
        } catch (_) {
          // 清理失败不影响截图结果，系统缓存目录会被回收。
        }
      }
    }
  }

  static Future<RawFrame?> _captureRenderedFrame(
    VideoPlayerController controller,
  ) async {
    var width = 0;
    var height = 0;
    try {
      final info = controller.getMediaInfo();
      final video = info?.video;
      if (video != null && video.isNotEmpty) {
        width = video.first.codec.width;
        height = video.first.codec.height;
      }
    } catch (_) {
      // 非 FVP 实现没有 getMediaInfo；交给下方尺寸兜底后再抛 StateError。
    }
    if (width <= 0 || height <= 0) {
      final size = controller.value.size;
      width = size.width.round();
      height = size.height.round();
    }
    if (width <= 0 || height <= 0) return null;

    var targetWidth = width;
    var targetHeight = height;
    if (targetWidth > maxWidth || targetHeight > maxHeight) {
      final scaleX = maxWidth / targetWidth;
      final scaleY = maxHeight / targetHeight;
      final scale = scaleX < scaleY ? scaleX : scaleY;
      targetWidth = (targetWidth * scale).floor().clamp(1, maxWidth);
      targetHeight = (targetHeight * scale).floor().clamp(1, maxHeight);
    }

    final rgba = await controller.snapshot(
      width: targetWidth,
      height: targetHeight,
    );
    if (rgba == null) return null;
    return RawFrame(width: targetWidth, height: targetHeight, rgba: rgba);
  }

  /// 按返回字节数推断行跨度：FVP 原生回调传回 `stride * height` 字节，但
  /// Dart 层不单独暴露 stride；若每行有对齐填充，需要按行裁剪后才能编码。
  static int? _resolveStride(RawFrame frame) {
    final rowBytes = frame.width * 4;
    final minBytes = rowBytes * frame.height;
    final length = frame.rgba.length;
    if (length < minBytes) return null;
    if (length == minBytes) return rowBytes;
    if (length % frame.height != 0) return null;
    final stride = length ~/ frame.height;
    return stride >= rowBytes ? stride : null;
  }

  static Future<void> _writeTempPng(File file, Uint8List bytes) {
    return file.writeAsBytes(bytes, flush: true);
  }

  static Future<bool> _requestGallery() async {
    if (await Gal.hasPermission()) return true;
    return Gal.requestPermission();
  }

  static Future<void> _putImageToGallery(String path) {
    return Gal.putImage(path);
  }
}
