import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/i18n/language_settings.dart';
import '../../core/notifications/download_progress_notifier.dart';
import '../../domain/entities/download_entry.dart';
import '../../domain/entities/film.dart';
import '../../domain/entities/stream_source.dart';
import '../../shared/hanime_error_copy.dart';
import '../downloads/download_environment.dart';
import '../downloads/download_repository.dart';
import 'hanime_providers.dart';
import 'storage_providers.dart';

final downloadDirectoryProvider = Provider<DownloadDirectoryResolver>((ref) {
  return () async {
    final documents = await getApplicationDocumentsDirectory();
    return Directory('${documents.path}${Platform.pathSeparator}downloads');
  };
});

final downloadEnvironmentProvider = Provider<DownloadEnvironment>(
  (ref) => SystemDownloadEnvironment(),
);

final downloadRepositoryProvider = Provider<DownloadRepository>((ref) {
  return DownloadRepository(
    store: ref.watch(keyValueStoreProvider),
    directory: ref.watch(downloadDirectoryProvider),
  );
});

/// 仅 Wi-Fi 下载。默认开启，避免在移动网络里自动消耗流量。
class DownloadWifiOnlyNotifier extends Notifier<bool> {
  static const storageKey = 'chisa.downloads.wifiOnly.v1';

  @override
  bool build() {
    _restore();
    return true;
  }

  Future<void> _restore() async {
    try {
      final raw = await ref.read(keyValueStoreProvider).read(storageKey);
      if (raw == 'false') state = false;
      if (raw == 'true') state = true;
    } catch (_) {
      // 读取失败保持默认。
    }
  }

  void setEnabled(bool value) {
    if (state == value) return;
    state = value;
    try {
      ref
          .read(keyValueStoreProvider)
          .write(storageKey, value.toString())
          .catchError((_) {});
    } catch (_) {
      // 写盘失败只影响下次启动。
    }
  }
}

final downloadWifiOnlyProvider =
    NotifierProvider<DownloadWifiOnlyNotifier, bool>(
      DownloadWifiOnlyNotifier.new,
    );

/// 单条下载队列：同一时刻只跑一个任务，其余排队；暂停不会丢进度。
class DownloadsNotifier extends AsyncNotifier<List<DownloadEntry>> {
  static const _spaceBufferBytes = 48 * 1024 * 1024;
  static const _unknownSizeReserveBytes = 64 * 1024 * 1024;

  /// 瞬时网络 / 服务端错误自动重试次数；用尽后交给用户手动重试。
  static const maxAutoRetries = 2;
  static const _notificationInterval = Duration(milliseconds: 500);

  String? _activeId;
  final Map<String, String> _pendingUrls = {};
  final Map<String, CancelToken> _tokens = {};
  final Set<String> _forceFreshUrls = {};
  DateTime? _lastNotificationAt;
  String? _lastNotificationKey;

  DownloadRepository get _repository => ref.read(downloadRepositoryProvider);

  @override
  Future<List<DownloadEntry>> build() {
    ref.onDispose(() {
      unawaited(_cancelProgressNotification());
    });
    return _repository.load();
  }

  DownloadEntry? entryFor(String filmId) {
    for (final entry in state.value ?? const <DownloadEntry>[]) {
      if (entry.id == filmId) return entry;
    }
    return null;
  }

  Future<void> enqueue(Film film, StreamSource source) async {
    await future;
    final existing = entryFor(film.id);
    if (existing?.isCompleted ?? false) return;
    if (existing?.isActive ?? false) return;

    _pendingUrls[film.id] = source.url;
    final entry = DownloadEntry(
      film: film,
      quality: source.quality,
      status: DownloadStatus.queued,
      bytesReceived: existing?.bytesReceived ?? 0,
      totalBytes: existing?.totalBytes ?? 0,
      createdAt: existing?.createdAt ?? DateTime.now(),
    );
    _setEntry(entry);
    await _persist();
    unawaited(_pump());
  }

  Future<void> resume(String filmId) async {
    await future;
    final entry = entryFor(filmId);
    if (entry == null || entry.isCompleted || entry.isActive) return;

    _setEntry(
      entry.copyWith(
        status: DownloadStatus.queued,
        retryCount: 0,
        clearError: true,
      ),
    );
    await _persist();
    unawaited(_pump());
  }

  /// 手动重试失败 / 暂停任务：保留 `.part` 进度，并尝试重新解析最新直链。
  Future<void> retry(String filmId) async {
    await future;
    final entry = entryFor(filmId);
    if (entry == null || entry.isCompleted || entry.isActive) return;

    _forceFreshUrls.add(filmId);
    _setEntry(
      entry.copyWith(
        status: DownloadStatus.queued,
        retryCount: 0,
        clearError: true,
      ),
    );
    await _persist();
    unawaited(_pump());
  }

  Future<void> pause(String filmId) async {
    final entry = entryFor(filmId);
    if (entry == null || entry.isCompleted) return;

    _tokens[filmId]?.cancel('paused');
    _setEntry(entry.copyWith(status: DownloadStatus.paused));
    if (_activeId == filmId) {
      await _cancelProgressNotification();
    }
    await _persist();
  }

  Future<void> remove(String filmId) async {
    await future;
    final entry = entryFor(filmId);
    if (entry == null) return;

    _tokens[filmId]?.cancel('removed');
    _tokens.remove(filmId);
    _pendingUrls.remove(filmId);
    _forceFreshUrls.remove(filmId);

    await _repository.remove(entry);
    state = AsyncData([
      for (final item in state.value ?? const <DownloadEntry>[])
        if (item.id != filmId) item,
    ]);
    if (_activeId == null || _activeId == filmId) {
      await _cancelProgressNotification();
    }
    await _persist();
  }

  /// 一键删除全部已完成下载，保留未完成任务；返回实际删除数量。
  Future<int> removeCompleted() async {
    await future;
    final entries = state.value ?? const <DownloadEntry>[];
    final completed = [
      for (final entry in entries)
        if (entry.isCompleted) entry,
    ];
    if (completed.isEmpty) return 0;

    for (final entry in completed) {
      _tokens.remove(entry.id);
      _pendingUrls.remove(entry.id);
      _forceFreshUrls.remove(entry.id);
      await _repository.remove(entry);
    }
    final removedIds = {for (final entry in completed) entry.id};
    state = AsyncData([
      for (final entry in state.value ?? const <DownloadEntry>[])
        if (!removedIds.contains(entry.id)) entry,
    ]);
    await _persist();
    return completed.length;
  }

  Future<void> _pump() async {
    if (_activeId != null) return;
    final next = _firstQueued();
    if (next == null) return;

    _activeId = next.id;
    try {
      await _run(next);
    } finally {
      _activeId = null;
      unawaited(_pump());
    }
  }

  DownloadEntry? _firstQueued() {
    for (final entry in state.value ?? const <DownloadEntry>[]) {
      if (entry.status == DownloadStatus.queued) return entry;
    }
    return null;
  }

  Future<void> _run(DownloadEntry entry) async {
    final wifiOnly = ref.read(downloadWifiOnlyProvider);
    final environment = ref.read(downloadEnvironmentProvider);

    if (wifiOnly && !await environment.isWifi()) {
      _fail(entry, '仅 Wi-Fi 下载已开启，连接 Wi-Fi 后可继续');
      return;
    }

    final url = await _resolveUrl(
      entry,
      refresh: _forceFreshUrls.remove(entry.id),
    );
    if (url == null) {
      _fail(entry, '获取下载地址失败，请稍后重试');
      return;
    }

    final currentEntry = entryFor(entry.id);
    if (currentEntry == null || currentEntry.status != DownloadStatus.queued) {
      return;
    }

    final free = await environment.freeBytes();
    if (free != null) {
      final expected = await environment.probeSize(url);
      var remaining = _unknownSizeReserveBytes;
      if (expected != null) {
        remaining = expected - currentEntry.bytesReceived;
        if (remaining < 0) remaining = 0;
      }
      if (free < remaining + _spaceBufferBytes) {
        _fail(entry, '存储空间不足，清理后重试');
        return;
      }
    }

    // 先登记取消令牌，再写「下载中」状态：暂停 / 删除如果发生在持久化
    // 期间，也能取消即将开始（或已经开始）的请求。
    final token = CancelToken();
    _tokens[entry.id] = token;

    try {
      final current = entryFor(entry.id);
      if (current == null || current.status != DownloadStatus.queued) return;

      final started = current.copyWith(
        status: DownloadStatus.downloading,
        clearError: true,
      );
      _setEntry(started);
      await _persist();
      if (token.isCancelled) return;
      unawaited(_notifyProgress(started, force: true));

      final completed = await _repository.download(
        started,
        url: url,
        cancelToken: token,
        onProgress: (received, total, {throttled = true}) {
          final current = entryFor(entry.id);
          if (current == null || current.isCompleted) return;
          final updated = current.copyWith(
            status: DownloadStatus.downloading,
            bytesReceived: received,
            totalBytes: total > 0 ? total : current.totalBytes,
          );
          _setEntry(updated);
          unawaited(_notifyProgress(updated));
        },
      );
      _pendingUrls.remove(entry.id);
      _setEntry(completed);
      unawaited(_cancelProgressNotification());
    } on DioException catch (error) {
      if (token.isCancelled || error.type == DioExceptionType.cancel) {
        final current = entryFor(entry.id);
        if (current != null && !current.isCompleted) {
          _setEntry(current.copyWith(status: DownloadStatus.paused));
        }
        unawaited(_cancelProgressNotification());
      } else {
        await _handleDownloadFailure(entry, error);
      }
    } catch (error) {
      await _handleDownloadFailure(entry, error);
    } finally {
      _tokens.remove(entry.id);
      await _persist();
    }
  }

  Future<void> _handleDownloadFailure(DownloadEntry entry, Object error) async {
    final current = entryFor(entry.id);
    if (current == null ||
        current.isCompleted ||
        current.status == DownloadStatus.paused) {
      return;
    }
    if (_isTransient(error) && current.retryCount < maxAutoRetries) {
      final next = current.copyWith(
        status: DownloadStatus.queued,
        retryCount: current.retryCount + 1,
        clearError: true,
      );
      _setEntry(next);
      await _persist();
      unawaited(_notifyProgress(next, force: true));
      return;
    }
    _fail(entry, _downloadErrorMessage(error));
  }

  bool _isTransient(Object error) {
    if (error is DioException) {
      return switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout ||
        DioExceptionType.transformTimeout ||
        DioExceptionType.connectionError ||
        DioExceptionType.unknown => true,
        DioExceptionType.badResponse =>
          (error.response?.statusCode ?? 0) >= 500,
        DioExceptionType.cancel || DioExceptionType.badCertificate => false,
      };
    }
    return error is SocketException ||
        error is TimeoutException ||
        error is HttpException;
  }

  Future<String?> _resolveUrl(
    DownloadEntry entry, {
    bool refresh = false,
  }) async {
    final pending = _pendingUrls[entry.id];
    if (pending != null && !refresh) return pending;

    // 进程重启、直链过期或手动重试：重新抓详情页拿一条新的同画质直链，
    // 失败时退回入队时持有的原始直链。
    try {
      final detail = await ref
          .read(detailRepositoryProvider)
          .fetchDetail(entry.id, refresh: true);
      final sources = detail.playableSources();
      if (sources.isEmpty) return pending;
      for (final source in sources) {
        if (source.quality == entry.quality) {
          _pendingUrls[entry.id] = source.url;
          return source.url;
        }
      }
      final fallback = sources.first.url;
      _pendingUrls[entry.id] = fallback;
      return fallback;
    } catch (_) {
      return pending;
    }
  }

  Future<void> _notifyProgress(
    DownloadEntry entry, {
    bool force = false,
  }) async {
    final now = DateTime.now();
    final percent = entry.totalBytes > 0
        ? (entry.bytesReceived * 100 ~/ entry.totalBytes).clamp(0, 100)
        : -1;
    final key = '${entry.id}:$percent:${entry.status.name}';
    if (!force &&
        _lastNotificationKey == key &&
        _lastNotificationAt != null &&
        now.difference(_lastNotificationAt!) < _notificationInterval) {
      return;
    }
    _lastNotificationAt = now;
    _lastNotificationKey = key;
    try {
      final strings = AppStrings.forLanguage(ref.read(appLanguageProvider));
      final status = switch (entry.status) {
        DownloadStatus.queued => strings.downloadQueuedStatus,
        _ when entry.totalBytes > 0 => strings.downloadProgressStatus(
          percent < 0 ? 0 : percent,
        ),
        _ => strings.downloadRunningStatus,
      };
      await ref
          .read(downloadProgressNotifierProvider)
          .showProgress(
            title: strings.downloadNotificationTitle,
            content: '${entry.film.title} · $status',
            received: entry.bytesReceived,
            total: entry.totalBytes,
          );
    } catch (_) {
      // 通知失败不影响下载本身。
    }
  }

  Future<void> _cancelProgressNotification() async {
    _lastNotificationKey = null;
    try {
      await ref.read(downloadProgressNotifierProvider).cancel();
    } catch (_) {
      // 同上。
    }
  }

  String _downloadErrorMessage(Object error) {
    return hanimeErrorCopy(error, fallback: '下载失败，请稍后重试').message;
  }

  void _fail(DownloadEntry entry, String message) {
    final current = entryFor(entry.id);
    // 已被删除（null）或用户刚暂停时，不要用迟到的失败覆盖当前状态。
    if (current == null ||
        current.isCompleted ||
        current.status == DownloadStatus.paused) {
      return;
    }
    _setEntry(current.copyWith(status: DownloadStatus.failed, error: message));
    unawaited(_cancelProgressNotification());
  }

  void _setEntry(DownloadEntry updated) {
    final items = state.value ?? const <DownloadEntry>[];
    state = AsyncData([
      for (final entry in items)
        if (entry.id == updated.id) updated else entry,
      if (!items.any((entry) => entry.id == updated.id)) updated,
    ]);
  }

  Future<void> _persist() async {
    try {
      await _repository.save(state.value ?? const []);
    } catch (_) {
      // 元数据写失败不应影响正在进行的下载。
    }
  }
}

final downloadsProvider =
    AsyncNotifierProvider<DownloadsNotifier, List<DownloadEntry>>(
      DownloadsNotifier.new,
    );

/// 已完成、可用于离线播放的下载。
final completedDownloadProvider = Provider.family<DownloadEntry?, String>((
  ref,
  filmId,
) {
  final downloads = ref.watch(downloadsProvider).value;
  if (downloads == null) return null;
  for (final entry in downloads) {
    if (entry.id == filmId && entry.isCompleted) return entry;
  }
  return null;
});
