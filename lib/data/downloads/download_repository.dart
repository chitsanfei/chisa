import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import '../../domain/entities/download_entry.dart';
import '../local/key_value_store.dart';

typedef DownloadDirectoryResolver = Future<Directory> Function();
typedef DownloadProgressCallback = void Function(
  int received,
  int total, {
  bool throttled,
});

/// 离线下载的元数据与文件读写。
///
/// 文件先写到 `.part`，完成后原子改名为最终文件；断点续传以 `.part`
/// 的实际长度为准，所以进程被杀也不会丢失进度。
class DownloadRepository {
  DownloadRepository({required this.store, required this.directory, Dio? dio})
    : _dio = dio ?? Dio();

  static const storageKey = 'chisa.downloads.v1';

  static const _progressInterval = Duration(milliseconds: 400);
  static const _flushBytes = 1024 * 1024;

  final KeyValueStore store;
  final DownloadDirectoryResolver directory;
  final Dio _dio;

  Future<List<DownloadEntry>> load() async {
    final raw = await store.read(storageKey);
    if (raw == null || raw.isEmpty) return const [];

    final decoded = _decode(raw);
    final directory = await _tryDirectory();
    final result = <DownloadEntry>[];

    for (final entry in decoded) {
      var restored = entry;
      if (directory != null) {
        final finalFile = File(_finalPath(directory, entry));
        final partFile = File(_partPath(directory, entry));

        if (await finalFile.exists()) {
          // 改名完成但状态没落盘（进程在两步之间被杀）。
          if (!entry.isCompleted) {
            final size = await finalFile.length();
            restored = entry.copyWith(
              status: DownloadStatus.completed,
              bytesReceived: size,
              totalBytes: size > entry.totalBytes ? size : entry.totalBytes,
              clearError: true,
            );
          }
        } else if (await partFile.exists()) {
          final size = await partFile.length();
          restored = entry.copyWith(
            status: DownloadStatus.paused,
            bytesReceived: size,
            clearError: true,
          );
        } else if (entry.status == DownloadStatus.completed) {
          // 元数据说完成，但文件已经不在了：不能再显示成「已下载」。
          restored = entry.copyWith(
            status: DownloadStatus.failed,
            bytesReceived: 0,
            clearError: true,
            error: '本地文件已丢失，请重新下载',
          );
        } else if (entry.status == DownloadStatus.downloading ||
            entry.status == DownloadStatus.queued ||
            entry.status == DownloadStatus.paused) {
          restored = entry.copyWith(
            status: DownloadStatus.paused,
            bytesReceived: 0,
          );
        }
      } else if (entry.status == DownloadStatus.downloading) {
        restored = entry.copyWith(status: DownloadStatus.paused);
      }

      // 进程重启后不自动开始，避免在移动网络里偷偷续传。
      if (restored.status == DownloadStatus.queued) {
        restored = restored.copyWith(status: DownloadStatus.paused);
      }
      result.add(restored);
    }

    return List.unmodifiable(result);
  }

  Future<void> save(List<DownloadEntry> entries) {
    return store.write(
      storageKey,
      jsonEncode([for (final entry in entries) entry.toJson()]),
    );
  }

  /// 流式下载到 `.part`。进度回调按 400ms / 1MB 节流，避免每秒重建整页。
  Future<DownloadEntry> download(
    DownloadEntry entry, {
    required String url,
    required CancelToken cancelToken,
    DownloadProgressCallback? onProgress,
  }) async {
    final directory = await this.directory();
    await directory.create(recursive: true);

    final part = File(_partPath(directory, entry));
    var offset = await part.exists() ? await part.length() : 0;
    if (entry.totalBytes > 0 && offset >= entry.totalBytes) {
      // 看起来已经完整，直接进入改名流程。
      offset = entry.totalBytes;
    }

    final response = await _dio.get<ResponseBody>(
      url,
      cancelToken: cancelToken,
      options: Options(
        responseType: ResponseType.stream,
        followRedirects: true,
        headers: {if (offset > 0) 'Range': 'bytes=$offset-'},
        validateStatus: (status) => status != null && status < 400,
      ),
    );

    final status = response.statusCode ?? 200;
    final headers = response.headers;
    final contentLength = _intHeader(
      headers.value(Headers.contentLengthHeader),
    );

    var append = offset > 0 && status == 206;
    if (!append) offset = 0;

    final total = _resolveTotal(
      status: status,
      contentLength: contentLength,
      contentRange: headers.value('content-range'),
      offset: offset,
      fallback: entry.totalBytes,
    );

    final sink = part.openWrite(
      mode: append ? FileMode.append : FileMode.write,
    );
    var received = offset;
    var lastEmit = DateTime.fromMillisecondsSinceEpoch(0);
    var sinceFlush = 0;
    var lastReported = -1;

    try {
      await for (final chunk in response.data!.stream) {
        sink.add(chunk);
        received += chunk.length;
        sinceFlush += chunk.length;

        if (sinceFlush >= _flushBytes) {
          await sink.flush();
          sinceFlush = 0;
        }

        final now = DateTime.now();
        if (now.difference(lastEmit) >= _progressInterval) {
          lastEmit = now;
          lastReported = received;
          onProgress?.call(received, total, throttled: true);
        }
      }
      await sink.flush();
      await sink.close();
    } catch (error) {
      await sink.close().catchError((_) {});
      if (cancelToken.isCancelled) {
        throw DioException.requestCancelled(
          requestOptions: response.requestOptions,
          reason: '下载已暂停',
        );
      }
      rethrow;
    }

    if (received != lastReported) {
      onProgress?.call(received, total, throttled: false);
    }

    final finalFile = File(_finalPath(directory, entry));
    if (await finalFile.exists()) await finalFile.delete();
    await part.rename(finalFile.path);

    return entry.copyWith(
      status: DownloadStatus.completed,
      bytesReceived: received,
      totalBytes: total > 0 ? total : received,
      clearError: true,
    );
  }

  Future<void> remove(DownloadEntry entry) async {
    final directory = await _tryDirectory();
    if (directory == null) return;
    for (final file in [
      File(_partPath(directory, entry)),
      File(_finalPath(directory, entry)),
    ]) {
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {
        // 被播放器占用时留给系统清理。
      }
    }
  }

  /// 已完成文件的路径；不存在时返回 null。
  Future<String?> localPath(DownloadEntry entry) async {
    final directory = await _tryDirectory();
    if (directory == null) return null;
    final file = File(_finalPath(directory, entry));
    return await file.exists() ? file.path : null;
  }

  Future<int> totalBytes() async {
    final directory = await _tryDirectory();
    if (directory == null) return 0;
    var total = 0;
    try {
      await for (final entity in directory.list(followLinks: false)) {
        if (entity is! File) continue;
        try {
          total += await entity.length();
        } catch (_) {
          // 正在写入的文件偶尔读不到大小，下次统计再算。
        }
      }
    } catch (_) {
      return total;
    }
    return total;
  }

  Future<Directory?> _tryDirectory() async {
    try {
      return await directory();
    } catch (_) {
      return null;
    }
  }

  List<DownloadEntry> _decode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final result = <DownloadEntry>[];
      for (final value in decoded) {
        final entry = DownloadEntry.fromJson(value);
        if (entry != null) result.add(entry);
      }
      return result;
    } catch (_) {
      return const [];
    }
  }

  String _finalPath(Directory directory, DownloadEntry entry) {
    return '${directory.path}${Platform.pathSeparator}${entry.fileName}';
  }

  String _partPath(Directory directory, DownloadEntry entry) {
    return '${_finalPath(directory, entry)}.part';
  }

  int? _intHeader(String? value) {
    if (value == null) return null;
    final first = value.split('-').first.trim();
    return int.tryParse(first);
  }

  int _resolveTotal({
    required int status,
    required int? contentLength,
    required String? contentRange,
    required int offset,
    required int fallback,
  }) {
    if (status == 206 && contentRange != null) {
      final slash = contentRange.lastIndexOf('/');
      if (slash >= 0 && slash < contentRange.length - 1) {
        final total = int.tryParse(contentRange.substring(slash + 1).trim());
        if (total != null && total > 0) return total;
      }
    }
    if (contentLength != null && contentLength > 0) {
      return contentLength + offset;
    }
    return fallback;
  }
}
