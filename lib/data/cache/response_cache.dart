import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:path_provider/path_provider.dart';

typedef CacheDirectoryResolver = Future<Directory?> Function();

/// 接口响应缓存：内存 + 磁盘，带 TTL。
///
/// 只缓存原始 HTML/JSON 字符串，解析结果留在仓库层，避免把站点结构写进缓存。
class ResponseCache {
  ResponseCache({
    CacheDirectoryResolver? directoryResolver,
    DateTime Function()? clock,
    this.maxDiskEntries = 200,
    this.maxDiskBytes = 20 * 1024 * 1024,
    this.maxMemoryEntries = 200,
    this.maxMemoryBytes = 20 * 1024 * 1024,
  }) : assert(maxDiskEntries > 0),
       assert(maxDiskBytes > 0),
       assert(maxMemoryEntries > 0),
       assert(maxMemoryBytes > 0),
       _directoryResolver = directoryResolver ?? _defaultDirectory,
       _clock = clock ?? DateTime.now;

  static const _staleTtl = Duration(days: 3650);

  final CacheDirectoryResolver _directoryResolver;
  final DateTime Function() _clock;

  /// 磁盘缓存最多保留的响应条数（超出时删最旧的）。
  final int maxDiskEntries;

  /// 磁盘缓存最多占用的字节数（超出时从最旧的开始删）。
  final int maxDiskBytes;

  /// 内存缓存最多保留的响应条数（按最近使用淘汰最旧的）。
  final int maxMemoryEntries;

  /// 内存缓存最多占用的字节数（按 UTF-8 字节估算，超出时淘汰最旧的）。
  final int maxMemoryBytes;

  final Map<String, _MemoryEntry> _memory = {};
  int _memoryBytes = 0;
  final Map<String, Future<String>> _inflight = {};

  /// 同一进程内共享同一缓存目录的实例共用磁盘索引与串行队列。
  static final Map<String, _DiskState> _sharedDiskStates = {};
  _DiskState? _diskState;

  Future<Directory?>? _directoryFuture;

  Future<String?> read(String key, {required Duration ttl}) {
    return _read(key, ttl: ttl, allowStale: false);
  }

  /// 网络失败时的降级读取：忽略 TTL，有旧内容就先给界面用。
  Future<String?> readStale(String key) {
    return _read(key, ttl: _staleTtl, allowStale: true);
  }

  Future<String?> _read(
    String key, {
    required Duration ttl,
    required bool allowStale,
  }) async {
    final now = _clock();
    final memoryEntry = _memory[key];
    if (memoryEntry != null) {
      if (allowStale || !_expired(memoryEntry.savedAt, now, ttl)) {
        _touchMemory(key, memoryEntry);
        return memoryEntry.body;
      }
      // 不删除过期项：readStale 还要用它做网络失败时的降级。
    }

    try {
      final directory = await _directory();
      if (directory == null) return null;

      final file = File(_filePath(directory, key));
      if (!await file.exists()) return null;

      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      final body = decoded['body'];
      final savedAtEpoch = decoded['savedAt'];
      if (body is! String || savedAtEpoch is! num) return null;

      final savedAt = DateTime.fromMillisecondsSinceEpoch(savedAtEpoch.toInt());
      if (!allowStale && _expired(savedAt, now, ttl)) return null;

      _remember(key, body, savedAt);
      return body;
    } catch (error) {
      developer.log('缓存读取失败：$error', name: 'chisa.cache');
      return null;
    }
  }

  Future<void> write(String key, String body) async {
    final savedAt = _clock();
    _remember(key, body, savedAt);

    try {
      final directory = await _directory();
      if (directory == null) return;
      final state = _diskStateFor(directory);
      await _enqueueDisk(state, () async {
        final indexReady =
            state.ready || await _loadDiskIndex(state, directory);
        final path = _filePath(directory, key);
        final envelope = jsonEncode({
          'savedAt': savedAt.millisecondsSinceEpoch,
          'body': body,
        });
        await File(path).writeAsString(envelope, flush: true);
        if (!indexReady) return;

        final size = utf8.encode(envelope).length;
        final previous = state.index.remove(path);
        if (previous != null) state.bytes -= previous;
        state.index[path] = size;
        state.bytes += size;
        await _evictDiskOverflow(state);
      });
    } catch (error) {
      developer.log('缓存写入失败：$error', name: 'chisa.cache');
    }
  }

  /// 磁盘上响应缓存的字节数（只统计本缓存写入的 `.json`）。
  Future<int> diskSize() async {
    final directory = await _directory();
    if (directory == null) return 0;

    var total = 0;
    try {
      await for (final entity in directory.list(followLinks: false)) {
        if (entity is! File || !entity.path.endsWith('.json')) continue;
        try {
          total += await entity.length();
        } catch (_) {
          // 并发删除时跳过单个文件。
        }
      }
    } catch (_) {
      return total;
    }
    return total;
  }

  /// 清空内存与磁盘响应缓存；收藏、历史和下载不受影响。
  Future<void> clear() async {
    _memory.clear();
    _memoryBytes = 0;
    _inflight.clear();

    try {
      final directory = await _directory();
      if (directory == null) return;
      final state = _diskStateFor(directory);
      await _enqueueDisk(state, () async {
        state.index.clear();
        state.bytes = 0;
        state.ready = false;

        try {
          await for (final entity in directory.list(followLinks: false)) {
            if (entity is! File || !entity.path.endsWith('.json')) continue;
            try {
              await entity.delete();
            } catch (_) {
              // 被占用时留到下次启动清理。
            }
          }
        } catch (error) {
          developer.log('缓存清空失败：$error', name: 'chisa.cache');
        }
      });
    } catch (error) {
      developer.log('缓存清空失败：$error', name: 'chisa.cache');
    }
  }

  /// 启动时清理磁盘缓存：按最近写入时间保留，删掉超出条数/体积的旧响应。
  Future<void> prune() async {
    try {
      final directory = await _directory();
      if (directory == null) return;
      final state = _diskStateFor(directory);
      await _enqueueDisk(state, () async {
        await _pruneDirectory(directory, state);
      });
    } catch (error) {
      developer.log('缓存清理失败：$error', name: 'chisa.cache');
    }
  }

  Future<void> _pruneDirectory(Directory directory, _DiskState state) async {
    final entries = await _scanDiskEntries(directory);
    if (entries == null) return;

    entries.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    final keptEntries = <_DiskEntry>[];
    var keptBytes = 0;
    for (final entry in entries) {
      final overCount = keptEntries.length >= maxDiskEntries;
      final overBytes = keptBytes + entry.size > maxDiskBytes;
      if (overCount || overBytes) {
        try {
          await File(entry.path).delete();
        } catch (_) {
          // 删不掉就留到下次启动再试。
        }
        continue;
      }
      keptEntries.add(entry);
      keptBytes += entry.size;
    }

    state.index.clear();
    state.bytes = 0;
    for (final entry in keptEntries.reversed) {
      state.index[entry.path] = entry.size;
      state.bytes += entry.size;
    }
    state.ready = true;
  }

  Future<List<_DiskEntry>?> _scanDiskEntries(Directory directory) async {
    final entries = <_DiskEntry>[];
    try {
      await for (final entity in directory.list(followLinks: false)) {
        if (entity is! File || !entity.path.endsWith('.json')) continue;
        try {
          final stat = await entity.stat();
          entries.add(
            _DiskEntry(
              path: entity.path,
              modifiedAt: stat.modified,
              size: stat.size,
            ),
          );
        } catch (_) {
          // 单个文件被并发删除/占用时跳过。
        }
      }
    } catch (error) {
      developer.log('缓存目录不可读：$error', name: 'chisa.cache');
      return null;
    }
    return entries;
  }

  Future<bool> _loadDiskIndex(_DiskState state, Directory directory) async {
    final entries = await _scanDiskEntries(directory);
    if (entries == null) return false;
    entries.sort((a, b) => a.modifiedAt.compareTo(b.modifiedAt));
    state.index.clear();
    state.bytes = 0;
    for (final entry in entries) {
      state.index[entry.path] = entry.size;
      state.bytes += entry.size;
    }
    state.ready = true;
    return true;
  }

  Future<void> _evictDiskOverflow(_DiskState state) async {
    while (state.index.isNotEmpty &&
        (state.index.length > maxDiskEntries || state.bytes > maxDiskBytes)) {
      final oldestPath = state.index.keys.first;
      final size = state.index.remove(oldestPath)!;
      state.bytes -= size;
      try {
        await File(oldestPath).delete();
      } catch (_) {
        // 删不掉就留到下次启动再试。
      }
    }
  }

  /// 同一目录的磁盘写/删/清理串行执行，避免多实例索引与目录状态互相踩踏。
  Future<void> _enqueueDisk(_DiskState state, Future<void> Function() action) {
    final next = state.tail.then((_) => action());
    state.tail = () async {
      try {
        await next;
      } catch (_) {
        // 前一个任务失败不应阻断后续队列。
      }
    }();
    return next;
  }

  _DiskState _diskStateFor(Directory directory) {
    final cached = _diskState;
    if (cached != null) return cached;
    final state = _sharedDiskStates.putIfAbsent(
      _directoryKey(directory),
      _DiskState.new,
    );
    _diskState = state;
    return state;
  }

  static String _directoryKey(Directory directory) {
    var path = directory.absolute.path;
    final separator = Platform.pathSeparator;
    while (path.length > 1 && path.endsWith(separator)) {
      final trimmed = path.substring(0, path.length - separator.length);
      if (Platform.isWindows && trimmed.endsWith(':')) break;
      path = trimmed;
    }
    return path;
  }

  void _remember(String key, String body, DateTime savedAt) {
    final bytes = utf8.encode(body).length;
    final previous = _memory.remove(key);
    if (previous != null) _memoryBytes -= previous.bytes;
    if (bytes > maxMemoryBytes) {
      _evictMemory();
      return;
    }
    _memory[key] = _MemoryEntry(body: body, savedAt: savedAt, bytes: bytes);
    _memoryBytes += bytes;
    _evictMemory();
  }

  /// 命中即移到队尾，淘汰时优先丢最久未使用的条目。
  void _touchMemory(String key, _MemoryEntry entry) {
    if (_memory[key] == null) return;
    _memory.remove(key);
    _memory[key] = entry;
  }

  void _evictMemory() {
    while (_memory.isNotEmpty &&
        (_memory.length > maxMemoryEntries || _memoryBytes > maxMemoryBytes)) {
      final oldestKey = _memory.keys.first;
      final removed = _memory.remove(oldestKey)!;
      _memoryBytes -= removed.bytes;
    }
  }

  /// 同一 key 的并发请求合并成一次。
  Future<String> obtain(
    String key, {
    required Duration ttl,
    required Future<String> Function() fetch,
  }) async {
    final cached = await read(key, ttl: ttl);
    if (cached != null) return cached;

    final pending = _inflight[key];
    if (pending != null) return pending;

    final future = () async {
      final body = await fetch();
      await write(key, body);
      return body;
    }();

    _inflight[key] = future;
    try {
      return await future;
    } finally {
      _inflight.remove(key);
    }
  }

  void clearMemory() {
    _memory.clear();
    _memoryBytes = 0;
  }

  bool _expired(DateTime savedAt, DateTime now, Duration ttl) {
    return now.difference(savedAt) > ttl;
  }

  Future<Directory?> _directory() {
    return _directoryFuture ??= _resolveDirectory();
  }

  Future<Directory?> _resolveDirectory() async {
    try {
      final directory = await _directoryResolver();
      if (directory == null) return null;
      await directory.create(recursive: true);
      return directory;
    } catch (error) {
      developer.log('缓存目录不可用，仅用内存：$error', name: 'chisa.cache');
      return null;
    }
  }

  String _filePath(Directory directory, String key) {
    final name = _hashKey(key);
    return '${directory.path}${Platform.pathSeparator}$name.json';
  }

  /// 双 32 位 FNV，避免长搜索 key 生成超长文件名。
  String _hashKey(String key) {
    var first = 0x811c9dc5;
    var second = 0x01000193;
    for (final byte in utf8.encode(key)) {
      first = ((first ^ byte) * 0x01000193) & 0xffffffff;
      second = ((second + byte) * 0x85ebca6b) & 0xffffffff;
    }
    return '${first.toRadixString(16)}_${second.toRadixString(16)}';
  }

  static Future<Directory?> _defaultDirectory() async {
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}${Platform.pathSeparator}http_cache');
  }
}

class _MemoryEntry {
  const _MemoryEntry({
    required this.body,
    required this.savedAt,
    required this.bytes,
  });

  final String body;
  final DateTime savedAt;
  final int bytes;
}

class _DiskEntry {
  const _DiskEntry({
    required this.path,
    required this.modifiedAt,
    required this.size,
  });

  final String path;
  final DateTime modifiedAt;
  final int size;
}

class _DiskState {
  final Map<String, int> index = {};
  int bytes = 0;
  bool ready = false;
  Future<void> tail = Future<void>.value();
}
