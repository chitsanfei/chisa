# 架构

chisa 是一个 Flutter（Android / iOS）只读客户端：UI 只依赖 domain 层接口，数据层负责
抓取、解析、缓存与降级。本文记录分层、数据流和两个关键决策。

## 分层

```
lib/
  app/        应用壳、路由、底部导航、18+ 门槛挂载
  core/       主题（AppColors / AppTheme）、液态玻璃、动效、错误上报、版本信息
  data/       HTTP 客户端、选择器、HTML 解析、缓存、仓库实现、本地存储
  domain/     实体与仓库接口（UI 只依赖这一层）
  features/   页面与页面级 widget
  shared/     跨页面复用的视觉组件
assets/config/hanime_selectors.json  站点选择器与端点
shaders/glass.frag                   液态玻璃折射 shader
```

数据流：

```
Page → Riverpod Provider → Repository → Transport / Cache
                                   └→ HanimeParser（选择器 JSON）

Transport（HanimeClient）
  ├→ dio HTTP GET（WebView 的 UA + Cookie）
  └→ 403 / 挑战页：隐藏 WebView 取页 → 仍失败：CloudflareVerifier 弹验证
```

- 页面不直接发请求；`HanimeClient` 只做只读 GET，低频、有限重试。
- `HanimeParser` 把 HTML / JSON 片段转成 `Film`、`FilmDetail`、`SearchResult` 等实体。
- `ResponseCache` 缓存原始响应字符串；解析结果留在仓库层，避免把站点结构写进缓存。

## 关键决策 0：不绕过 Cloudflare，复用真实浏览器会话

站点由 Cloudflare 保护。应用不注入绕过脚本、不伪造指纹，而是：

1. **建立会话**：首次启动时 `CloudflareGate` 在应用内 WebView 打开站点首页，
   让 JS 挑战 / 人机验证在真实浏览器内核里完成。验证页轮询
   `WebViewCookieManager`，拿到 Cookie（含 `cf_clearance`）与 WebView 的 UA。
2. **持久化**：`CloudflareSessionNotifier` 把 Cookie + UA + 获取时间写入
   `flutter_secure_storage`（Keystore / Keychain），TTL 3 小时；`cf_clearance`
   只作为「已通过挑战」的信号，站点不下发时页面加载完成也可继续。
3. **统一指纹**：`HanimeClient` 只发送这份 UA 与全部 Cookie，不伪造
   `sec-ch-ua`；请求之间保持 350ms 节流。
4. **失效回落**：HTTP 403 / 挑战页 → 先用隐藏 WebView 取同一页面 →
   仍失败才 `CloudflareVerifier` 以路由方式弹出验证页，完成后重试原请求。

为什么还需要隐藏 WebView：实测即使 UA / Cookie 与 WebView 完全一致，Dart
HTTP 客户端仍会被按 TLS / 客户端指纹返回 403。`WebViewFetchBridge` 挂在应用
根部的 2×2 WebView 上，串行取回 `document.documentElement.outerHTML`
（普通页面）或 `document.body.innerText`（AJAX），仍是真实浏览器会话，只是
绕开 Dart 的客户端指纹。Android 返回的脚本结果是 JSON 文本，需要
`decodeJavaScriptResult` 先解码，否则 HTML 选择器一个都匹配不到。

## 关键决策 1：选择器驱动的解析

站点选择器集中在 `assets/config/hanime_selectors.json`，解析器不写死 CSS：

- 改版时只改 JSON（`home` / `search` / `watch` / `comments` / `endpoints`）。
- 启动时 `HanimeSelectors.preload()` 一次，解析器通过不可变的 `HanimeSelectors` 读取。
- 选择器带 `version`，缓存 key 包含版本号，改版后旧缓存自然失效。
- 分页使用真实信号：可点击的「下一页」链接 > 分页容器存在但无下一页 > 返回条数不足
  一页；整页且没有任何分页标记时保留一次探测请求，避免漏页。
- 首页标签漫游同样来自配置（`home.tagRoaming`）；配置缺失时回退到内置列表，
  保证离线或选择器未更新时页面仍可用。

## 关键决策 2：缓存与降级

读写路径：

1. 内存缓存命中且未过期 → 直接返回。
2. 磁盘缓存未过期 → 回填内存后返回。
3. 未命中 → 合并并发请求，抓取后同时写内存与磁盘。
4. 抓取或解析失败 → `readStale()` 忽略 TTL，用旧页面再解析一次；仍失败才抛错。

这样做的取舍：

- 站点短暂不可用（包括 Cloudflare 403）时，用户仍能看到上次成功的内容；
  界面会通过错误态 / 重试入口说明当前不是最新数据。
- 原始响应缓存而不是解析结果，选择器升级后无需迁移缓存格式。
- 磁盘缓存有上限（默认 200 条 / 20MB，按写入时间淘汰）并在启动时清理，
  避免长期使用后无限增长。
- 本地收藏、历史、外观与玻璃设置只写本机，不跨设备同步。

## 启动与冷启动

`main()` 只做 `WidgetsFlutterBinding.ensureInitialized()` 与错误上报初始化；首帧前
安装 `FlutterError.onError` / `ErrorWidget.builder`，随后立即 `runApp`。玻璃 shader、
站点选择器、缓存清理与安全存储里的 Cloudflare 会话恢复都由
`appBootstrapProvider`（`AsyncNotifier`）在首帧后并行执行：

- 每个步骤都有超时并吞掉自身异常，单个预加载失败不会挡住应用；
- 数据 provider（首页 / 详情 / 评论 / 搜索）先 `await appBootstrapProvider.future`；
  未就绪时页面显示骨架，不把「还没准备好」误报成网络错误；
- `CloudflareGate` 在 bootstrap 期间直接放行子树，避免会话尚未恢复就弹出验证页。

## 异常与会话恢复

- 页面构建 / 布局 / 绘制异常由 `ErrorWidget.builder` 换成 `LocalErrorView`：
  不展示堆栈，提供「返回上一页 / 回到首页」，且不依赖 Provider 或路由初始化。
- `FlutterError.onError` 先调用 `presentError`，再把错误交给启动前已安装的 handler
  （例如 Sentry），避免重复打印或吞掉上报。
- `SessionRecoveryNotifier` 启动时写入 `chisa.session.v1`，路由变化时记录最后页面；
  `paused` / `detached` 视为正常离开并删除标记，`resumed` 重新写入。
- 下次启动读到残留标记时，`SessionRecoveryOverlay` 在界面上覆盖一张恢复卡片；
  「继续上次」优先回到记录的本地路由，否则回退到最近一条未看完的历史并带 `t`。
- 进程被系统直接杀死时清理无法执行，这正是残留标记能生效的场景；存储读写失败
  按「没有标记」处理，不阻塞启动。

## 播放与观看历史

- 播放器只依赖 `VideoPlayerController`；控制层 `PlayerChrome` 只接收
  `ValueListenable<VideoPlayerValue>`，因此缓冲、重播、拖动预览可以脱离平台插件测试。
- 历史记录每 8 秒节流落盘；`isPlaying` 由 true 变 false（暂停）时立即 force 落盘，
  退出 / 切后台也会强制保存。
- 历史 schema v1 → v2：`updatedAt` 从 ISO 字符串改为毫秒时间戳；读取侧兼容 v1，
  首次读到旧 key 时自动迁移到 `chisa.history.v2`。
- 断点续播：路由 `t` 参数优先；没有 `t` 时播放页读取 `resumePositionProvider`
  （详情页 / 首页在跳转时也会带上已保存的进度）。仅当进度大于 0 且距结尾超过 2 秒
  时才 seek，避免片尾反复续播。
- 屏幕常亮：`KeepAwakeController` 串行化 enable / disable，播放、切回前台且仍在
  播放时启用；暂停、错误、切后台、`dispose` 时释放。平台实现是
  `wakelock_plus`，测试注入内存实现。
- 放映厅首页由 `homeFeedWithHistoryProvider` 组装：站点泳道保持原样，本地未看完
  历史（最多 6 条）以当前进度插到最前，并替换服务端自带的「继续观看」泳道；
  点击宽卡时由 `resumePositionProvider` 取精确秒数拼成 `?t=`。
- 播放偏好：`PlaybackSettingsNotifier` 持久化默认画质（空 = 自动）与倍速；
  选源按「偏好精确匹配 → 不高于偏好的最高档 → 最低档」回退，自动模式保持
  最高不超过 720p。播放器手动切画质 / 倍速会回写偏好。

## 离线下载

直链带签名且会过期，所以下载在详情页选择画质后立即开始，而不是等播放时再取：

- 文件写入 `getApplicationDocumentsDirectory()/downloads`，命名为
  `<filmId>_<quality>.mp4`；未完成的内容保存在同名 `.part`。
- `DownloadRepository` 用 Dio 流式下载，续传时发送 `Range: bytes=<part 长度>-`；
  只有服务端返回 206 且 `Content-Range` 起点匹配才追加，否则从头开始。每写满
  1MB flush 一次，最后 rename `.part` → `.mp4`。
- `.part` 是恢复的唯一依据。启动时 `load()` 读取完成文件或 `.part` 长度；
  上次处于 `queued` / `downloading` 的任务统一恢复为 `paused`，不会在后台
  自动消耗流量。
- `DownloadsNotifier` 并发固定为 1，入队前检查仅 Wi-Fi 与剩余空间
  （48MB 缓冲；大小未知时预留 64MB），暂停通过 `CancelToken` 取消当前流。
- 任务元信息持久化在 `chisa.downloads.v1`，**不保存签名 URL**；恢复时重新抓取
  详情页换取新直链。仅 Wi-Fi 开关在 `chisa.downloads.wifiOnly.v1`。
- 播放：`StreamSource.localPath` 指向最终文件，播放页优先构造
  `VideoPlayerController.file`，不请求详情；观看历史仍按原路径写入。

已知取舍：进程被杀后需手动继续；完全断网时无法续传未完成文件；已完成文件
不参与缓存清理，只能在下载列表手动删除。

## 搜索历史与存储清理

- `SearchHistoryNotifier` 维护最近 10 条关键词，MRU 去重后以 JSON 写入
  `chisa.searchHistory.v1`；坏数据按空历史处理，不影响启动。
- 存储占用分三块：图片缓存（`temp/libCachedImageData`）、响应缓存
  （`ResponseCache.diskSize()`）与下载目录（遍历完成的 `.mp4` 求和）。
- 一键清理只清 `DefaultCacheManager`、`PaintingBinding.imageCache` 与响应缓存，
  并刷新占用数字；收藏、历史、搜索历史与下载文件不在清理集合内。

## 手势与点击层级

- `PlayerGestureOverlay` 的手势层只处理单击、双击与竖直拖动；控件层在隐藏或
  锁定时包 `IgnorePointer`，保证点击落到手势层。
- 左半屏（`dx < width / 2`）竖直拖动调亮度，右半屏调音量；亮度 / 音量走
  `PlaybackControls` 接口，便于测试与捕获插件异常；退出播放页重置亮度。
- `PlayerChrome` 里铺满屏幕的渐变 `DecoratedBox` 必须放进 `IgnorePointer`：
  `RenderDecoratedBox.hitTestSelf` 会让不透明装饰命中整个区域，否则控件可见时
  单击与竖直手势都会被它吃掉。回归测试固定了这一点。
- 锁定后手势回调与单击切换控件都置空，只保留右上角解锁按钮；退出全屏自动解锁。

## 错误分类

- 数据层只抛 `HanimeException(HanimeErrorCode, params)`：
  `blocked`、`timeout`、`offline`、`parse`、`notFound`、`sourceExpired`。
- 展示层通过 `hanimeErrorCopy(error, fallback:)` 映射标题 / 提示 / 可选动作；
  页面不知道具体错误类型，也不再拼字符串判断文案。
- `blocked` 提供「去验证」（触发 Cloudflare 验证后重试）、`offline` 提供
  「先看缓存」、`parse` 提供「上报问题」；其余错误只保留重试。

## 主题与玻璃

- `AppColors extends ThemeExtension` 提供深/浅两套 token；`AppTheme.dark/light()` 挂到
  `MaterialApp`，`themeMode` 由 `appThemeModeProvider` 持久化。
- 玻璃组件读取 `GlassTokens`（材质 × 预设）与主题 token（tint、描边、阴影、亮度），
  浅色模式使用更大的 tint scale，避免压不住深色海报。
- 同屏最多两个 backdrop 层；低端机可开「降低透明度」走实色路径。

## 可观测性

- `AppErrorReporter` 是统一入口：生产环境有 `SENTRY_DSN` 时走 Sentry，否则空实现。
- 仓库层把网络失败与解析失败分别标记为 `network` / `parse`，播放页标记 `playback`。
- DSN 不写入仓库，构建时通过 `--dart-define` 注入；不采集默认 PII。

## 测试

- 解析器与仓库使用真实页面快照做契约测试，不依赖网络。
- 选择器 JSON、缓存 TTL/上限、历史迁移、主题与玻璃持久化、18+ 门槛均有单元测试。
- 播放闭环有独立测试：注入 5:00 历史验证续播落点、偏好画质 / 倍速的选源与设速、
  `KeepAwakeController` 的去重与释放、六种错误码到文案 / 动作的映射。
- Cloudflare 会话的 TTL / 序列化 / 持久化、HTTP 403 回落、WebView 取页与脚本
  结果解码均有测试；WebView 相关能力在测试环境里通过接口注入，不启动平台视图。
- 下载：仓库测试覆盖 `.part` 恢复、206 追加与完成 rename；notifier 测试覆盖
  入队完成、仅 Wi-Fi 拒绝与暂停 / 继续；存储占用与清理边界、搜索历史 MRU /
  上限 / 坏数据回退各有单元测试。
- 手势：除亮度 / 音量回调外，Widget 测试固定「控件可见时空白区域仍能单击与
  竖直拖动」，防止全屏装饰层再次吞掉命中测试。
- 页面使用 Riverpod override + 内存 KeyValueStore 做 Widget 测试。
- Android 已在 MuMu（API 35）上完成真机冒烟；P0 的续播 / 10 分钟常亮 /
  设置持久化结果见 `docs/verification-2026-12-14.md`，P1 下载 / 续传 / 清理 /
  锁定的结果见 `docs/verification-2026-12-15.md`。iOS 需要 macOS + Xcode，
  仍未验证。
