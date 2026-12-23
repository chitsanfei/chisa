# 验证记录（2026-12-16 · 第六轮 P2）

本轮四项：下载队列增强、Android 桌面小组件、AMOLED + Material You 动态取色、
观看统计页与可分享观影卡片。每项独立提交并单独记录验证范围。

- 环境：Windows 11，Flutter 3.50.2 / Dart 3.14.2；本机无 macOS / Xcode。
- 下文严格区分「静态检查 / 自动化测试通过」与「未在真机验证」。
- 每项提交前执行 `flutter analyze` 与完整 `flutter test`。

## 1. 下载队列增强

提交：`feat(downloads): retry queue with foreground progress notifications`

### 自动化验证（通过）

- `test/features/download_queue_enhancements_test.dart`
  - 瞬时网络错误自动重试 1 次后完成，重新开始时保留已收到字节（500/1000），
    进度通知收到 `50%` 文案并在完成后取消；
  - 自动重试用尽（2 次）后标为失败并记录 `retryCount`，手动 `retry` 会重新解析
    最新直链（断言使用新 URL）并保留 `.part` 字节进度，成功后重试计数清零；
  - 仅 Wi-Fi 开关持久化：读取已保存的 `false` 后允许非 Wi-Fi 下载，切回 `true`
    写回本机存储；
  - 前台进度条组件显示当前下载标题与 `下載中 42%`。
- `test/features/downloads_notifier_test.dart`：原有排队 / 暂停 / 继续 / 仅 Wi-Fi
  失败行为保持通过。
- `test/data/download_repository_test.dart`：`.part` 重启恢复、Range 206 续传、
  服务端忽略 Range 返回 200 时从零重写、坏数据 / 文件丢失回退全部通过。
- `flutter analyze`：无问题；完整 `flutter test`：165 项全部通过。

### 本轮实现要点

- `DownloadEntry` 增加持久化字段 `retryCount`；瞬时错误（超时、连接失败、
  5xx 等）自动重试最多 2 次，手动重试会尝试重抓同画质最新直链（失败回落原直链）。
- 新增可注入的 `DownloadProgressNotifier`（Android 常驻进度通知，仅前台下载时更新）
  与底部前台进度条 `DownloadProgressBanner`；暂停、失败、完成、移除时取消通知。
- 失败条目的点击 / 按钮改为调用 `retry`；仅 Wi-Fi 开关继续由「我的 → 存储」控制。

### 未验证项

- 未在 Android 真机 / 模拟器安装本轮 APK，未目视确认系统通知栏进度样式、
  Android 13+ 通知权限弹窗与实际 Wi-Fi / 移动网络切换切换时的后台行为；
  系统通知实现仅通过静态检查与接口注入测试覆盖逻辑调用。

## 2. Android 桌面小组件（继续观看 / 最近更新）

提交：`feat(widget): add Android continue watching and recent updates widget`

### 自动化验证与构建（通过）

- `test/core/home_widget_snapshot_test.dart`：快照跳过已看完 / 零进度 / 重复条目，
  继续观看最多 2 条、最近更新最多 3 条并优先「最新 / 新作 / 上架」泳道；JSON 往返与
  坏数据容错。
- `test/core/home_widget_sync_test.dart`：历史与首页同步互不覆盖、相同内容不重复推送、
  重启后从本机缓存恢复最近更新、原生桥异常不影响本地快照；`HomeWidgetSyncHost`
  监听历史推送继续观看；首页加载 mock feed 后推送 `moon-monologue / day-dream /
  tide-between` 为最近更新。
- `test/core/deep_link_test.dart`：`chisa://watch/<id>/play?t=<秒>` 映射到播放续播路由，
  缺失 / 非法 / 负数 `t` 回退为不带进度的播放路由。
- `flutter analyze`：无问题。
- `flutter build apk --debug`：成功生成 `build/app/outputs/flutter-apk/app-debug.apk`
  （Gradle 190s），Kotlin 编译与资源链接通过；合并后的 `AndroidManifest.xml` 包含
  `me.chitsanfei.chisa.ChisaWidgetProvider` 与 `APPWIDGET_UPDATE` 过滤器。
- 完整 `flutter test`：173 项全部通过。

### 本轮实现要点

- 原生：`ChisaWidgetProvider`（`RemoteViews` 布局 `res/layout/chisa_widget.xml`、
  `res/xml/chisa_widget_info.xml`、圆角背景、三语字符串），读取 `chisa_widget`
  SharedPreferences 快照，最多展示 2 条继续观看与 3 条最近更新；条目点击通过
  PendingIntent 发送 `chisa://` 深链，整卡点击回到应用。
- Flutter：`HomeWidgetSnapshot` / `HomeWidgetService` 合并并本地持久化快照，内容相同跳过
  推送；`HomeWidgetSyncHost` 全局监听历史，首页在 feed 更新时同步最近更新；
  `MainActivity` 注册 `me.chitsanfei.chisa/widget` MethodChannel 写入快照并刷新桌面。

### 未验证项

- 未在 Android 真机 / 模拟器把小组件添加到桌面，未目视验证 RemoteViews 在真实 Launcher
  的字号、截断、深色壁纸表现、点击深链冷 / 热启动路径与 30 分钟系统周期刷新；
  本轮只完成 debug APK 编译与 Manifest 静态核对。iOS 无桌面小组件实现。


## 3. AMOLED 纯黑主题 + Material You 动态取色

提交：`feat(theme): add AMOLED black theme and Material You dynamic color`

### 自动化验证与构建（通过）

- `test/features/theme_appearance_test.dart`
  - `ThemeAppearance` 持久化到 `chisa.themeAppearance.v1` 并在新容器重启后恢复；
    坏 JSON 回退默认（均关闭）；
  - `AppTheme.dark(amoled: true)` 的 `AppColors` 背景 / 顶部背景 / 基础表面为
    `#000000`（亮度 0），文字主色仍保持高亮度，默认 `AppTheme.dark()` 仍是 `AppColors.dark`；
  - 动态取色覆盖 `accent / accentSoft / warm / cool` 并同步到 `ColorScheme.primary`，
    浅色下自动压暗强调色保证对比；AMOLED 与动态取色叠加时背景仍为纯黑；
  - 设置页 Widget 测试：深色模式下进入「我的 → 外观」，切换 AMOLED 开关后主题背景立即为
    纯黑色；切换动态取色开关后主题强调色立即变为注入的壁纸色板主色，选择写入本机存储。
- `flutter analyze`：无问题。
- `flutter build apk --debug`：成功（Gradle 361.2s，Kotlin 新通道编译通过），产物
  `build/app/outputs/flutter-apk/app-debug.apk`。
- 完整 `flutter test`：178 项全部通过。

### 本轮实现要点

- 新增 `ThemeAppearance` / `themeAppearanceProvider`（`chisa.themeAppearance.v1`），
  「我的 → 外观」新增 AMOLED 纯黑与 Material You 动态取色两个开关，可单独或同时开启。
- `AppColors.darkAmoled`：背景、顶部背景、基础表面纯黑，表面高亮与暗角压暗；
  `AppColors.withDynamicPalette` 用壁纸色板覆盖强调色系并计算对比度合适的 `onAccent`。
- 新增 `DynamicColorSource` / `MethodChannelDynamicColorSource`（通道
  `me.chitsanfei.chisa/dynamic_colors`，方法 `readPalette`）与 `DynamicPalette`；
  `MainActivity` 在 Android 12+ 读取系统 `system_accent1/2/3` 色板，低版本或读取失败返回
  null，仍可注入假来源做测试。
- `AppTheme.dark({amoled, palette})` / `AppTheme.light({palette})` 组合两套选项，
  `ChisaApp` 按设置切换并保持默认调用结果不变。

### 未验证项

- 未在 Android 12+ 真机 / 模拟器验证系统壁纸取色的实际色彩、OLED 屏幕上的纯黑显示效果、
  开关即时切换的目视观感；原生通道仅通过 debug APK 编译与 Dart 侧注入测试覆盖。
- iOS / 桌面无 Material You 取色（来源返回 null 并回退默认玫瑰配色）。

## 4. 观看统计页与可分享的观影卡片

提交：`feat(stats): add weekly watch stats and shareable watch card`

### 自动化验证（通过）

- `test/core/watch_stats_test.dart`
  - 自然周从周一开始，只统计本周一至周日记录（上周日与下周一数据被排除），
    七天明细、分类累计、百分比与最大单日时长计算正确；
  - 空数据为空快照；无标签影片以空类型名统计并可在展示层本地化；
  - 超过 35 天的旧日期在写入时裁剪；JSON 往返、版本过新、非法 key / 负值 / 坏类型容错；
  - `WatchTimeTracker` 忽略拖动前进 / 回退跳转，累计满 5 秒与暂停时输出整秒并保留不足一秒余数；
  - 统计记录并发写入串行化并持久化到 `chisa.watchStats.v1`，新容器重启后恢复；
    坏 JSON 与写入失败（模拟磁盘错误）按空统计 / 内存状态继续。
- `test/features/player_resume_test.dart`：播放器播放时按进度增量累计观看时长，
  拖动到 60 秒不计入，切后台暂停后落盘为 6 秒且无标签归入空类型。
- `test/features/watch_stats_page_test.dart`
  - 统计页展示本周总时长「2 小時 30 分」、类型占比「奇幻 80% / 校園 20%」及周范围，
    上周记录不出现；点击分享按钮后通过注入的分享服务收到合法 PNG（校验 PNG 文件头）
    与分享文案「本週在 chisa 觀看了 2 小時 30 分 · 最常看 奇幻」；
  - 本周无记录时显示空态且不提供分享按钮；
  - 2.0x 字号下统计页滚动前后均无溢出；
  - 从「我的」点击观看统计入口可导航到统计页。
- `flutter analyze`：无问题。
- 完整 `flutter test`：188 项全部通过。

### 本轮实现要点

- 新增观看统计模型与持久化：`WatchStatsData` / `WatchStatsDay` / `WatchStatsSnapshot`、
  `LocalWatchStatsRepository`（`chisa.watchStats.v1`）、`WatchStatsNotifier`
  （串行写入、失败静默）与 `watchStatsSnapshotProvider`（按可注入时钟计算当前自然周）。
- 播放器：`WatchTimeTracker` 只接受相邻采样之间正向且不超过 5 秒的增量，累计每 5 秒、
  暂停、切后台、切换视频或退出时调用统计记录；拖动与跳转不计入。
- UI：新增 `/stats` 路由与 `WatchStatsPage`，「我的」新增「觀看統計」入口；
  本周时长卡片、类型分布进度条、空态与 2.0x 字号适配。
- 观影卡片：`WatchCard` 展示本周时长、每日柱状图与前三类型占比（内部固定字号避免截图版式
  波动）；分享时用 `RepaintBoundary.toImage` 导出 PNG（2.5x），通过可注入的
  `WatchCardShareService` 写入临时文件并调起系统分享面板。

### 未验证项

- 未在 Android / iOS 真机或模拟器验证系统分享面板、临时 PNG 文件的实际写入与图片观感；
  分享流程仅在 Widget 测试中用假分享服务验证了 PNG 字节与文案，真实平台分享调用未执行。
- 观看时长按播放内容进度（倍速 2x 时按 2 倍内容时长累计）统计，未做后台 / 离线场景的真实
  时长校准；本轮无 Android 原生改动，未重新构建 APK。
