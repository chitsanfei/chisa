import 'package:chisa/core/i18n/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('所有语言提供同一组非空文案', () {
    final keys = AppStrings.translations[AppLanguage.zhHant]!.keys.toSet();
    expect(keys, isNotEmpty);
    for (final language in AppLanguage.values) {
      final map = AppStrings.translations[language]!;
      expect(map.keys.toSet(), keys, reason: '${language.code} 的 key 集合不一致');
      for (final entry in map.entries) {
        expect(
          entry.value.trim(),
          isNotEmpty,
          reason: '${language.code}: ${entry.key}',
        );
      }
    }
  });

  test('语言代码解析与回退', () {
    expect(AppLanguage.fromCode('zh-Hant'), AppLanguage.zhHant);
    expect(AppLanguage.fromCode('en'), AppLanguage.en);
    expect(AppLanguage.fromCode('ja'), AppLanguage.ja);
    expect(AppLanguage.fromCode('fr'), isNull);
    expect(AppLanguage.fromCode(null), isNull);
  });

  test('delegate 按 locale 返回对应文案', () async {
    final zh = await AppStrings.delegate.load(const Locale('zh', 'Hant'));
    final en = await AppStrings.delegate.load(const Locale('en'));
    final ja = await AppStrings.delegate.load(const Locale('ja'));

    expect(zh.homeTab, '首頁');
    expect(en.homeTab, 'Home');
    expect(ja.homeTab, 'ホーム');
    expect(en.searchHint, isNot(zh.searchHint));

    expect(zh.filmsCount(3), '3 部');
    expect(en.filmsCount(3), '3 films');
    expect(ja.filmsCount(3), '3作品');
    expect(zh.historyTab(2), '歷史 2');
    expect(en.favoritesTab(2), 'Favorites 2');
    expect(ja.downloadsTab(2), 'ダウンロード 2');
    expect(en.qualityPreferredHint(1080), '1080P · Preferred when available');
    expect(ja.speedHint('1.5'), '1.5x · 再生開始時に適用');
  });

  test('isSupported 只接受已实现的语言', () {
    expect(AppStrings.delegate.isSupported(const Locale('zh', 'Hant')), isTrue);
    expect(AppStrings.delegate.isSupported(const Locale('en')), isTrue);
    expect(AppStrings.delegate.isSupported(const Locale('ja')), isTrue);
    expect(AppStrings.delegate.isSupported(const Locale('fr')), isFalse);
  });
}
