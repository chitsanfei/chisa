import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../local/key_value_store.dart';

/// 本地键值存储（shared_preferences）。测试里 override 成内存实现。
final keyValueStoreProvider = Provider<KeyValueStore>(
  (ref) => SharedPreferencesStore(),
);
