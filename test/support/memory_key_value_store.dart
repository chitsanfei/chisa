import 'package:chisa/data/local/key_value_store.dart';

/// 测试用内存存储，也可注入写失败验证错误路径。
class MemoryKeyValueStore implements KeyValueStore {
  MemoryKeyValueStore([Map<String, String>? initial]) : values = {...?initial};

  final Map<String, String> values;
  Object? writeError;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    final error = writeError;
    if (error != null) throw error;
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    final error = writeError;
    if (error != null) throw error;
    values.remove(key);
  }
}
