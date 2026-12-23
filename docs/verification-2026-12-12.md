# 真机验证记录 · 2026-12-12（Cloudflare 会话 + 补测）

## 环境

| 项 | 值 |
| --- | --- |
| 设备 | MuMu 模拟器，`127.0.0.1:16384` |
| 系统 | Android 15（API 35），型号 `ABR-AL80` |
| 分辨率 | 1080×1920（竖屏） |
| Flutter | 3.50.2 stable，Dart 3.14.2 |
| 构建 | `flutter build apk --debug`（Impeller / Vulkan） |
| 应用 | `me.chitsanfei.chisa`（debug，0.1.0 build 1） |

本轮目标是补上 2026-12-11 因 Cloudflare 403 未验的首页 / 搜索 / 详情 / 播放流程，
并按需求实现「真实浏览器会话」方案，而不是尝试绕过挑战。

## 实现链路

1. **首次启动**：`CloudflareGate` 在应用导航器之上打开
   `CloudflareVerificationPage`，用真实 WebView 加载站点首页；人机验证与 JS 挑战
   在这个浏览器内核里自然完成。
2. **会话复用**：验证页读取 `WebViewCookieManager` 的 Cookie 与
   `getUserAgent()` 的 UA，写入 `flutter_secure_storage`（Keystore / Keychain），
   带 3 小时 TTL 与 `cf_clearance` 识别；HTTP 客户端只发送这份真实 UA + 全部
   Cookie，不再伪造 `sec-ch-ua`。
3. **失效回落**：HTTP 收到 403 / 挑战页时，`HanimeClient` 先尝试用隐藏的
   2×2 WebView 重新取同一页面（仍在真实浏览器网络栈里）；仍失败才通过
   `CloudflareVerifier` 弹出验证页，用户完成后重试原请求。
4. **节流与缓存**：GET 之间保持 350ms 最小间隔、每次尝试 20s 上限、最多 3 次；
   页面响应继续走内存 + 磁盘缓存与旧缓存降级。
5. **不绕过 CF**：没有注入绕过脚本、没有伪造指纹；只是把站点放进真实 WebView
   让验证自然发生，并复用它的会话。

## 关键发现（如实记录）

- 只注入 WebView 的 Cookie + UA 时，Dart `HttpClient` 仍被 Cloudflare 返回 403
  （设备日志：`status=403`，UA 与 WebView 完全一致，Cookie 为 WebView 实际值）。
  判断为 TLS / HTTP 客户端指纹层面的拦截，而不是 Cookie 缺失。
- 因此最终的数据路径是：**HTTP 优先；被拦时由隐藏 WebView 取回页面 HTML / JSON**。
  这不是「破解」，仍然是真实浏览器会话在访问站点，只是绕开了 Dart 的客户端指纹。
- 代价：所有被拦页面的首次加载都要经过 WebView，速度比纯 HTTP 慢；有缓存后
  重新进入会快很多。该行为已在 README / ARCHITECTURE 中写明。

## 本轮发现并修复

### 1. WebView 脚本返回值是 JSON 文本，首页解析为 0 部

Android 的 `runJavaScriptReturningResult` 返回的是 JSON 字符串：带引号，且
`<` 被转义成 `<`。直接把结果交给 HTML 解析器时一个选择器都匹配不到，
首页显示「没有解析到影片」。

修复：`decodeJavaScriptResult` 优先 `jsonDecode`，失败（iOS 直接返回原始字符串）
时原样使用。补 `test/data/webview_fetcher_test.dart`；用设备上抓到的真实首页
缓存回归验证，修复后解析出 12 个泳道 / 每行 12 部。

### 2. 分类浏览使用另一套网格卡片

「裏番」「3DCG」等纯分类页不再使用 `.video-item-container`，而是
`a[href=/watch?v=] > .home-rows-videos-div.search-videos`（只有封面与标题，
没有时长 / 统计）。原解析器返回空结果。

修复：选择器 JSON 增加 `search.gridCards / gridTitle / gridCover`，解析器在标准
卡片为空时回退到网格布局，并补解析测试。真机修复后「裏番」显示 41 部，
滚动加载第 2 页正常。

### 3. 网格卡片显示「0m」

网格卡片没有时长字段，`displayDuration` 回退成 `0m`。

修复：时长未知时返回空串，海报角标不渲染；收藏 / 历史行也过滤空片段。

## 逐页结果（补测 2026-12-11 未验项）

| 流程 | 结果 | 说明 |
| --- | --- | --- |
| 首次启动验证页 | 通过 | WebView 加载真实首页；无 `cf_clearance` 时页面加载完成即自动继续，不强迫点击 |
| 会话持久化 | 通过 | 强杀重启后不再出现验证页，直接进首页（secure storage 读取成功） |
| 首页泳道 | 通过 | Hero、最新上市、最新上传等 12 个泳道，封面 / 标题 / 时长正常 |
| 关键词搜索 | 通过 | 输入 `A80` → 1 条结果，卡片与详情入口正常 |
| 搜索分页 | 通过 | 「裏番」分类 41 部；滚到底自动加载第 2 页并追加 |
| 详情页 | 通过 | 标题、好评 / 观看数、上传者、标签、简介、评论、相关影片均渲染 |
| 播放页 | 通过 | 720p 直链实际出画面；倍速 / 画质 / 全屏按钮可见；进度 00:26 / 07:29 正常推进 |
| 播放器控制层 | 通过 | 点击显示标题、返回、倍速、画质、全屏、进度与弹幕层 |
| 收藏 / 历史 / 主题 / 玻璃 | 未重复测 | 2026-12-11 已通过，本轮代码未改动这些路径 |

## 日志

`adb logcat -d -s flutter`：只有 `Dart VM service` 与 Impeller 启动日志，
无未捕获异常、无解析失败栈、无网络错误栈。Chromium 侧仅有 MuMu 的
`SharedImageLifetimeDebug` 等系统噪声，与应用逻辑无关。

## 截图

本轮历史设备截图（16 张，540×960）已从公开仓库移除，仅保留于私有归档，不随仓库分发。

## 结论

- 2026-12-11 因 403 未验的首页 / 搜索 / 详情 / 播放**真实数据流程本轮全部通过**。
- Dart HTTP 客户端单独访问仍会被 Cloudflare 按客户端指纹拦截；应用通过
  「HTTP 优先 + WebView 取页」保证可用，并在文档中明确这不是绕过挑战。
- 仍待补验：多页评论的 AJAX 加载、画质切换 / 拖动 / 全屏的长时间播放、
  release 签名包、iOS（需 macOS）。
