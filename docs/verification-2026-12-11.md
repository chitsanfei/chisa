# 真机验证记录 · 2026-12-11

> 后续进展：2026-12-12 已通过应用内 WebView 会话补验首页 / 搜索 / 详情 / 播放，
> 见 [`verification-2026-12-12.md`](verification-2026-12-12.md)。本文保留当天
> 在 403 阻塞下的原始结果与修复记录。

## 环境

| 项 | 值 |
| --- | --- |
| 设备 | MuMu 模拟器，`127.0.0.1:16384` |
| 系统 | Android 15（API 35），型号 `ABR-AL80` |
| 分辨率 | 1080×1920（竖屏，`user_rotation=0`） |
| Flutter | 3.50.2 stable，Dart 3.14.2 |
| 构建 | `flutter build apk --debug`，Impeller / Vulkan |
| 应用 | `me.chitsanfei.chisa`（debug，0.1.0 build 1） |

安装 / 启动命令：

```powershell
flutter build apk --debug
C:\Android\platform-tools\adb.exe -s 127.0.0.1:16384 install -r build\app\outputs\flutter-apk\app-debug.apk
C:\Android\platform-tools\adb.exe -s 127.0.0.1:16384 shell am start -n me.chitsanfei.chisa/.MainActivity
```

## 网络前提（重要）

本机与模拟器访问 `hanime1.me` 均被 Cloudflare 拦截：

```text
HTTP/1.1 403 Forbidden
Server: cloudflare
```

`curl -v https://hanime1.me/` 在宿主机上直接返回 403；模拟器 DNS 解析到
`198.18.x.x`（本机代理的 fake-IP）后同样拿不到内容。因此：

- 首页、发现、详情、播放的**真实数据**本轮无法验证；
- 应用在超时/403 后的**错误态、重试、返回**可以完整验证；
- 这不是代码错误，换成能正常访问站点的网络即可复验。

## 逐页结果

| 页面 / 功能 | 结果 | 说明 |
| --- | --- | --- |
| 冷启动 | 通过 | 正常进入首页骨架屏，无崩溃 |
| 18+ 确认 | 通过 | 首次启动拦截；确认后强杀重启不再出现（`chisa.ageConfirmed.v1` 持久化） |
| 首页泳道 | 阻塞（网络） | 骨架屏 → Cloudflare 错误卡片 + 重试；重试可再次发起请求 |
| 底部导航 | 通过 | 首页 / 发现 / 收藏 / 我的四页切换，状态保留 |
| 发现页空态 | 通过 | 搜索框、题材/排序筛选、空态引导按钮均正常 |
| 发现页搜索 | 阻塞（网络），错误态通过 | 输入关键词提交后进入错误卡片，文案准确为「站点拒绝了本次访问（Cloudflare）」 |
| 发现页筛选 | 通过 | 选中「裏番」后 chip 状态与请求参数联动 |
| 发现页分页 | 未验证 | 依赖真实列表数据，本轮无法触发 |
| 详情页 | 阻塞（网络） | 骨架屏与返回按钮正常，数据加载被 403 阻塞 |
| 播放页（历史续播） | 通过（路由/控件） | `/watch/:id/play?t=` 路由、加载指示、返回均正常 |
| 播放页首帧前返回 | 修复后通过 | 原实现首帧前没有可见返回入口，已补按钮，见下文 |
| 播放页错误态 | 修复后通过 | 请求超时/失败后显示错误文案与「重试」，返回按钮保留 |
| 播放页倍速 / 拖动 / 全屏 | 未验证 | 需要可播放直链；控件层由 `player_chrome_test.dart` 覆盖 |
| 收藏空态 | 通过 | 空态卡片与「去首页逛逛」跳转正常 |
| 收藏列表 | 通过（本地数据） | 用本地种子数据验证海报、标题、标签、时长、收藏日期渲染 |
| 历史空态 | 通过 | 空态文案与引导正常 |
| 历史列表 / 续播 | 通过（本地数据） | 进度条、「继续观看 · 剩 18:00」、清空入口正常；点击进入播放页 |
| 主题切换 | 通过 | 跟随系统 / 浅色 / 深色即时切换 |
| 主题持久化 | 通过 | 强杀进程重启后仍为深色 |
| 玻璃质感 | 通过 | 克制 / 果冻切换即时生效 |
| 降低透明度 | 通过 | 开关生效，卡片变为更实的底色 |
| 玻璃设置持久化 | 通过 | 重启后保持果冻 + 降低透明度 |
| 版本号 | 通过 | 「我的」显示 `0.1.0 (build 1)`，来自 `package_info_plus` |

> 收藏 / 历史的“本地数据”验证：为绕开网络阻塞，通过应用私有 DataStore
> 写入了 1 条测试收藏与 1 条测试历史（仅用于验证渲染与路由）。这不是产品
> 功能，也没有提交到仓库。

## 日志分类

`adb logcat -d --pid=$(adb shell pidof me.chitsanfei.chisa)` 结果：

| 分类 | 内容 | 结论 |
| --- | --- | --- |
| Flutter | `Dart VM service listening`、`Using the Impeller rendering backend (Vulkan)` | 正常启动日志 |
| Dart 异常 | 无 | 无未捕获异常、无崩溃 |
| 解析失败 | 无 | 本轮没有拿到页面，解析器未运行 |
| 网络失败 | 由 UI 错误卡片呈现，无 Dart 栈 | 403 / 超时按设计转成用户文案 |
| 系统噪声 | `GraphicBufferAllocator ... (4 x 4) failed` | MuMu 模拟器 GPU 分配 4×4 缓冲失败，与应用逻辑无关 |

## 本轮发现并修复

### 1. 播放页首帧前没有可见返回入口

首次进入播放页时，如果网络慢或失败，页面只有加载圈（或错误文案），没有返回
按钮，用户只能等系统返回键。真机上从历史进入播放页时，加载持续了数分钟，
体验明显受阻。

修复：在 `PlayerPage` 中，控制器未初始化时（加载 / 错误）叠加左上角返回按钮，
复用 `PlayerRoundButton`，点击时立即落盘历史并 `pop`。新增
`test/features/player_back_test.dart` 覆盖「首帧前存在返回按钮且可退出」。

### 2. 请求可能长时间不返回

dio 的 `connectTimeout` / `receiveTimeout` 只覆盖连接与收发阶段；在本机代理 /
TLS 握手的场景下，请求会卡住很久，页面一直转圈。为每次尝试加一层总时长上限
（默认 20s），超时按可重试错误处理，最终给出「请求超时，请稍后重试」。

修复：`HanimeClient` 增加 `attemptTimeout`、`maxAttempts` 参数，并在
`_dio.get(...)` 外层使用 `Future.timeout`。新增
`test/data/hanime_client_test.dart` 用一个永不返回的 adapter 验证：
请求按总时长失败、重试次数符合预期、不会无限等待。

验证：修复后从发现页发起搜索，约 66s 内进入错误态（3 次尝试 + 退避），
不再无限加载。

### 3. Riverpod 3 自动重试把失败拖成分钟级

Riverpod 3 默认会对失败的 provider 自动重试 10 次（指数退避，最长 6.4s），
与 `HanimeClient` 自身的 3 次重试叠加后，详情 / 播放页会一直停在加载态：
真机上从历史进入播放页等待 4 分钟仍在转圈。数据层已经负责重试，界面也有
手动「重试」，这层自动重试既多余又掩盖了错误态。

修复：新增 `noAutoRetry`（`lib/data/providers/retry_policy.dart`），在
`homeFeedProvider`、`filmDetailProvider`、`commentFirstPageProvider` 上
设置 `retry: noAutoRetry`。新增 `test/data/content_providers_test.dart`
断言失败只请求一次且立即进入错误态。

验证：重建安装后从历史进入播放页，约 1 分钟内进入错误态并保留返回按钮。

## 截图

本轮历史设备截图（原始 30 张，540×960）已从公开仓库移除，仅保留于私有归档，不随仓库分发。

## 结论

- **能用的**：启动、18+ 门槛、四页导航、主题与玻璃设置（含持久化）、收藏 /
  历史本地列表与续播路由、所有错误态与重试、播放页首帧前返回。
- **被网络阻塞的**：首页 / 发现 / 详情 / 播放的真实数据。宿主机 `curl` 同样是
  403，属于站点或出口网络拦截，不是应用解析或请求代码的问题。
- **仍待复验**：真实直链播放（倍速、拖动、全屏、画质切换）、真实搜索分页、
  详情评论分页。需要能访问 `hanime1.me` 的网络环境。
- **发布相关**：release 签名仍只在本地脚本层面验证过，本轮未用真实 keystore
  构建 release APK；iOS 仍无法在 Windows 上验证。
