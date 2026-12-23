# 画中画（PiP）与后台音频评估

> 评估时间：2026-12-16。**本文只是方案与工作量评估，不包含功能实现**；
> 本轮没有启用任何后台模式，也没有接入音频会话 / PiP 插件。本机为 Windows，
> iOS 侧无法构建或实测，Android 行为也只基于代码与平台文档判断。文中的工作量
> 是工程估算，不是实测结果。

## 1. 结论摘要

- **本轮维持现状**：切到后台 / 锁屏即暂停播放并立即保存观看进度，不放后台音频，
  不进入系统 PiP；`Info.plist` 不声明 `UIBackgroundModes`，Android 不添加 PiP 配置。
- **后台音频**：技术上可行，跨端成本中等。iOS 主要是 `AVAudioSession` + `audio`
  后台模式 + 调整生命周期暂停逻辑，锁屏媒体控制还需原生 / 插件桥接；Android
  除音频焦点外，通常需要前台服务（`FOREGROUND_SERVICE_MEDIA_PLAYBACK` + 通知）
  才能在后台稳定播放。需先确认产品是否接受「锁屏后继续消耗视频流量听声音」。
- **画中画（PiP）**：
  - **Android**：成本较低（小–中）。现有 `video_player` 继续渲染即可，主要加
    Manifest / 进入退出 PiP 的 `Activity` 桥接与播放控制 `RemoteAction`。
  - **iOS**：成本高（大）。当前 `video_player` 走 Flutter 纹理渲染，系统 PiP
    需要原生 `AVPlayerViewController` 或 `AVPlayerLayer` + `AVPictureInPictureController`，
    相当于替换 iOS 播放层并同步现有全部控件 / 手势 / 进度状态，且必须在
    macOS + 真机上开发验收，不建议在没有 macOS 环境时启动。
- **建议优先级**：若下轮要排期，先做 **Android PiP**；**iOS 后台音频**可作为
  低风险先行项（需产品确认）；**iOS PiP** 单独立项并预留 macOS 真机窗口。若产品
  只能接受「保持简单」，当前行为（暂停 + 存进度）本身就是完整可用的降级方案。

## 2. 现状（代码事实）

| 项 | 现状 | 位置 |
| --- | --- | --- |
| 播放引擎 | `video_player` 2.9.0：Android 走 ExoPlayer（纹理），iOS 走 AVPlayer（`video_player_avfoundation` 纹理渲染） | `pubspec.yaml`、`player_page.dart` `_prepare` |
| 生命周期 | 任何非 `resumed` 状态都 `pause()`、关闭屏幕常亮、强制写入观看历史；回前台若仍在播则重新常亮 | `player_page.dart` `didChangeAppLifecycleState` |
| 控件与手势 | 自绘 Flutter 控件：播放 / 暂停、拖动、倍速、画质切换、全屏与锁定、亮度 / 音量竖直手势、缓冲与错误页 | `lib/features/player/presentation/` |
| 屏幕常亮 | `wakelock_plus`，可注入 `KeepAwake` 边界 | `lib/core/platform/keep_awake.dart` |
| 离线文件 | `StreamSource.localPath` 时用 `VideoPlayerController.file`，否则 `networkUrl` | `player_page.dart` |
| 音频会话 | 无 `audio_session` / `just_audio` / `audio_service`，未设置 `AVAudioSession`，无音频焦点 / 锁屏控制逻辑 | `pubspec.yaml` |
| 后台 / PiP 配置 | iOS `Info.plist` 无 `UIBackgroundModes`；Android Manifest 的 `MainActivity` 无 `supportsPictureInPicture`，无前台服务权限 / 声明 | `ios/Runner/Info.plist`、`AndroidManifest.xml` |
| 内容源 | 全部为站点视频直链（MP4，带时效签名）或已下载的 MP4，没有纯音频源 | `StreamSource`、站点解析 |

## 3. 方案拆解

### 3.1 后台音频（锁屏 / 切到其他 App 继续出声）

**需要做的事**

1. **产品决策**：哪些场景允许后台继续（所有播放 / 仅音频模式 / 设置开关）、是否
   显示锁屏控制、是否允许在移动网络下后台继续消耗流量。
2. **iOS**
   - `Info.plist` 声明 `UIBackgroundModes` → `audio`（只在功能真正实现后）。
   - 播放开始时配置 `AVAudioSession` category `.playback` 并激活；停止 / 离开播放页
     时释放，处理中断（来电、闹钟、其他 App 抢焦点）、耳机拔出、线路变化。
   - `didChangeAppLifecycleState` 区分「后台音频开启且正在播放」与普通场景：前者
     不暂停、不关音频；视频画面可暂停更新。
   - 锁屏 / 通知中心「正在播放」与远程控制需要 `MPNowPlayingInfoCenter`、
     `MPRemoteCommandCenter`（原生代码或 `audio_service` 类插件）；没有它也能出声，
     但锁屏无法暂停 / 拖动，体验不完整。
   - 防锁屏挂起：当前 `wakelock` 仅前台有效，后台继续由后台音频模式保障。
3. **Android**
   - 音频焦点申请 / 释放与中断处理（`AudioAttributes` + audio focus）。
   - 长时间后台播放通常需要媒体播放前台服务（`FOREGROUND_SERVICE` +
     `FOREGROUND_SERVICE_MEDIA_PLAYBACK` 权限、`foregroundServiceType="mediaPlayback"`、
     常驻通知渠道），否则进程退到后台后容易被系统回收或限制。
   - 通知栏 / 锁屏媒体控制（`MediaSession`）与点击回到播放页。
4. **业务状态同步**
   - 后台期间进度仍按现有节流落盘；回前台时用真实播放位置刷新 UI。
   - 直链过期 / 网络中断 / 播完时的错误与停止策略；退出播放页必须释放音频会话与
     前台服务，不能出现「页面已退仍在响」。
   - 离线下载文件与在线流走同一状态机。
   - 注意：视频直链在后台持续拉流会消耗流量与电量；是否降码率 / 仅音频需要源支持
     （当前没有独立音轨源）。

**工作量与风险**

- iOS：中（约 2–4 人日加 macOS 真机验收），风险主要在音频会话中断与锁屏控制。
- Android：中（约 2–4 人日加真机验收），风险在前台服务生命周期、Android 13+
  通知权限（`POST_NOTIFICATIONS`）与厂商省电策略。
- 合规 / 产品：需要明确后台听音是否符合站点条款与商店描述；App Store 需要说明
  使用 `audio` 后台模式的合理性。

### 3.2 iOS 画中画（PiP）

**核心障碍**：系统 PiP 由 `AVPictureInPictureController` 接管原生 `AVPlayerLayer`。
`video_player_avfoundation` 把 AVPlayer 画面采样成纹理交给 Flutter 渲染，系统没有
可接管的原生播放控制器 / 图层，所以**无法只靠 Flutter 层加一个 PiP 按钮实现**。

**可选路径**

| 路径 | 做法 | 优点 | 代价 / 风险 |
| --- | --- | --- | --- |
| A. 原生 `AVPlayerViewController` 平台视图 | iOS 播放页改为 `UiKitView` 承载 `AVPlayerViewController`（`allowsPictureInPicturePlayback = true`，可选自动 PiP） | 系统控件、PiP、后台媒体控制开箱即用，最稳 | 现有全屏 / 手势 / 自绘控件与系统控件需要重新划界；画质切换、文件播放、进度、亮度音量手势全部要桥接或调整；iOS / Android 播放实现分叉 |
| B. 自建 `AVPlayerLayer` + `AVPictureInPictureController` | 保留自绘控件，原生层只负责播放与 PiP 内容源，PiP 中提供自定义播放 / 暂停 `AVPictureInPictureControllerDelegate` 控制 | 视觉更统一，可按现有控件扩展 | 原生代码最多：视频层平台视图、时间 / 缓冲 / 错误流同步、单元与真机调试成本高 |
| C. 第三方 PiP 插件 | 引入封装好 PiP 的 Flutter 插件 | 起步快 | 多数插件仍需替换播放器，维护度 / 平台版本 / 许可证需审查；当前 Windows 环境无法验证，不建议盲接 |
| D. 仅后台音频不做 PiP | 见 3.1，PiP 窗口内不可用 | 改动远小于替换播放层 | 不是真正的画中画，仅声音继续 |

**不论选哪条路都需要**：`UIBackgroundModes` 加 `audio`；`AVAudioSession` `.playback`；
处理 `isPictureInPictureSupported()`；PiP 进入 / 退出、返回 App、关闭播放页的状态
同步；播放历史与进度在 PiP 期间照常保存；`AVPlayerViewController` / `AVPictureInPictureController`
与其 delegate 的释放（避免循环引用导致播放页泄漏）。

**工作量估算**：路径 A 约 4–8 人日，路径 B 约 6–12 人日，另加 macOS 配置与 iPhone /
iPad 真机回归；需要产品同步确认小窗交互与现有控件取舍。风险等级：**高**。

### 3.3 Android 画中画（PiP）

- 系统要求 Android 8.0+（API 26+）；目标 / 编译 SDK 跟随 Flutter 当前配置。
- `MainActivity` 增加 `android:supportsPictureInPicture="true"`，并在 `configChanges`
  中覆盖 `screenSize|smallestScreenSize|screenLayout|orientation`（当前清单已有
  这些 `configChanges`，主要核对补全即可）。Android 12+ 可无缝缩放，旧版本切换会
  重建界面，需要保存 / 恢复播放状态。
- 进入 PiP：Android 原生侧调用 `enterPictureInPictureMode(PictureInPictureParams)`
  （按钮触发或 `onUserLeaveHint` 自动进入，按产品选择），通过方法通道从 Flutter
  传播放状态并注册播放 / 暂停 / 快进等 `RemoteAction`。
- 现有 `video_player` + 自绘控件在 PiP 中仍由 Flutter 渲染，退出 / 进入时调整隐藏
  多余控件的布局；音频焦点由 ExoPlayer 处理，但需验证与其他音频 App 抢占的行为。
- **工作量估算**：约 2–4 人日 + Android 模拟器 / 真机验证；风险等级：**中低**。
  不需要替换播放器，是三条路径里投入产出比最高的一项。

## 4. 方案对比

| 能力 | 平台 | 工作量 | 主要难点 | 可本机验证程度 | 建议 |
| --- | --- | --- | --- | --- | --- |
| 后台音频 | iOS | 中 | 音频会话中断、锁屏控制、后台模式审核理由 | 无（需 macOS） | 产品确认后立项 |
| 后台音频 | Android | 中 | 前台服务生命周期、通知权限、省电策略 | 模拟器可验证大部分 | 与 iOS 一起评估 |
| 画中画 | iOS | 高 | 需替换 / 桥接原生播放层 | 无（需 macOS + 真机） | 暂缓，单独立项 |
| 画中画 | Android | 中低 | PiP 回调与状态同步、旧版本重建 | 模拟器可验证大部分 | 若排期优先做 |

## 5. 建议与里程碑（若获批）

1. **保持本轮范围**：不改播放生命周期、不加后台模式，继续「切后台暂停 + 立即存进度」。
2. **决策门**：产品先明确要「后台听音」还是「小窗看画面」。
   - 选后台音频：先做共享的播放状态 / 音频会话抽象，再分别接 iOS 与 Android。
   - 选画中画：优先 Android；iOS 等有 macOS 环境时再单独立项。
3. **实现时配套改动清单**
   - iOS：`Info.plist` `UIBackgroundModes: [audio]`（仅实现后）、`AVAudioSession` 配置与
     中断处理、生命周期暂停逻辑按后台播放开关分支、锁屏控制；如做 iOS PiP 还需
     原生播放视图替换。
   - Android：Manifest 权限 / 前台服务 / `supportsPictureInPicture`、通知渠道、
     `MediaSession` / `RemoteAction`、音频焦点。
   - Dart：播放页状态机（前后台、PiP、音频焦点、退出清理）、设置项与文案（三种语言）、
     历史保存与恢复逻辑回归。
4. **验收标准**
   - 切后台 / 锁屏按设置继续或暂停；回前台 UI 位置与真实进度一致。
   - 来电 / 闹钟 / 其他 App 播放后按预期暂停或降低，不出现双声或静音残留。
   - 退出播放页、关闭 PiP、播完、出错后音频彻底停止，通知 / 前台服务被撤销。
   - iOS 与 Android 各自真机通过对应检查表，并同步更新
     [`docs/ios-adaptation-checklist.md`](ios-adaptation-checklist.md) 与三语文案。
   - 离线文件与在线流、切换画质、倍速、全屏锁定等旧行为无回归。

## 6. 明确不做的事（本轮）

- 不添加 `UIBackgroundModes`（包括 `audio`），不接入 `audio_session` / `audio_service`。
- 不新增 Android 前台服务 / PiP 配置 / 通知权限。
- 不引入 PiP 相关第三方依赖，不改播放页生命周期暂停逻辑。
