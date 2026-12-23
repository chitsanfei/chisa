# 验证记录（2026-12-17 · 第七轮 P2）

本轮四项：下载与离线缓存管理页、播放器手势控制与倍速 / 跳过片头片尾、
搜索历史与热门排行、关于页与检查更新。每项独立提交并单独记录验证范围。

- 环境：Windows 11，Flutter 3.50.2 / Dart 3.14.2；本机无 macOS / Xcode。
- 下文严格区分「静态检查 / 自动化测试通过」与「未在真机验证」。
- 每项提交前执行 `flutter analyze` 与完整 `flutter test`。

## 1. 下载与离线缓存管理页

提交：`feat(downloads): add download and offline cache manager page`

### 自动化验证（通过）

- `test/features/download_manager_test.dart`（新增 5 项）
  - `DownloadsNotifier.removeCompleted` 只删除已完成条目并逐个调用仓库删除，
    保留暂停 / 失败等未完成任务，持久化剩余列表；重复调用返回 0 且不再触碰仓库；
  - 管理页显示存储占用合计与小计（图片 300 B / 响应 1.5 KB / 下载 700 B → 合计 2.5 KB）、
    下载列表与数量；点击「一键清理缓存」弹出确认框，确认后调用缓存清理并提示「快取已清理」，
    列表与文件删除不受影响；
  - 点击「清除已完成」弹出确认框（含数量），确认后仅删除已完成任务、保留进行中任务，
    提示「已清除 1 個下載」，按钮变为不可用且存储占用提供者重新计算；
  - 单项删除按钮调用仓库删除并更新数量；暂停条目点击恢复开始下载，再次点击可暂停，
    释放请求后可再次恢复并完成；
  - 从收藏库「下載」标签的「管理」入口与「我的 → 存储」的「管理」入口均可通过
    `GoRouter` 进入 `/downloads` 管理页。
- `test/core/i18n_test.dart`：新增文案在繁體中文 / English / 日本語三套 map 键集合一致。
- 既有 `test/features/downloads_notifier_test.dart`、`test/data/download_repository_test.dart`、
  `test/data/storage_usage_test.dart`、`test/features/text_scale_test.dart` 等随完整套件通过。
- `flutter analyze`：无问题；完整 `flutter test`：193 项全部通过。

### 本轮实现要点

- `DownloadsNotifier.removeCompleted()`：删除全部已完成下载文件（复用 `DownloadRepository.remove`），
  保留未完成任务并持久化，返回删除数量。
- 新增 `DownloadManagerPage`（路由 `/downloads`）：顶部返回与标题，存储占用卡片（合计 +
  图片 / 响应 / 离线下载三项，`storageUsageProvider`）、确认后一键清理缓存
  （`StorageCleaner.clearCaches`）、离线下载列表（复用 `DownloadTile`：离线播放、暂停 / 继续 /
  重试、单项删除）以及确认后一键清除已完成下载；下载列表签名变化（完成、删除）时
  `ref.invalidate(storageUsageProvider)` 刷新占用。
- `DownloadTile` 为操作 / 删除按钮添加稳定的 `ValueKey`，单项删除后刷新存储占用；
  收藏页下载标签与「我的 → 存储」卡片增加进入管理页的「管理」按钮。

### 未验证项

- 未在 Android / iOS 真机或模拟器安装 APK，未目视验证管理页布局、字号放大、对话框与
  SnackBar，也未在真机上实际下载大文件后执行暂停 / 恢复 / 单删 / 一键清除并观察磁盘占用。
- 清理缓存测试用注入的假 `StorageCleaner` 验证调用，未在真机验证系统缓存管理器与响应缓存
  清理后的实际磁盘变化；存储占用统计依赖遍历目录，未验证大量文件或并发写入时的耗时。

## 2. 播放器手势控制与倍速 / 跳过片头片尾

提交：`feat(player): add swipe seek and skip intro/outro controls`

### 自动化验证（通过）

- `test/core/playback_settings_test.dart`
  - 默认画质、倍速与新增的 `introSkipSeconds` / `outroSkipSeconds` 一起持久化，
    新容器重启后恢复为 1080P / 1.5x / 10s / 20s；
  - 跳过秒数限制在 0–120（负数归 0、超限归 120），旧数据缺少字段按 0，非法字段
    不破坏整体解析；设置页 Widget 测试点击片头 10 秒 / 片尾 20 秒选项后状态与
    本机存储同步更新。
- `test/features/player_gesture_test.dart`：新增横向拖动测试，手势开始 /
  更新 / 结束回调均收到事件，横向拖动不会误触竖直亮度 / 音量回调；既有锁定单击、
  顶部按钮、竖直拖动测试保持通过。
- `test/features/player_chrome_test.dart`：片头窗口（位置 4s、阈值 10s）显示
  「跳過片頭」并触发回调、不显示片尾按钮；片尾窗口（剩 8s、阈值 20s）显示
  「跳過片尾」并触发回调、不显示片头按钮；既有倍速 / 画质菜单、时间、重播与缓冲
  指示测试保持通过。
- `test/features/player_resume_test.dart`：使用假视频平台验证
  - 播放偏好 `introSkipSeconds: 10` 时播放页显示跳過片頭按钮，点击后对播放器
    发出 10 秒 seek；
  - 播放页横向拖动后对播放器发出大于 0 且小于 1 分钟的 seek 目标。
- `test/core/i18n_test.dart`：新增跳过相关文案三语键集合一致。
- `flutter analyze`：无问题；完整 `flutter test`：200 项全部通过。

### 本轮实现要点

- `PlaybackSettings` 增加 `introSkipSeconds` / `outroSkipSeconds`（默认 0，范围 0–120），
  `PlaybackSettingsNotifier` 增加 `setIntroSkipSeconds` / `setOutroSkipSeconds` 并持久化；
  「我的 → 播放」新增片头 / 片尾跳过选项（关闭 / 5、10、15 秒与关闭 / 10、20、30 秒）。
- `PlayerGestureOverlay` 增加可选横向拖动回调与片头 / 片尾参数，锁定状态下不响应；
  `PlayerChrome` 在片头窗口内显示「跳過片頭」、片尾窗口内显示「跳過片尾」，并支持
  注入回调；`PlayerPage` 实现横向拖动预览与松手 seek（全屏宽度约 90 秒）、
  `_skipIntro` 跳到设定秒数、`_skipOutro` 跳到结尾并暂停，同时使用本地化文案提示。
- 保留既有双击 ±10s、长按 2x、倍速菜单、画质菜单与控件隐藏逻辑。

### 未验证项

- 未在 Android / iOS 真机或模拟器上目视验证横屏 / 竖屏下手势与控件层的实际触控
  冲突、跳过按钮在真实屏幕尺寸与字号下的排版，以及跳过片尾后播放器在真实 MP4 上
  的完成 / 重播状态；横向手势与跳过按钮逻辑仅由单元 / Widget 测试及假视频平台覆盖。
- 未单独对 `PlayerPage._skipOutro` 做假平台集成测试（片尾按钮显示与回调由
  `PlayerChrome` 测试覆盖）；未在真机验证实际亮度 / 音量物理变化与速度切换听感。

## 3. 搜索历史与热门排行

提交：`feat(discover): add search history management and hot ranking`

### 自动化验证（通过）

- `test/core/search_history_test.dart`：新增单条删除测试，验证忽略大小写与首尾空白
  删除对应记录、缺失关键词无副作用、写入本机存储并在新容器重启后保持；既有 MRU
  去重 / 最多 10 条 / 清空 / 坏数据回退测试保持通过。
- `test/features/hot_ranking_provider_test.dart`（新增 2 项）
  - 热门排行以 `SearchQuery(sort: SearchSort.views, page: 1)`（空关键词、无分类）
    请求搜索仓库，返回结果截取前 5 部；
  - 搜索仓库抛错时静默返回空列表，不向上抛出错误。
- `test/features/discover_history_ranking_test.dart`（新增 3 项 Widget 测试）
  - 空关键词时同时显示「最近搜尋」chip 与「熱門排行」横向卡片（仓库返回 6 部只显示
    5 个排名项，含 `hot-rank-1` / `hot-rank-5`、无第 6 项）；点击单条移除按钮删除
    对应 chip 并持久化、不触发新搜索；点击「清除」清空历史后最近搜索区域隐藏、
    热门排行保留；
  - 点击历史 chip 后按该关键词搜索，结果影片显示，最近搜索 / 热门排行隐藏，
    历史按 MRU 移到最前；
  - 2.0x 字号下包含长关键词 chip 与热门排行的发现页无布局异常，向下滚动后仍无异常。
- `test/features/pages_test.dart`、`test/features/detail_tags_test.dart`：既有发现页
  搜索 / 标签跳转流程保持通过（热门排行已过滤与当前结果重复的影片）；
  `test/core/i18n_test.dart` 三语键集合一致。
- `flutter analyze`：无问题；完整 `flutter test`：206 项全部通过。

### 本轮实现要点

- `SearchHistoryNotifier.remove(keyword)`：忽略大小写与首尾空白删除单条历史并持久化，
  不存在时不写盘。
- 新增 `hotRankingProvider`：等待应用启动后用 `SearchQuery(sort: SearchSort.views)`
  请求搜索仓库取前 5 部，异常时返回空列表；发现页空关键词时监听并展示横向热门排行
  （排名角标、点击进详情），同时过滤与当前结果重复的影片；下拉刷新与刷新按钮会
  使热门排行失效重取。
- 发现页新增常驻「最近搜尋」区域：chip 点击搜索、独立 × 移除按钮、一键清空；
  原先仅出现在空态里的历史展示移除，避免与常驻区域重复。

### 未验证项

- 未在真机 / 模拟器上连接实际站点验证 `sort=views` 返回的热门排行内容、排序与封面
  加载，也未目视验证横向滚动手感与排名角标在浅色 / 深色主题下的观感；测试均使用
  假搜索仓库与内存存储。
- 未验证大量历史 / 超长关键词在真机上的输入法交互与无障碍朗读顺序，以及热门排行
  请求在弱网 / 离线时首屏占位到隐藏的过渡时序。

## 4. 关于页与检查更新

提交：`feat(about): add about page and update check`

### 自动化验证（通过）

- `test/core/update_checker_test.dart`（新增 4 项）
  - `normalizeVersion` 去掉 `v` 前缀与 `+build` 元数据；`compareVersions` 覆盖相等、
    `v` 前缀、多位数字段（`1.10.0 > 1.9.9`）、构建元数据忽略、预发布低于正式版
    （`1.0.0-beta < 1.0.0`）与预发布数字段比较，无法解析的文本按 0 处理；
  - 假 Dio `HttpClientAdapter` 返回 GitHub Release JSON（`tag_name: v0.2.0`、
    `html_url`、`body`），验证请求地址为
    `https://api.github.com/repos/chitsanfei/chisa/releases/latest`、`Accept` /
    `User-Agent: chisa` 请求头，结果规范化当前 / 最新版本、判断有更新并保留链接与更新说明；
  - 同版本（`v0.1.0`）判定无更新、缺少 `html_url` 时回退仓库 releases 地址；
    Release 缺少 `tag_name` 时抛出 `FormatException`。
- `test/features/about_page_test.dart`（新增 6 项 Widget 测试）
  - 关于页展示标题、运行时版本 `0.1.0 (build 7)`、源码仓库；点击检查更新后调用
    `UpdateChecker.check('0.1.0')`，显示「已是最新版本（0.1.0）」；
  - 有更新时展示「發現新版本 0.2.0」、当前 / 最新版本、更新说明与发布链接，点击
    「複製下載連結」通过剪贴板通道写入发布链接并提示「已複製更新連結」；
  - 检查中按钮禁用且不会重复发起检查（以 `Completer` 挂起）；检查异常后显示
    「檢查更新失敗，請稍後重試」，再次点击可恢复并显示已是最新；
  - 点击开源授权入口打开 `LicensePage`；
  - 从「我的」页滚动到「關於」卡片（`about-page-entry`）点击后进入 `/about`，
    显示版本信息；
  - 320×640 窄屏 + 2.0x 字号下，关于页检查更新并展示新版本、滚动到开源授权入口
    全程无布局异常。
- `test/core/i18n_test.dart`：关于页与更新相关文案三语键集合一致且非空。
- `flutter analyze`：无问题；完整 `flutter test`：216 项全部通过。

### 本轮实现要点

- 新增 `UpdateCheckResult` / `UpdateChecker` / `GitHubUpdateChecker`（Dio 请求
  GitHub Releases `/releases/latest`，注入 `updateCheckerProvider`），仅做版本判断与
  展示；版本比较实现 `normalizeVersion` / `compareVersions`。
- 新增 `/about` 关于页：顶部返回（无栈时回 `/profile`）、应用身份卡（图标、名称、
  标语、版本 / 性质 / 内容 / 源码仓库）、更新卡（检查按钮、检查中 / 失败 / 已是最新 /
  可更新四种状态与复制链接）、开源授权入口（`showLicensePage`）与页脚。
- 「我的 → 關於」信息卡下新增「關於 chisa」入口卡片，`context.push('/about')`；
  i18n 三语新增关于 / 更新 / 授权文案与 `updateUpToDate` / `updateAvailable` 方法。

### 未验证项

- 未在真机 / 模拟器或真实网络下调用 GitHub Releases API：测试只使用假
  `HttpClientAdapter` 与假 `UpdateChecker`，未验证真实 API 的限流（60 次/小时）、
  无 Release / 预发布 tag / 空 `body` 等线上数据形态，也未验证真实证书 / 代理 /
  离线错误文案是否与预想一致。
- 未在设备上目视验证关于页在深浅主题、横竖屏与系统字体缩放下的观感，剪贴板复制
  只验证了测试平台通道参数，未验证真实系统剪贴板与粘贴结果；`LicensePage` 仅验证
  路由打开，未逐页检查许可证内容。
- 未实现也不验证 APK 下载、自动安装或应用内跳转浏览器；更新检查只提示版本并提供
  发布链接复制。版本比较为简化的三段数字 + 预发布后缀规则，不支持任意非 SemVer
  标签；当前版本依赖 `package_info_plus`，真实打包后的版本号读取沿用既有实现，未在
  本轮 APK 中重新验证。
