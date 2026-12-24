import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// 支持的界面语言。
enum AppLanguage {
  zhHant('zh-Hant', '繁體中文', Locale('zh', 'Hant')),
  en('en', 'English', Locale('en')),
  ja('ja', '日本語', Locale('ja'));

  const AppLanguage(this.code, this.nativeName, this.locale);

  final String code;
  final String nativeName;
  final Locale locale;

  static AppLanguage? fromCode(String? code) {
    if (code == null) return null;
    return AppLanguage.values
        .where((language) => language.code == code)
        .firstOrNull;
  }
}

/// 界面文案。通过 Localizations 注入，切换语言后整棵树自动重建。
class AppStrings {
  const AppStrings._(this.language);

  /// 无 BuildContext 时（如后台通知）按语言构造文案。
  const AppStrings.forLanguage(this.language);

  final AppLanguage language;

  static AppStrings of(BuildContext context) {
    return Localizations.of<AppStrings>(context, AppStrings) ??
        const AppStrings._(AppLanguage.zhHant);
  }

  static const supportedLocales = [
    Locale('zh', 'Hant'),
    Locale('en'),
    Locale('ja'),
  ];

  static const delegate = _AppStringsDelegate();

  /// 所有语言必须提供同一组 key，测试会校验。
  static const translations = <AppLanguage, Map<String, String>>{
    AppLanguage.zhHant: _zhHant,
    AppLanguage.en: _en,
    AppLanguage.ja: _ja,
  };

  String _t(String key) {
    return translations[language]?[key] ?? _zhHant[key] ?? key;
  }

  String get homeTab => _t('homeTab');
  String get discoverTab => _t('discoverTab');
  String get libraryTab => _t('libraryTab');
  String get profileTab => _t('profileTab');
  String get tagline => _t('tagline');
  String get homeTagline => _t('homeTagline');
  String get tagRoaming => _t('tagRoaming');
  String get watchNow => _t('watchNow');
  String get continueWatching => _t('continueWatching');

  String get discoverTitle => _t('discoverTitle');
  String get refresh => _t('refresh');
  String get genreAll => _t('genreAll');
  String get sortOverall => _t('sortOverall');
  String get sortLatest => _t('sortLatest');
  String get sortWeek => _t('sortWeek');
  String get sortMostViewed => _t('sortMostViewed');
  String get sortTopRated => _t('sortTopRated');
  String get libraryHeading => _t('libraryHeading');
  String get searchHint => _t('searchHint');
  String get retry => _t('retry');
  String get loadMore => _t('loadMore');
  String get endOfList => _t('endOfList');
  String get noResultsTitle => _t('noResultsTitle');
  String get noResultsHint => _t('noResultsHint');
  String get startTitle => _t('startTitle');
  String get startHint => _t('startHint');
  String get recentSearches => _t('recentSearches');
  String get removeSearchHistory => _t('removeSearchHistory');
  String get hotRankingTitle => _t('hotRankingTitle');
  String get hotRankingHint => _t('hotRankingHint');
  String get clear => _t('clear');
  String get browseLatest => _t('browseLatest');

  String get libraryTitle => _t('libraryTitle');
  String get librarySubtitle => _t('librarySubtitle');
  String get clearHistoryTitle => _t('clearHistoryTitle');
  String get clearHistoryBody => _t('clearHistoryBody');
  String get cancel => _t('cancel');
  String get emptyFavoritesTitle => _t('emptyFavoritesTitle');
  String get emptyFavoritesBody => _t('emptyFavoritesBody');
  String get emptyHistoryTitle => _t('emptyHistoryTitle');
  String get emptyHistoryBody => _t('emptyHistoryBody');
  String get emptyLibraryAction => _t('emptyLibraryAction');
  String get emptyDownloadsTitle => _t('emptyDownloadsTitle');
  String get emptyDownloadsBody => _t('emptyDownloadsBody');

  String get profileTitle => _t('profileTitle');
  String get localModeHint => _t('localModeHint');
  String get appearanceSection => _t('appearanceSection');
  String get themeLabel => _t('themeLabel');
  String get glassLabel => _t('glassLabel');
  String get glassHint => _t('glassHint');
  String get presetRestrained => _t('presetRestrained');
  String get presetJelly => _t('presetJelly');
  String get reduceTransparency => _t('reduceTransparency');
  String get reduceTransparencyHint => _t('reduceTransparencyHint');
  String get glassLabTitle => _t('glassLabTitle');
  String get glassLabHint => _t('glassLabHint');
  String get glassBlurLabel => _t('glassBlurLabel');
  String get glassRefractionLabel => _t('glassRefractionLabel');
  String get glassPreviewLabel => _t('glassPreviewLabel');
  String get glassResetTuning => _t('glassResetTuning');
  String get playbackSection => _t('playbackSection');
  String get defaultQuality => _t('defaultQuality');
  String get qualityAuto => _t('qualityAuto');
  String get qualityAutoHint => _t('qualityAutoHint');
  String get defaultSpeed => _t('defaultSpeed');
  String get skipIntroLabel => _t('skipIntroLabel');
  String get skipOutroLabel => _t('skipOutroLabel');
  String get skipIntroHint => _t('skipIntroHint');
  String get skipOutroHint => _t('skipOutroHint');
  String get skipOff => _t('skipOff');
  String get skipIntroAction => _t('skipIntroAction');
  String get skipOutroAction => _t('skipOutroAction');
  String get introSkippedHint => _t('introSkippedHint');
  String get outroSkippedHint => _t('outroSkippedHint');
  String get storageSection => _t('storageSection');
  String get imageCache => _t('imageCache');
  String get imageCacheHint => _t('imageCacheHint');
  String get responseCache => _t('responseCache');
  String get responseCacheHint => _t('responseCacheHint');
  String get offlineDownloads => _t('offlineDownloads');
  String get offlineDownloadsHint => _t('offlineDownloadsHint');
  String get wifiOnly => _t('wifiOnly');
  String get wifiOnlyHint => _t('wifiOnlyHint');
  String get clearCaches => _t('clearCaches');
  String get clearCachesTitle => _t('clearCachesTitle');
  String get clearCachesBody => _t('clearCachesBody');
  String get clearDone => _t('clearDone');
  String get clearFailed => _t('clearFailed');
  String get manageDownloads => _t('manageDownloads');
  String get downloadsManagerTitle => _t('downloadsManagerTitle');
  String get downloadsManagerHint => _t('downloadsManagerHint');
  String get storageUsageTitle => _t('storageUsageTitle');
  String get storageTotal => _t('storageTotal');
  String get downloadsFilesHint => _t('downloadsFilesHint');
  String get clearCompletedDownloads => _t('clearCompletedDownloads');
  String get clearCompletedTitle => _t('clearCompletedTitle');
  String get downloadsClearFailed => _t('downloadsClearFailed');
  String get aboutTitle => _t('aboutTitle');
  String get aboutHint => _t('aboutHint');
  String get aboutInfoSection => _t('aboutInfoSection');
  String get repositoryLabel => _t('repositoryLabel');
  String get repositoryValue => _t('repositoryValue');
  String get updateSection => _t('updateSection');
  String get checkUpdate => _t('checkUpdate');
  String get checkUpdateHint => _t('checkUpdateHint');
  String get checkingUpdate => _t('checkingUpdate');
  String get updateFailed => _t('updateFailed');
  String get updateCurrentLabel => _t('updateCurrentLabel');
  String get updateLatestLabel => _t('updateLatestLabel');
  String get releaseNotesLabel => _t('releaseNotesLabel');
  String get copyUpdateLink => _t('copyUpdateLink');
  String get updateLinkCopied => _t('updateLinkCopied');
  String get licensesLabel => _t('licensesLabel');
  String get licensesHint => _t('licensesHint');
  String get aboutSection => _t('aboutSection');
  String get versionLabel => _t('versionLabel');
  String get natureLabel => _t('natureLabel');
  String get natureValue => _t('natureValue');
  String get contentLabel => _t('contentLabel');
  String get contentValue => _t('contentValue');
  String get languageSection => _t('languageSection');
  String get languageHint => _t('languageHint');
  String get themeSystem => _t('themeSystem');
  String get themeLight => _t('themeLight');
  String get themeDark => _t('themeDark');
  String get themeSystemShort => _t('themeSystemShort');
  String get themeLightShort => _t('themeLightShort');
  String get themeDarkShort => _t('themeDarkShort');
  String get amoledTheme => _t('amoledTheme');
  String get amoledThemeHint => _t('amoledThemeHint');
  String get dynamicColor => _t('dynamicColor');
  String get dynamicColorHint => _t('dynamicColorHint');
  String get watchStatsTitle => _t('watchStatsTitle');
  String get watchStatsHint => _t('watchStatsHint');
  String get watchStatsWeekLabel => _t('watchStatsWeekLabel');
  String get watchStatsGenreTitle => _t('watchStatsGenreTitle');
  String get watchStatsEmptyTitle => _t('watchStatsEmptyTitle');
  String get watchStatsEmptyHint => _t('watchStatsEmptyHint');
  String get watchStatsShare => _t('watchStatsShare');
  String get watchStatsCardCaption => _t('watchStatsCardCaption');
  String get watchStatsUncategorized => _t('watchStatsUncategorized');
  String get watchStatsSharePrefix => _t('watchStatsSharePrefix');
  String get watchStatsShareGenrePrefix => _t('watchStatsShareGenrePrefix');
  String get loading => _t('loading');
  String get settingsTitle => _t('settingsTitle');
  String get settingsHint => _t('settingsHint');
  String get localCacheTitle => _t('localCacheTitle');
  String get localCacheHint => _t('localCacheHint');
  String get storageManageSection => _t('storageManageSection');
  String get screenshot => _t('screenshot');
  String get screenshotSaving => _t('screenshotSaving');
  String get screenshotSaved => _t('screenshotSaved');
  String get screenshotPermissionDenied => _t('screenshotPermissionDenied');
  String get screenshotUnsupported => _t('screenshotUnsupported');
  String get screenshotFailed => _t('screenshotFailed');
  String get brightnessGesture => _t('brightnessGesture');
  String get volumeGesture => _t('volumeGesture');
  String get holdSpeedHint => _t('holdSpeedHint');
  String get playbackSpeed => _t('playbackSpeed');
  String get qualityLabel => _t('qualityLabel');
  String get qualitySwitchFailed => _t('qualitySwitchFailed');

  String get downloadNotificationTitle => _t('downloadNotificationTitle');
  String get downloadQueuedStatus => _t('downloadQueuedStatus');
  String get downloadRunningStatus => _t('downloadRunningStatus');

  String downloadProgressStatus(int percent) => switch (language) {
    AppLanguage.zhHant => '下載中 $percent%',
    AppLanguage.en => 'Downloading $percent%',
    AppLanguage.ja => 'ダウンロード中 $percent%',
  };

  String localCacheUsed(String size) => switch (language) {
    AppLanguage.zhHant => '已用 $size',
    AppLanguage.en => '$size used',
    AppLanguage.ja => '$size 使用中',
  };

  String filmsCount(int count) => switch (language) {
    AppLanguage.zhHant => '$count 部',
    AppLanguage.en => '$count films',
    AppLanguage.ja => '$count作品',
  };

  String favoritesTab(int count) => switch (language) {
    AppLanguage.zhHant => '收藏 $count',
    AppLanguage.en => 'Favorites $count',
    AppLanguage.ja => 'お気に入り $count',
  };

  String historyTab(int count) => switch (language) {
    AppLanguage.zhHant => '歷史 $count',
    AppLanguage.en => 'History $count',
    AppLanguage.ja => '履歴 $count',
  };

  String downloadsTab(int count) => switch (language) {
    AppLanguage.zhHant => '下載 $count',
    AppLanguage.en => 'Downloads $count',
    AppLanguage.ja => 'ダウンロード $count',
  };

  String downloadsManagerCount(int count) => switch (language) {
    AppLanguage.zhHant => '共 $count 項',
    AppLanguage.en => '$count items',
    AppLanguage.ja => '全 $count 件',
  };

  String clearCompletedBody(int count) => switch (language) {
    AppLanguage.zhHant => '將刪除 $count 個已下載檔案；進行中的下載與收藏不會受影響。',
    AppLanguage.en =>
      'This removes $count downloaded file(s). Active downloads and favorites are kept.',
    AppLanguage.ja => 'ダウンロード済みの $count 件のファイルを削除します。進行中のダウンロードとお気に入りは残ります。',
  };

  String downloadsCleared(int count) => switch (language) {
    AppLanguage.zhHant => '已清除 $count 個下載',
    AppLanguage.en => 'Removed $count download(s)',
    AppLanguage.ja => '$count 件のダウンロードを削除しました',
  };

  String qualityPreferredHint(int quality) => switch (language) {
    AppLanguage.zhHant => '${quality}P · 可用時優先選擇',
    AppLanguage.en => '${quality}P · Preferred when available',
    AppLanguage.ja => '${quality}P · 利用可能な場合に優先',
  };

  String speedHint(String speed) => switch (language) {
    AppLanguage.zhHant => '${speed}x · 進入播放器自動套用',
    AppLanguage.en => '${speed}x · Applied when playback starts',
    AppLanguage.ja => '${speed}x · 再生開始時に適用',
  };

  String skipSecondsValue(int seconds) => switch (language) {
    AppLanguage.zhHant => '$seconds 秒',
    AppLanguage.en => '${seconds}s',
    AppLanguage.ja => '$seconds秒',
  };

  String updateUpToDate(String version) => switch (language) {
    AppLanguage.zhHant => '已是最新版本（$version）',
    AppLanguage.en => 'You’re on the latest version ($version)',
    AppLanguage.ja => '最新バージョンです（$version）',
  };

  String updateAvailable(String version) => switch (language) {
    AppLanguage.zhHant => '發現新版本 $version',
    AppLanguage.en => 'New version $version available',
    AppLanguage.ja => '新しいバージョン $version があります',
  };

  /// 观看时长的可读文案（如「2 小時 15 分」/「2h 15m」/「2 時間 15 分」）。
  String watchStatsDuration(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    return switch (language) {
      AppLanguage.zhHant =>
        hours > 0
            ? (minutes > 0 ? '$hours 小時 $minutes 分' : '$hours 小時')
            : '$minutes 分鐘',
      AppLanguage.en =>
        hours > 0
            ? (minutes > 0 ? '${hours}h ${minutes}m' : '${hours}h')
            : '${minutes}m',
      AppLanguage.ja =>
        hours > 0
            ? (minutes > 0 ? '$hours 時間 $minutes 分' : '$hours 時間')
            : '$minutes 分',
    };
  }

  String watchStatsShareText(int totalSeconds, String topCategory) {
    final duration = watchStatsDuration(totalSeconds);
    return '$watchStatsSharePrefix $duration · '
        '$watchStatsShareGenrePrefix $topCategory';
  }
}

class _AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _AppStringsDelegate();

  @override
  bool isSupported(Locale locale) {
    return locale.languageCode == 'zh' ||
        locale.languageCode == 'en' ||
        locale.languageCode == 'ja';
  }

  @override
  Future<AppStrings> load(Locale locale) {
    final language = switch (locale.languageCode) {
      'en' => AppLanguage.en,
      'ja' => AppLanguage.ja,
      _ => AppLanguage.zhHant,
    };
    return SynchronousFuture(AppStrings._(language));
  }

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppStrings> old) => false;
}

const _zhHant = <String, String>{
  'settingsTitle': '設定',
  'settingsHint': '外觀、播放與語言',
  'localCacheTitle': '本地快取',
  'localCacheHint': '快取、離線下載與儲存空間',
  'storageManageSection': '管理',
  'screenshot': '截圖',
  'screenshotSaving': '正在儲存畫格…',
  'screenshotSaved': '已儲存到相簿',
  'screenshotPermissionDenied': '需要相簿權限才能儲存截圖',
  'screenshotUnsupported': '此來源或平台暫不支援截圖',
  'screenshotFailed': '截圖失敗，請稍後再試',
  'brightnessGesture': '亮度',
  'volumeGesture': '音量',
  'holdSpeedHint': '2x 倍速播放中',
  'playbackSpeed': '播放速度',
  'qualityLabel': '清晰度',
  'qualitySwitchFailed': '切換清晰度失敗，已保持目前播放',
  'homeTab': '首頁',
  'discoverTab': '發現',
  'libraryTab': '收藏',
  'profileTab': '我的',
  'tagline': '私人放映廳',
  'homeTagline': 'hanime1 非官方客戶端',
  'tagRoaming': '瀏覽標籤',
  'watchNow': '立即觀看',
  'continueWatching': '繼續觀看',
  'discoverTitle': '發現',
  'refresh': '重新整理',
  'genreAll': '全部',
  'sortOverall': '綜合',
  'sortLatest': '最新',
  'sortWeek': '本週',
  'sortMostViewed': '最多觀看',
  'sortTopRated': '好評',
  'libraryHeading': '片庫',
  'searchHint': '搜尋影片、標籤、社團',
  'retry': '重試',
  'loadMore': '載入更多',
  'endOfList': '已經到底了',
  'noResultsTitle': '沒有找到相關影片',
  'noResultsHint': '換個關鍵詞試試，或切換分類',
  'startTitle': '從一個關鍵詞或分類開始',
  'startHint': '也可以直接看看最新上架',
  'recentSearches': '最近搜尋',
  'removeSearchHistory': '移除搜尋記錄',
  'hotRankingTitle': '熱門排行',
  'hotRankingHint': '依觀看次數排序',
  'clear': '清除',
  'browseLatest': '看看最新上架',
  'libraryTitle': '收藏',
  'librarySubtitle': '只保存在本機 · 無需網路即可查看',
  'clearHistoryTitle': '清除觀看歷史？',
  'clearHistoryBody': '只影響本機記錄，收藏不會受影響。',
  'cancel': '取消',
  'emptyFavoritesTitle': '收藏夾還空著',
  'emptyFavoritesBody': '點開任意影片，點右上角書籤按鈕即可收藏。\n收藏只保存在本機，換裝置不會同步。',
  'emptyHistoryTitle': '還沒有觀看記錄',
  'emptyHistoryBody': '播放過的影片會出現在這裡，\n下次可以從上次的進度繼續。',
  'emptyLibraryAction': '去首頁逛逛',
  'emptyDownloadsTitle': '還沒有離線下載',
  'emptyDownloadsBody': '在詳情頁點下載按鈕，保存後飛航模式也能看',
  'profileTitle': '我的',
  'localModeHint': '本地模式 · 無需登入',
  'appearanceSection': '外觀',
  'themeLabel': '主題',
  'glassLabel': '玻璃質感',
  'glassHint': 'Apple 克制 / 果凍',
  'presetRestrained': '克制',
  'presetJelly': '果凍',
  'reduceTransparency': '降低透明度',
  'reduceTransparencyHint': '玻璃變實色，低階機更省電',
  'glassLabTitle': '玻璃參數實驗室',
  'glassLabHint': '拖動滑桿即時預覽，調整會套用到全站玻璃',
  'glassBlurLabel': '模糊 Blur',
  'glassRefractionLabel': '折射 Refraction',
  'glassPreviewLabel': '即時預覽',
  'glassResetTuning': '重設為預設',
  'playbackSection': '播放',
  'defaultQuality': '預設畫質',
  'qualityAuto': '自動',
  'qualityAutoHint': '自動 · 優先 720P 及以下最高檔',
  'defaultSpeed': '預設倍速',
  'skipIntroLabel': '片頭跳過',
  'skipOutroLabel': '片尾跳過',
  'skipIntroHint': '播放開始時顯示「跳過片頭」按鈕',
  'skipOutroHint': '接近結尾時顯示「跳過片尾」按鈕',
  'skipOff': '關閉',
  'skipIntroAction': '跳過片頭',
  'skipOutroAction': '跳過片尾',
  'introSkippedHint': '已跳過片頭',
  'outroSkippedHint': '已跳過片尾',
  'storageSection': '儲存',
  'imageCache': '圖片快取',
  'imageCacheHint': '封面與海報縮圖',
  'responseCache': '回應快取',
  'responseCacheHint': '頁面 HTML / JSON 快照',
  'offlineDownloads': '離線下載',
  'offlineDownloadsHint': '影片檔案，清理快取不會刪除',
  'wifiOnly': '僅 Wi-Fi 下載',
  'wifiOnlyHint': '行動網路下不自動開始下載',
  'clearCaches': '一鍵清理快取',
  'clearCachesTitle': '清理快取？',
  'clearCachesBody': '會清空圖片與頁面回應快取，收藏、觀看歷史和離線下載不會受影響。',
  'clearDone': '快取已清理',
  'clearFailed': '清理失敗，請稍後重試',
  'manageDownloads': '管理',
  'downloadsManagerTitle': '下載管理',
  'downloadsManagerHint': '離線影片、儲存佔用與快取清理',
  'storageUsageTitle': '儲存佔用',
  'storageTotal': '合計',
  'downloadsFilesHint': '已下載與進行中的影片檔案',
  'clearCompletedDownloads': '清除已完成',
  'clearCompletedTitle': '清除已下載影片？',
  'downloadsClearFailed': '清除下載失敗，請稍後重試',
  'aboutTitle': '關於 chisa',
  'aboutHint': '版本資訊、開源授權與更新檢查',
  'aboutInfoSection': '應用程式資訊',
  'repositoryLabel': '原始碼儲存庫',
  'repositoryValue': 'github.com/chitsanfei/chisa',
  'updateSection': '更新',
  'checkUpdate': '檢查更新',
  'checkUpdateHint': '從 GitHub Releases 取得最新版本',
  'checkingUpdate': '正在檢查更新…',
  'updateFailed': '檢查更新失敗，請稍後重試',
  'updateCurrentLabel': '目前版本',
  'updateLatestLabel': '最新版本',
  'releaseNotesLabel': '更新說明',
  'copyUpdateLink': '複製下載連結',
  'updateLinkCopied': '已複製更新連結',
  'licensesLabel': '開源授權',
  'licensesHint': '查看第三方套件授權',
  'aboutSection': '關於',
  'versionLabel': '版本',
  'natureLabel': '性質',
  'natureValue': '非官方瀏覽客戶端',
  'contentLabel': '內容',
  'contentValue': '版權歸原站與權利人',
  'languageSection': '語言',
  'languageHint': '切換介面語言',
  'themeSystem': '跟隨系統',
  'themeLight': '淺色 · 暖白紙感',
  'themeDark': '深色 · 影院風格',
  'themeSystemShort': '跟隨',
  'themeLightShort': '淺色',
  'themeDarkShort': '深色',
  'amoledTheme': 'AMOLED 純黑',
  'amoledThemeHint': '深色模式下使用純黑背景，更省電',
  'dynamicColor': 'Material You 動態取色',
  'dynamicColorHint': 'Android 12+ 跟隨桌布取色（自動回退）',
  'loading': '讀取中…',
  'watchStatsTitle': '觀看統計',
  'watchStatsHint': '本週觀看時長與類型分佈',
  'watchStatsWeekLabel': '本週已觀看',
  'watchStatsGenreTitle': '類型分佈',
  'watchStatsEmptyTitle': '本週還沒有觀看記錄',
  'watchStatsEmptyHint': '播放影片後，這裡會統計本週時長與類型分佈',
  'watchStatsShare': '分享觀影卡片',
  'watchStatsCardCaption': '本週觀影',
  'watchStatsUncategorized': '未分類',
  'watchStatsSharePrefix': '本週在 chisa 觀看了',
  'watchStatsShareGenrePrefix': '最常看',
  'downloadNotificationTitle': 'chisa 離線下載',
  'downloadQueuedStatus': '排隊中',
  'downloadRunningStatus': '下載中',
};

const _en = <String, String>{
  'settingsTitle': 'Settings',
  'settingsHint': 'Appearance, playback & language',
  'localCacheTitle': 'Local cache',
  'localCacheHint': 'Cache, offline downloads & storage',
  'storageManageSection': 'Manage',
  'screenshot': 'Screenshot',
  'screenshotSaving': 'Saving frame…',
  'screenshotSaved': 'Saved to Photos',
  'screenshotPermissionDenied':
      'Photo library permission is required to save screenshots',
  'screenshotUnsupported':
      'Screenshot is not available for this source or platform',
  'screenshotFailed': 'Couldn’t save the screenshot. Try again later',
  'brightnessGesture': 'Brightness',
  'volumeGesture': 'Volume',
  'holdSpeedHint': 'Playing at 2× speed',
  'playbackSpeed': 'Playback speed',
  'qualityLabel': 'Quality',
  'qualitySwitchFailed': 'Couldn’t switch quality. Keeping current playback',
  'homeTab': 'Home',
  'discoverTab': 'Discover',
  'libraryTab': 'Favorites',
  'profileTab': 'Me',
  'tagline': 'Private screening room',
  'homeTagline': 'Unofficial hanime1 client',
  'tagRoaming': 'Browse tags',
  'watchNow': 'Watch now',
  'continueWatching': 'Continue watching',
  'discoverTitle': 'Discover',
  'refresh': 'Refresh',
  'genreAll': 'All',
  'sortOverall': 'Overall',
  'sortLatest': 'Latest',
  'sortWeek': 'This week',
  'sortMostViewed': 'Most viewed',
  'sortTopRated': 'Top rated',
  'libraryHeading': 'Library',
  'searchHint': 'Search films, tags, studios',
  'retry': 'Retry',
  'loadMore': 'Load more',
  'endOfList': 'You’ve reached the end',
  'noResultsTitle': 'No films found',
  'noResultsHint': 'Try another keyword or category',
  'startTitle': 'Start with a keyword or category',
  'startHint': 'Or browse the latest releases',
  'recentSearches': 'Recent searches',
  'removeSearchHistory': 'Remove search',
  'hotRankingTitle': 'Trending',
  'hotRankingHint': 'Sorted by views',
  'clear': 'Clear',
  'browseLatest': 'Browse latest releases',
  'libraryTitle': 'Library',
  'librarySubtitle': 'Stored on this device · Works offline',
  'clearHistoryTitle': 'Clear watch history?',
  'clearHistoryBody': 'Only local history is removed. Favorites are kept.',
  'cancel': 'Cancel',
  'emptyFavoritesTitle': 'Your favorites are empty',
  'emptyFavoritesBody': 'Open any film and tap the bookmark button.\nFavorites stay on this device and don’t sync.',
  'emptyHistoryTitle': 'No watch history yet',
  'emptyHistoryBody': 'Films you watch will appear here,\nso you can resume where you left off.',
  'emptyLibraryAction': 'Browse films',
  'emptyDownloadsTitle': 'No offline downloads yet',
  'emptyDownloadsBody':
      'Tap the download button on a film to save it for offline viewing.',
  'profileTitle': 'Me',
  'localModeHint': 'Local mode · No account needed',
  'appearanceSection': 'Appearance',
  'themeLabel': 'Theme',
  'glassLabel': 'Glass finish',
  'glassHint': 'Apple restrained / Jelly',
  'presetRestrained': 'Restrained',
  'presetJelly': 'Jelly',
  'reduceTransparency': 'Reduce transparency',
  'reduceTransparencyHint': 'Solid glass; easier on low-end devices',
  'glassLabTitle': 'Glass lab',
  'glassLabHint': 'Drag to preview live; changes apply to glass everywhere',
  'glassBlurLabel': 'Blur',
  'glassRefractionLabel': 'Refraction',
  'glassPreviewLabel': 'Live preview',
  'glassResetTuning': 'Reset to default',
  'playbackSection': 'Playback',
  'defaultQuality': 'Default quality',
  'qualityAuto': 'Auto',
  'qualityAutoHint': 'Auto · Highest up to 720P',
  'defaultSpeed': 'Default speed',
  'skipIntroLabel': 'Skip intro',
  'skipOutroLabel': 'Skip outro',
  'skipIntroHint': 'Show a “Skip intro” button when playback starts',
  'skipOutroHint': 'Show a “Skip outro” button near the end',
  'skipOff': 'Off',
  'skipIntroAction': 'Skip intro',
  'skipOutroAction': 'Skip outro',
  'introSkippedHint': 'Intro skipped',
  'outroSkippedHint': 'Outro skipped',
  'storageSection': 'Storage',
  'imageCache': 'Image cache',
  'imageCacheHint': 'Covers and poster thumbnails',
  'responseCache': 'Response cache',
  'responseCacheHint': 'Page HTML / JSON snapshots',
  'offlineDownloads': 'Offline downloads',
  'offlineDownloadsHint': 'Video files; clearing caches won’t remove them',
  'wifiOnly': 'Wi-Fi only downloads',
  'wifiOnlyHint': 'Don’t start downloads on mobile data',
  'clearCaches': 'Clear all caches',
  'clearCachesTitle': 'Clear caches?',
  'clearCachesBody': 'This clears image and page caches. Favorites, watch history and downloads are kept.',
  'clearDone': 'Caches cleared',
  'clearFailed': 'Couldn’t clear caches. Try again.',
  'manageDownloads': 'Manage',
  'downloadsManagerTitle': 'Download manager',
  'downloadsManagerHint': 'Offline videos, storage usage and cache cleanup',
  'storageUsageTitle': 'Storage usage',
  'storageTotal': 'Total',
  'downloadsFilesHint': 'Completed and in-progress video files',
  'clearCompletedDownloads': 'Clear completed',
  'clearCompletedTitle': 'Clear completed downloads?',
  'downloadsClearFailed': 'Couldn’t remove downloads. Try again.',
  'aboutTitle': 'About chisa',
  'aboutHint': 'Version info, open-source licenses and update check',
  'aboutInfoSection': 'App info',
  'repositoryLabel': 'Source repository',
  'repositoryValue': 'github.com/chitsanfei/chisa',
  'updateSection': 'Updates',
  'checkUpdate': 'Check for updates',
  'checkUpdateHint': 'Fetch the latest release from GitHub Releases',
  'checkingUpdate': 'Checking for updates…',
  'updateFailed': 'Couldn’t check for updates. Try again.',
  'updateCurrentLabel': 'Current version',
  'updateLatestLabel': 'Latest version',
  'releaseNotesLabel': 'Release notes',
  'copyUpdateLink': 'Copy release link',
  'updateLinkCopied': 'Release link copied',
  'licensesLabel': 'Open-source licenses',
  'licensesHint': 'View third-party package licenses',
  'aboutSection': 'About',
  'versionLabel': 'Version',
  'natureLabel': 'Nature',
  'natureValue': 'Unofficial browser client',
  'contentLabel': 'Content',
  'contentValue': 'Rights belong to the original site and rights holders',
  'languageSection': 'Language',
  'languageHint': 'Switch display language',
  'themeSystem': 'Follow system',
  'themeLight': 'Light · Warm paper',
  'themeDark': 'Dark · Cinema style',
  'themeSystemShort': 'Auto',
  'themeLightShort': 'Light',
  'themeDarkShort': 'Dark',
  'amoledTheme': 'AMOLED pure black',
  'amoledThemeHint': 'Use true black surfaces in dark mode',
  'dynamicColor': 'Material You dynamic color',
  'dynamicColorHint': 'Follow wallpaper colors on Android 12+ (auto fallback)',
  'loading': 'Loading…',
  'watchStatsTitle': 'Watch stats',
  'watchStatsHint': 'Weekly watch time and genre mix',
  'watchStatsWeekLabel': 'Watched this week',
  'watchStatsGenreTitle': 'Genre mix',
  'watchStatsEmptyTitle': 'No watch time this week yet',
  'watchStatsEmptyHint':
      'Play a film and this page will track weekly watch time and genre mix',
  'watchStatsShare': 'Share watch card',
  'watchStatsCardCaption': 'Weekly watch',
  'watchStatsUncategorized': 'Uncategorized',
  'watchStatsSharePrefix': 'Watched on chisa this week:',
  'watchStatsShareGenrePrefix': 'Top genre:',
  'downloadNotificationTitle': 'chisa offline download',
  'downloadQueuedStatus': 'Queued',
  'downloadRunningStatus': 'Downloading',
};

const _ja = <String, String>{
  'settingsTitle': '設定',
  'settingsHint': '外観・再生・言語',
  'localCacheTitle': 'ローカルキャッシュ',
  'localCacheHint': 'キャッシュ・オフライン保存・ストレージ',
  'storageManageSection': '管理',
  'screenshot': 'スクリーンショット',
  'screenshotSaving': 'フレームを保存中…',
  'screenshotSaved': 'フォトライブラリに保存しました',
  'screenshotPermissionDenied': '保存するには写真へのアクセス許可が必要です',
  'screenshotUnsupported': 'この再生元または環境ではスクリーンショットを利用できません',
  'screenshotFailed': 'スクリーンショットを保存できませんでした',
  'brightnessGesture': '明るさ',
  'volumeGesture': '音量',
  'holdSpeedHint': '2倍速で再生中',
  'playbackSpeed': '再生速度',
  'qualityLabel': '画質',
  'qualitySwitchFailed': '画質を切り替えられませんでした。現在の再生を続けます',
  'homeTab': 'ホーム',
  'discoverTab': '発見',
  'libraryTab': 'お気に入り',
  'profileTab': 'マイ',
  'tagline': 'プライベート上映室',
  'homeTagline': 'hanime1 非公式クライアント',
  'tagRoaming': 'タグから探す',
  'watchNow': '今すぐ視聴',
  'continueWatching': '続きを視聴',
  'discoverTitle': '発見',
  'refresh': '更新',
  'genreAll': 'すべて',
  'sortOverall': '総合',
  'sortLatest': '最新',
  'sortWeek': '今週',
  'sortMostViewed': '再生数',
  'sortTopRated': '高評価',
  'libraryHeading': 'ライブラリ',
  'searchHint': '作品・タグ・サークルを検索',
  'retry': '再試行',
  'loadMore': 'もっと見る',
  'endOfList': '最後まで表示しました',
  'noResultsTitle': '作品が見つかりません',
  'noResultsHint': '別のキーワードやカテゴリを試してください',
  'startTitle': 'キーワードかカテゴリから始めましょう',
  'startHint': '新着作品を見ることもできます',
  'recentSearches': '最近の検索',
  'removeSearchHistory': '検索履歴を削除',
  'hotRankingTitle': '人気ランキング',
  'hotRankingHint': '再生回数順',
  'clear': '消去',
  'browseLatest': '新着作品を見る',
  'libraryTitle': 'ライブラリ',
  'librarySubtitle': 'この端末に保存・オフラインでも閲覧可',
  'clearHistoryTitle': '視聴履歴を消去しますか？',
  'clearHistoryBody': '端末内の履歴のみ削除されます。お気に入りは残ります。',
  'cancel': 'キャンセル',
  'emptyFavoritesTitle': 'お気に入りはまだ空です',
  'emptyFavoritesBody': '作品を開いてブックマークを押すと追加できます。\nお気に入りは端末内にのみ保存されます。',
  'emptyHistoryTitle': '視聴履歴はまだありません',
  'emptyHistoryBody': '再生した作品がここに表示され、\n続きから再生できます。',
  'emptyLibraryAction': '作品を見に行く',
  'emptyDownloadsTitle': 'オフライン保存はまだありません',
  'emptyDownloadsBody': '作品詳細のダウンロードボタンから保存すると、オフラインでも視聴できます。',
  'profileTitle': 'マイ',
  'localModeHint': 'ローカルモード・ログイン不要',
  'appearanceSection': '外観',
  'themeLabel': 'テーマ',
  'glassLabel': 'ガラス質感',
  'glassHint': 'Apple 控えめ / ゼリー',
  'presetRestrained': '控えめ',
  'presetJelly': 'ゼリー',
  'reduceTransparency': '透明度を下げる',
  'reduceTransparencyHint': 'ガラスを不透明にして省電力に',
  'glassLabTitle': 'ガラス実験室',
  'glassLabHint': 'スライダーで即時プレビュー。変更はアプリ全体のガラスに反映',
  'glassBlurLabel': 'ぼかし Blur',
  'glassRefractionLabel': '屈折 Refraction',
  'glassPreviewLabel': 'ライブプレビュー',
  'glassResetTuning': 'デフォルトに戻す',
  'playbackSection': '再生',
  'defaultQuality': '画質の初期値',
  'qualityAuto': '自動',
  'qualityAutoHint': '自動 · 720P以下の最高画質',
  'defaultSpeed': '再生速度の初期値',
  'skipIntroLabel': 'OPスキップ',
  'skipOutroLabel': 'EDスキップ',
  'skipIntroHint': '再生開始時に「OPをスキップ」を表示',
  'skipOutroHint': '終盤に「EDをスキップ」を表示',
  'skipOff': 'オフ',
  'skipIntroAction': 'OPをスキップ',
  'skipOutroAction': 'EDをスキップ',
  'introSkippedHint': 'OPをスキップしました',
  'outroSkippedHint': 'EDをスキップしました',
  'storageSection': 'ストレージ',
  'imageCache': '画像キャッシュ',
  'imageCacheHint': 'カバーとポスターのサムネイル',
  'responseCache': 'レスポンスキャッシュ',
  'responseCacheHint': 'ページのHTML / JSONスナップショット',
  'offlineDownloads': 'オフライン保存',
  'offlineDownloadsHint': '動画ファイルはキャッシュ削除の対象外',
  'wifiOnly': 'Wi-Fi接続時のみ保存',
  'wifiOnlyHint': 'モバイル通信では自動で開始しません',
  'clearCaches': 'キャッシュを一括削除',
  'clearCachesTitle': 'キャッシュを削除しますか？',
  'clearCachesBody': '画像とページのキャッシュを削除します。お気に入り、視聴履歴、オフライン保存は残ります。',
  'clearDone': 'キャッシュを削除しました',
  'clearFailed': '削除に失敗しました。後でもう一度お試しください。',
  'manageDownloads': '管理',
  'downloadsManagerTitle': 'ダウンロード管理',
  'downloadsManagerHint': 'オフライン動画・ストレージ使用量・キャッシュ整理',
  'storageUsageTitle': 'ストレージ使用量',
  'storageTotal': '合計',
  'downloadsFilesHint': '完了済み・進行中の動画ファイル',
  'clearCompletedDownloads': '完了済みを削除',
  'clearCompletedTitle': '完了したダウンロードを削除しますか？',
  'downloadsClearFailed': 'ダウンロードを削除できませんでした。後でもう一度お試しください。',
  'aboutTitle': 'chisa について',
  'aboutHint': 'バージョン情報・オープンソースライセンス・更新確認',
  'aboutInfoSection': 'アプリ情報',
  'repositoryLabel': 'ソースリポジトリ',
  'repositoryValue': 'github.com/chitsanfei/chisa',
  'updateSection': '更新',
  'checkUpdate': '更新を確認',
  'checkUpdateHint': 'GitHub Releases から最新バージョンを取得',
  'checkingUpdate': '更新を確認中…',
  'updateFailed': '更新を確認できませんでした。後でもう一度お試しください。',
  'updateCurrentLabel': '現在のバージョン',
  'updateLatestLabel': '最新バージョン',
  'releaseNotesLabel': '更新内容',
  'copyUpdateLink': 'リリースリンクをコピー',
  'updateLinkCopied': 'リリースリンクをコピーしました',
  'licensesLabel': 'オープンソースライセンス',
  'licensesHint': 'サードパーティライブラリのライセンスを表示',
  'aboutSection': 'このアプリについて',
  'versionLabel': 'バージョン',
  'natureLabel': '性質',
  'natureValue': '非公式ブラウザクライアント',
  'contentLabel': 'コンテンツ',
  'contentValue': '著作権は元サイトと権利者に帰属します',
  'languageSection': '言語',
  'languageHint': '表示言語を切り替える',
  'themeSystem': 'システムに従う',
  'themeLight': 'ライト · 温かい紙調',
  'themeDark': 'ダーク · シネマ調',
  'themeSystemShort': '自動',
  'themeLightShort': 'ライト',
  'themeDarkShort': 'ダーク',
  'amoledTheme': 'AMOLED ピュアブラック',
  'amoledThemeHint': 'ダークモードで純黒背景を使用して省電力に',
  'dynamicColor': 'Material You ダイナミックカラー',
  'dynamicColorHint': 'Android 12+ で壁紙の色を反映（非対応時は自動でフォールバック）',
  'loading': '読み込み中…',
  'watchStatsTitle': '視聴統計',
  'watchStatsHint': '今週の視聴時間とジャンル内訳',
  'watchStatsWeekLabel': '今週の視聴時間',
  'watchStatsGenreTitle': 'ジャンル内訳',
  'watchStatsEmptyTitle': '今週の視聴記録はまだありません',
  'watchStatsEmptyHint': '作品を再生すると、今週の視聴時間とジャンル内訳が記録されます',
  'watchStatsShare': '視聴カードを共有',
  'watchStatsCardCaption': '今週の視聴',
  'watchStatsUncategorized': '未分類',
  'watchStatsSharePrefix': '今週 chisa で視聴:',
  'watchStatsShareGenrePrefix': '一番見たジャンル:',
  'downloadNotificationTitle': 'chisa オフライン保存',
  'downloadQueuedStatus': '待機中',
  'downloadRunningStatus': 'ダウンロード中',
};
