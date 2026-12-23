# Changelog

所有值得注意的变更记录在这里。版本号遵循 [SemVer](https://semver.org/lang/zh-CN/)。

## [Unreleased]

### 新增

- 关于页与检查更新：新增 `/about`（「我的 → 關於」卡片入口）展示运行时版本（`package_info_plus`）、
  性质 / 内容声明与源码仓库，并可打开开源授权页；新增 `GitHubUpdateChecker` /
  `updateCheckerProvider` 请求 `chitsanfei/chisa` 最新 Release，规范化版本号（忽略 `v` 前缀与
  `+build` 元数据）后按语义化版本比较；检查更新展示「已是最新」或新版本 / 当前版本 / 最新版本 /
  更新说明 / 发布链接，支持复制发布链接与失败后重试，仅提示更新，不下载或安装安装包。
- 搜索历史管理与热门排行：发现页空关键词时常驻显示「最近搜尋」区域，支持点击搜索、
  单条移除（忽略大小写）与一键清空；新增 `hotRankingProvider` 按观看次数取前 5 部，
  横向展示带排名角标的热门排行卡片，与当前结果重复的影片自动隐藏，下拉 / 按钮刷新
  一并刷新排行，请求失败静默隐藏不阻塞页面。
- 播放器手势与跳过片头片尾：播放器新增横向拖动快进 / 快退（全屏宽度对应约 90 秒，
  拖动时预览目标时间，松手跳转）；`PlaybackSettings` 增加 `introSkipSeconds` /
  `outroSkipSeconds`（0–120，持久化到 `chisa.playbackSettings.v1`），「我的 → 播放」
  新增片头 / 片尾跳过选项；播放器在片头窗口内显示「跳過片頭」、接近结尾的片尾窗口内
  显示「跳過片尾」，分别跳到设定秒数或结尾并暂停。
- 下载与离线缓存管理页：新增 `/downloads` 下载管理页（收藏页下载标签「管理」与「我的 → 存储」入口），
  汇总展示图片快取 / 响应快取 / 离线下载占用；支持确认后一键清理缓存（不清除收藏、历史与下载）、
  一键清除全部已完成下载（保留未完成任务），以及下载条目单项播放 / 暂停 / 继续 / 重试 / 删除；
  下载完成或删除后自动刷新存储占用。
- 观看统计与观影卡片：新增 `WatchStatsData` / `LocalWatchStatsRepository`（`chisa.watchStats.v1`，
  保留最近 35 天）与 `/stats` 统计页（「我的」新增入口），展示自然周（周一至周日）观看时长与
  类型分布；播放器通过 `WatchTimeTracker` 按播放位置增量累计观看秒数（忽略拖动 / 跳转），
  暂停、切后台、切换视频与退出时落盘；统计页提供 `WatchCard` 观影卡片预览，分享时通过
  `RepaintBoundary` 导出 PNG 并调起系统分享面板。
- AMOLED 纯黑主题与 Material You 动态取色：「我的 → 外观」新增两个开关
  （`chisa.themeAppearance.v1` 持久化）。AMOLED 使用纯黑背景 / 基础表面与暗色氛围 token；
  动态取色在 Android 12+ 通过 `me.chitsanfei.chisa/dynamic_colors` MethodChannel 读取
  `system_accent1/2/3` 色板覆盖 accent / accentSoft / warm / cool（浅色下自动压暗），
  两者可同时开启，系统不支持或读取失败时回退默认玫瑰配色。
- Android 桌面小组件：新增 `ChisaWidgetProvider`、`RemoteViews` 布局（4×2，支持调整大小）
  与三语资源，展示「继续观看」最近 2 条与「最近更新」3 条；Flutter 侧通过
  `HomeWidgetService` 持久化并合并历史 / 首页快照（内容不变不重复推送），通过
  MethodChannel 写入原生 SharedPreferences 并刷新所有实例；点击继续观看通过
  `chisa://watch/<id>/play?t=<秒>` 直达续播，其余条目打开详情。
- 下载队列增强：瞬时网络 / 5xx 失败自动重试最多 2 次，手动「重试」会重新解析最新直链并保留
  `.part` 字节进度；前台底部显示当前下载进度条，Android 同步更新常驻进度通知（仅前台下载，
  不声明后台服务）；仅 Wi-Fi 开关继续生效并支持持久化 / 关闭后恢复移动网络下载。
- 图片宽度桶与预加载：封面解码宽度量化到 160–1920px 固定桶，缓存 key 去掉末尾
  空查询串；首页头图 / 泳道与发现页新一页按同一宽度桶预热限量封面并去重，后续卡片
  直接命中内存 / 磁盘缓存。
- 画中画 / 后台音频评估：新增 `docs/pip-background-audio-evaluation.md`，对比 iOS /
  Android 后台音频与 PiP 的现有阻碍、方案、工作量与验收标准；结论为本轮维持
  「切后台暂停并存进度」，若排期优先 Android PiP，iOS PiP 需 macOS 真机单独立项。
- iOS 适配清单：`Info.plist` 补充 `CFBundleLocalizations`（`zh-Hant` / `en` / `ja`）
  与 `ITSAppUsesNonExemptEncryption=false`；新增 `docs/ios-adaptation-checklist.md`
  逐项记录 Info.plist、后台模式与画中画（PiP）检查表。未声明未使用的后台模式，
  iOS 构建与运行时行为仍未在 macOS 上验证。
- 玻璃参数实验室：在「我的 → 外观」新增 blur（0–48）与 refraction（0–6）滑杆和实时预览，
  调整会立即套用到全站玻璃并持久化到 `chisa.glassSettings.v1`；切换预设或「重设」会清空微调。
- 首次启动 18+ 确认门槛，确认状态保存在本机（`chisa.ageConfirmed.v1`）。
- Sentry 崩溃上报接入点：网络 / 解析 / 播放失败按 `chisa.category` 分类，
  DSN 只通过 `--dart-define=SENTRY_DSN=...` 注入。
- 「我的」页版本号改为读取运行时包信息（`package_info_plus`）。
- 玻璃厚度预设与「降低透明度」持久化，重启后恢复。
- 首页标签漫游改由 `assets/config/hanime_selectors.json` 的 `home.tagRoaming` 驱动，
  配置缺失时回退内置列表。
- 搜索 `hasMore` 支持真实分页信号（下一页链接 / 分页容器 / 不足一页）。
- 观看历史 schema v2：时间戳改存毫秒，首次读取 v1 自动迁移。
- 响应缓存增加 200 条 / 20MB 上限与启动清理。
- 播放器：缓冲指示、播完重播、拖动时时间预览；暂停立即落盘观看进度。
- iOS `Podfile`（最低 iOS 15），接入全部原生插件（未在 macOS 上验证）。
- Cloudflare 会话：首次启动用应用内 WebView 完成验证，Cookie + UA 写入安全存储
  并复用；HTTP 403 / 挑战页时回落到隐藏 WebView 取页，仍失败才提示再次验证。
- 分类浏览网格卡片（`search.gridCards`）解析。
- 断点续播：详情页 / 首页跳转带上 `t`，播放页在缺少参数时回退读取本地历史；
  剩 2 秒内不续播。
- 屏幕常亮：播放时启用 `wakelock_plus`，暂停 / 错误 / 退出 / 切后台释放；
  平台调用包在可注入的 `KeepAwake` 接口后，测试不触碰平台通道。
- 播放偏好：默认画质与默认倍速持久化到 `chisa.playbackSettings.v1`，
  「我的」页新增「播放」设置；播放器按偏好选源与设速，手动切画质会更新偏好。
- 冷启动：`main` 先 `runApp`，玻璃 shader / 选择器 / 缓存清理 / 会话恢复移入
  `AppBootstrap` AsyncNotifier；数据 provider 等待 bootstrap，首页显示骨架。
- 离线下载（MVP）：详情页按画质下载 MP4 到应用文档目录，队列支持暂停 / 续传 /
  仅 Wi-Fi / 剩余空间预检，并发 1；`StreamSource.localPath` 让播放页优先用
  `VideoPlayerController.file`，收藏页新增「下载」列表。
- 搜索历史：最近 10 条关键词按 MRU 去重保存到 `chisa.searchHistory.v1`，
  搜索空态显示 chip 并可清空。
- 存储管理：「我的 → 存储」显示图片缓存 / 响应缓存 / 下载占用与仅 Wi-Fi 开关，
  一键清理缓存不触碰收藏、历史与已下载文件。
- 播放器手势：左半屏竖直调亮度、右半屏调音量，带百分比提示；全屏新增锁定按钮，
  锁定后单击不再弹出控件，退出全屏自动解锁。
- 无障碍：Pressable / PosterCard / GlassPill / ContinueCard 暴露按钮语义与动作提示；
  固定高度改为最小高度，1.3x / 2.0x 字号下主要页面不溢出。
- 异常恢复：启动写入会话标记并记录最后页面，正常退到后台时清除；残留标记时提示
  「上次异常退出」，可继续上次页面或重新开始。`ErrorWidget` 换成可返回 / 回首页的
  本地错误页。
- 首页「继续观看」改为读取真实未看完历史（最多 6 条，进度取当前播放位置），
  点击直接带 `?t=` 续播；站点或 mock 自带的继续观看泳道不再直接展示。
- Android release APK 改为 `--split-per-abi --obfuscate`，CI 单独上传 symbols；
  README 记录三个 ABI 的包体积。
- 错误分类：`HanimeException` 改为 `code + params`（`blocked / timeout / offline /
  parse / notFound / sourceExpired`），展示层用 `hanimeErrorCopy` 映射文案，
  blocked / offline / parse 分别提供「去验证 / 先看缓存 / 上报问题」。
- `docs/ARCHITECTURE.md`、本 CHANGELOG 与界面截图。

### 变更

- 网络层只使用 WebView 的真实 UA 与 Cookie，不再伪造 `sec-ch-ua`；请求保持节流。
- Android release 构建必须提供 `android/key.properties`，缺失时在构建前报错；
  `key.properties`、`*.jks`、`*.keystore` 已加入 `.gitignore`。
- 拆分为详情、收藏、播放页的子 widget 文件；`IconPlate` / `CircleIconButton` 复用。
- 次要文字对比度提高，深浅主题的小字号说明更易读。

### 修复

- 播放器暂停时不再最多丢失 8 秒进度。
- 搜索恰好整页时不会提前停止分页。
- 播放页首帧前提供可见返回按钮，网络慢时不再只能等待。
- 请求增加总时长上限（默认 20s），TLS / 代理卡住时不再无限转圈。
- 关闭数据类 provider 的 Riverpod 自动重试（10 次），改由 HTTP 层重试 +
  界面手动重试，失败能及时进入错误态。
- 修复 WebView 脚本结果被当作 JSON 文本解析导致首页为 0 部的问题。
- 修复分类浏览页（网格卡片）解析为空、以及未知时长显示「0m」的问题。
- 修复剩余空间预检把 `disk_space_plus` 返回的 MB 当成字节，导致可用空间充足时
  仍提示「存储空间不足」。
- 修复播放器全屏渐变 `DecoratedBox` 吃掉点击与竖直手势，控件可见时单击 /
  拖动无响应的问题；渐变改为 `IgnorePointer`，并补回归测试。
- 真机验证记录见 `docs/verification-2026-12-11.md`、
  `docs/verification-2026-12-12.md`、`docs/verification-2026-12-14.md` 与
  `docs/verification-2026-12-15.md`。

## [0.1.0] - 2026-12-06

### 新增

- 首页泳道、发现搜索、详情、播放、收藏、历史、个人页。
- 液态玻璃 shader、三档厚度、两套预设、深浅主题与跟随系统。
- 选择器驱动的 HTML 解析、内存 + 磁盘响应缓存、旧缓存降级。
