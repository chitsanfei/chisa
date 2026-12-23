import 'package:shared_preferences/shared_preferences.dart';

/// 极简的字符串键值存储。
///
/// 抽出来是为了让本地收藏的序列化逻辑可以脱离平台插件做单元测试。
abstract interface class KeyValueStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> remove(String key);
}

/// 生产实现：shared_preferences（Android SharedPreferences / iOS NSUserDefaults）。
class SharedPreferencesStore implements KeyValueStore {
  SharedPreferencesStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> read(String key) => _preferences.getString(key);

  @override
  Future<void> write(String key, String value) =>
      _preferences.setString(key, value);

  @override
  Future<void> remove(String key) => _preferences.remove(key);
}
