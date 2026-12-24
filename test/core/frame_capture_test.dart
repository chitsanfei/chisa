import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:chisa/core/player/frame_capture.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:video_player/video_player.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late VideoPlayerPlatform original;

  setUp(() {
    original = VideoPlayerPlatform.instance;
  });

  tearDown(() {
    VideoPlayerPlatform.instance = original;
  });

  // 2x2 RGBA：左上红、右上半透明绿、左下蓝、右下半透明白。
  // 用来验证 snapshot 的 RGBA 通道顺序、alpha、行优先（row-major）布局。
  final frameBytes = Uint8List.fromList([
    255, 0, 0, 255, // (0,0) red
    0, 255, 0, 128, // (1,0) green, half alpha
    0, 0, 255, 255, // (0,1) blue
    255, 255, 255, 64, // (1,1) white, quarter alpha
  ]);

  test('把当前帧 RGBA 编码为 PNG、保存到相簿，并在保存后删除临时文件', () async {
    VideoPlayerPlatform.instance = _InitializedPlatform();
    final controller = VideoPlayerController.networkUrl(
      Uri.parse('https://cdn.test/video-720p.mp4'),
    );
    await controller.initialize();
    addTearDown(controller.dispose);

    final temp = await Directory.systemTemp.createTemp('chisa-frame-test-');
    addTearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });
    String? savedPath;
    bool? fileExistedDuringSave;
    Uint8List? savedBytes;
    final service = FrameCaptureService(
      supportedOverride: true,
      captureRaw: (_) async => RawFrame(width: 2, height: 2, rgba: frameBytes),
      resolveTempDirectory: () async => temp,
      checkGalleryPermission: () async => true,
      putImage: (path) async {
        savedPath = path;
        final file = File(path);
        fileExistedDuringSave = await file.exists();
        savedBytes = await file.readAsBytes();
      },
      clock: () => DateTime(2026, 12, 24, 12, 34, 56, 789),
    );

    final result = await service.captureAndSave(controller);

    expect(result.status, FrameCaptureStatus.saved);
    expect(result.isSaved, isTrue);
    expect(savedPath, endsWith('chisa_20261224_123456_789.png'));
    expect(fileExistedDuringSave, isTrue);
    expect(savedBytes, isNotNull);
    expect(savedBytes!.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
    expect(result.pngBytes, isNotNull);
    // 临时帧文件在保存完成后被清理，缓存目录里不残留截图。
    expect(File(savedPath!).existsSync(), isFalse);
    expect(Directory('${temp.path}/chisa_frames').existsSync(), isFalse);

    final decoded = img.decodePng(result.pngBytes!)!;
    expect(decoded.width, 2);
    expect(decoded.height, 2);
    final topLeft = decoded.getPixel(0, 0);
    expect([topLeft.r, topLeft.g, topLeft.b, topLeft.a], [255, 0, 0, 255]);
    final topRight = decoded.getPixel(1, 0);
    expect([topRight.r, topRight.g, topRight.b, topRight.a], [0, 255, 0, 128]);
    final bottomLeft = decoded.getPixel(0, 1);
    expect(
      [bottomLeft.r, bottomLeft.g, bottomLeft.b, bottomLeft.a],
      [0, 0, 255, 255],
    );
    final bottomRight = decoded.getPixel(1, 1);
    expect(
      [bottomRight.r, bottomRight.g, bottomRight.b, bottomRight.a],
      [255, 255, 255, 64],
    );
  });

  test('相簿权限被拒时返回 permissionDenied，不调用保存并清理临时文件', () async {
    VideoPlayerPlatform.instance = _InitializedPlatform();
    final controller = VideoPlayerController.networkUrl(
      Uri.parse('https://cdn.test/video-720p.mp4'),
    );
    await controller.initialize();
    addTearDown(controller.dispose);

    final temp = await Directory.systemTemp.createTemp('chisa-frame-test-');
    addTearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });
    var putCalled = false;
    final service = FrameCaptureService(
      supportedOverride: true,
      captureRaw: (_) async => RawFrame(width: 2, height: 2, rgba: frameBytes),
      resolveTempDirectory: () async => temp,
      checkGalleryPermission: () async => false,
      putImage: (_) async => putCalled = true,
    );

    final result = await service.captureAndSave(controller);

    expect(result.status, FrameCaptureStatus.permissionDenied);
    expect(putCalled, isFalse);
    expect(Directory('${temp.path}/chisa_frames').existsSync(), isFalse);
  });

  test('非移动平台 / 无 FVP 帧返回 unsupported，不写文件', () async {
    VideoPlayerPlatform.instance = _InitializedPlatform();
    final controller = VideoPlayerController.networkUrl(
      Uri.parse('https://cdn.test/video-720p.mp4'),
    );
    await controller.initialize();
    addTearDown(controller.dispose);

    var captured = false;
    final desktop = FrameCaptureService(
      supportedOverride: false,
      captureRaw: (_) async {
        captured = true;
        return null;
      },
    );
    expect(
      (await desktop.captureAndSave(controller)).status,
      FrameCaptureStatus.unsupported,
    );
    expect(captured, isFalse);

    final temp = await Directory.systemTemp.createTemp('chisa-frame-test-');
    addTearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });
    final noFrame = FrameCaptureService(
      supportedOverride: true,
      captureRaw: (_) async => null,
      resolveTempDirectory: () async => temp,
      checkGalleryPermission: () async => true,
      putImage: (_) async {},
    );
    expect(
      (await noFrame.captureAndSave(controller)).status,
      FrameCaptureStatus.unsupported,
    );
    expect(Directory('${temp.path}/chisa_frames').existsSync(), isFalse);
  });

  test('行跨度大于 width×4 时按推断 stride 裁剪编码，不把填充写进画面', () async {
    VideoPlayerPlatform.instance = _InitializedPlatform();
    final controller = VideoPlayerController.networkUrl(
      Uri.parse('https://cdn.test/video-720p.mp4'),
    );
    await controller.initialize();
    addTearDown(controller.dispose);

    final temp = await Directory.systemTemp.createTemp('chisa-frame-test-');
    addTearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });
    // 2x2，每行实际 12 字节：8 字节像素 + 4 字节对齐填充。
    final padded = Uint8List.fromList([
      255,
      0,
      0,
      255,
      0,
      255,
      0,
      128,
      1,
      2,
      3,
      4,
      0,
      0,
      255,
      255,
      255,
      255,
      255,
      64,
      5,
      6,
      7,
      8,
    ]);
    final service = FrameCaptureService(
      supportedOverride: true,
      captureRaw: (_) async => RawFrame(width: 2, height: 2, rgba: padded),
      resolveTempDirectory: () async => temp,
      checkGalleryPermission: () async => true,
      putImage: (_) async {},
    );

    final result = await service.captureAndSave(controller);

    expect(result.status, FrameCaptureStatus.saved);
    final decoded = img.decodePng(result.pngBytes!)!;
    expect(decoded.width, 2);
    expect(decoded.height, 2);
    final topLeft = decoded.getPixel(0, 0);
    expect([topLeft.r, topLeft.g, topLeft.b, topLeft.a], [255, 0, 0, 255]);
    final bottomRight = decoded.getPixel(1, 1);
    expect(
      [bottomRight.r, bottomRight.g, bottomRight.b, bottomRight.a],
      [255, 255, 255, 64],
    );
    expect(Directory('${temp.path}/chisa_frames').existsSync(), isFalse);
  });

  test('字节数无法形成完整 stride 行时返回 unsupported', () async {
    VideoPlayerPlatform.instance = _InitializedPlatform();
    final controller = VideoPlayerController.networkUrl(
      Uri.parse('https://cdn.test/video-720p.mp4'),
    );
    await controller.initialize();
    addTearDown(controller.dispose);

    final temp = await Directory.systemTemp.createTemp('chisa-frame-test-');
    addTearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });
    final service = FrameCaptureService(
      supportedOverride: true,
      captureRaw: (_) async =>
          RawFrame(width: 2, height: 2, rgba: Uint8List(17)),
      resolveTempDirectory: () async => temp,
      checkGalleryPermission: () async => true,
      putImage: (_) async {},
    );

    expect(
      (await service.captureAndSave(controller)).status,
      FrameCaptureStatus.unsupported,
    );
    expect(Directory('${temp.path}/chisa_frames').existsSync(), isFalse);
  });

  test('临时 PNG 只写了一半就失败时也删除残留文件与目录', () async {
    VideoPlayerPlatform.instance = _InitializedPlatform();
    final controller = VideoPlayerController.networkUrl(
      Uri.parse('https://cdn.test/video-720p.mp4'),
    );
    await controller.initialize();
    addTearDown(controller.dispose);

    final temp = await Directory.systemTemp.createTemp('chisa-frame-test-');
    addTearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });
    String? attemptedPath;
    final service = FrameCaptureService(
      supportedOverride: true,
      captureRaw: (_) async => RawFrame(width: 2, height: 2, rgba: frameBytes),
      resolveTempDirectory: () async => temp,
      writeTempFile: (file, bytes) async {
        attemptedPath = file.path;
        await file.writeAsBytes(bytes.sublist(0, 4));
        throw const FileSystemException('simulated disk full');
      },
      checkGalleryPermission: () async => true,
      putImage: (_) async {},
      clock: () => DateTime(2026, 12, 24, 12, 34, 56, 789),
    );

    final result = await service.captureAndSave(controller);

    expect(result.status, FrameCaptureStatus.failed);
    expect(attemptedPath, isNotNull);
    expect(File(attemptedPath!).existsSync(), isFalse);
    expect(Directory('${temp.path}/chisa_frames').existsSync(), isFalse);
  });

  test('写入相簿抛错时返回 failed 并清理临时文件', () async {
    VideoPlayerPlatform.instance = _InitializedPlatform();
    final controller = VideoPlayerController.networkUrl(
      Uri.parse('https://cdn.test/video-720p.mp4'),
    );
    await controller.initialize();
    addTearDown(controller.dispose);

    final temp = await Directory.systemTemp.createTemp('chisa-frame-test-');
    addTearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });
    String? attemptedPath;
    final service = FrameCaptureService(
      supportedOverride: true,
      captureRaw: (_) async => RawFrame(width: 2, height: 2, rgba: frameBytes),
      resolveTempDirectory: () async => temp,
      checkGalleryPermission: () async => true,
      putImage: (path) async {
        attemptedPath = path;
        throw Exception('gallery write failed');
      },
      clock: () => DateTime(2026, 12, 24, 12, 34, 56, 789),
    );

    final result = await service.captureAndSave(controller);

    expect(result.status, FrameCaptureStatus.failed);
    expect(attemptedPath, isNotNull);
    expect(File(attemptedPath!).existsSync(), isFalse);
    expect(Directory('${temp.path}/chisa_frames').existsSync(), isFalse);
  });

  test('未初始化控制器返回 failed；并发调用只放行一次', () async {
    VideoPlayerPlatform.instance = _InitializedPlatform();
    final pending = Completer<RawFrame?>();
    final temp = await Directory.systemTemp.createTemp('chisa-frame-test-');
    addTearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });
    final service = FrameCaptureService(
      supportedOverride: true,
      captureRaw: (_) => pending.future,
      resolveTempDirectory: () async => temp,
      checkGalleryPermission: () async => true,
      putImage: (_) async {},
    );

    final uninitialized = VideoPlayerController.networkUrl(
      Uri.parse('https://cdn.test/video-720p.mp4'),
    );
    addTearDown(uninitialized.dispose);
    expect(
      (await service.captureAndSave(uninitialized)).status,
      FrameCaptureStatus.failed,
    );

    final controller = VideoPlayerController.networkUrl(
      Uri.parse('https://cdn.test/video-720p.mp4'),
    );
    await controller.initialize();
    addTearDown(controller.dispose);

    final first = service.captureAndSave(controller);
    final second = await service.captureAndSave(controller);
    expect(second.status, FrameCaptureStatus.failed);
    pending.complete(RawFrame(width: 2, height: 2, rgba: frameBytes));
    expect((await first).status, FrameCaptureStatus.saved);
  });
}

class _InitializedPlatform extends VideoPlayerPlatform {
  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async => 1;

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) async* {
    yield VideoEvent(
      eventType: VideoEventType.initialized,
      duration: const Duration(minutes: 1),
      size: const Size(640, 360),
      rotationCorrection: 0,
    );
  }

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> play(int playerId) async {}

  @override
  Future<void> pause(int playerId) async {}

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<void> seekTo(int playerId, Duration position) async {}

  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;

  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox();

  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}

  @override
  Future<void> setPreventsDisplaySleepDuringVideoPlayback(
    int playerId,
    bool preventsDisplaySleepDuringVideoPlayback,
  ) async {}

  @override
  Future<void> dispose(int playerId) async {}
}
