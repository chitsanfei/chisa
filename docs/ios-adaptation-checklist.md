# iOS 适配清单（Info.plist / 后台 / PiP 检查表）

> 记录时间：2026-12-16。本机是 Windows 11 + Flutter，**没有 macOS / Xcode**。
> 本清单只区分两类结论：「已核对仓库配置」（读了 plist、pbxproj、Podfile 与 Dart
> 代码）和「待 macOS 验证」。本机没有执行 `pod install`、`flutter build ios` 或
> 任何 iOS 模拟器 / 真机运行，因此所有 iOS 运行时项都**未验证**。

## 1. 构建与部署基线

| 项 | 当前值 | 来源 | 状态 |
| --- | --- | --- | --- |
| 最低系统 | iOS 15.0 | `ios/Podfile`、`ios/Runner.xcodeproj/project.pbxproj` | 已核对；未构建 |
| Bundle ID | `world.shizuku.chisa` | `project.pbxproj` 的 `PRODUCT_BUNDLE_IDENTIFIER` | 已核对 |
| 设备族 | iPhone + iPad（`TARGETED_DEVICE_FAMILY = "1,2"`） | `project.pbxproj` | 已核对；iPad 布局未实测 |
| 显示名 / 包名 | `chisa` | `Info.plist` `CFBundleDisplayName` / `CFBundleName` | 已核对 |
| 版本号 | `$(FLUTTER_BUILD_NAME)` / `$(FLUTTER_BUILD_NUMBER)` | `Info.plist` + `pubspec.yaml` `0.1.0+1` | 已核对 |
| 启动入口 | `AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate` + `SceneDelegate: FlutterSceneDelegate`；单 Scene，`UISceneStoryboardFile=Main` | `ios/Runner/*.swift`、`Info.plist` | 已核对；未在 Xcode 运行 |
| 图标 / 启动图 | `Assets.xcassets/AppIcon.appiconset` 含 1024 等各尺寸 PNG，`LaunchImage.imageset` | `ios/Runner/Assets.xcassets` | 已核对 |
| 签名 / Entitlements | 仓库无 `Runner.entitlements`，未声明额外 Capability（推送、HealthKit、iCloud 等） | `ios/Runner` | 已核对；签名需 Apple 开发者账号在 macOS 配置 |
| Swift 版本 | 5.0 | `project.pbxproj` | 已核对 |

## 2. Info.plist 检查表

| Key | 当前值 / 状态 | 用途与判断 |
| --- | --- | --- |
| `CFBundleURLTypes` | scheme `chisa` | 承接 `chisa://watch/<id>` 深链；解析逻辑在 `lib/core/deeplinks/deep_link.dart`，需在真机验证冷启动 / 热启动与 `getInitialLink` + 事件流去重 |
| `UIApplicationSceneManifest` | 单 Scene（`UIApplicationSupportsMultipleScenes=false`），`SceneDelegate` | 适配 Flutter 新版 Scene 生命周期；多窗口明确不启用 |
| `UIApplicationSupportsIndirectInputEvents` | `true` | 支持触控板 / 鼠标间接输入（iPad 外接指针）；未实测 |
| `CADisableMinimumFrameDurationOnPhone` | `true` | 允许 ProMotion 高刷新率；未在 120Hz 真机实测 |
| `CFBundleLocalizations` | **本轮新增**：`zh-Hant`、`en`、`ja` | 与 `AppLanguage` 三种语言一致，向系统声明应用本地化列表；运行时切换由 Flutter 层 `AppStrings` 完成，不依赖系统语言 |
| `ITSAppUsesNonExemptEncryption` | **本轮新增**：`false` | 应用只使用系统 / HTTPS 标准加密，没有自研或非豁免加密算法；可减少 App Store Connect 每次构建的出口合规问答。发布前如引入自定义加密需重新评估并改为对应声明 |
| `UISupportedInterfaceOrientations` | iPhone：竖屏 + 左 / 右横屏；iPad：四向（含倒置） | 与播放器横屏全屏配合；未真机旋转验证 |
| `UIBackgroundModes` | **未设置（有意）** | 当前没有后台音频、PiP、后台下载、VoIP 等能力；不声明未使用的后台模式，避免能力误导与审核风险。启用条件见第 3 节与 `docs/pip-background-audio-evaluation.md` |
| `NSAppTransportSecurity` | **未设置（有意）** | 保持默认 ATS（仅 HTTPS）。`lib/` 中没有 `http://` 站点或媒体地址；选择器 `baseUrl` 与测试 fixture 的封面 / 视频直链均为 `https://`。若站点将来下发 HTTP 直链，应优先升级 URL 而不是盲目加 `NSAllowsArbitraryLoads` |
| 权限用途说明（`NS*UsageDescription`） | **未设置（有意）** | 当前不访问相机、麦克风、相册、通讯录、定位、蓝牙；本地通知不需要 Info.plist 用途串（权限由系统弹窗授予）。新增相关功能时再补对应 key，不要预先占位 |
| `UIRequiresFullScreen` | **未设置（有意）** | 允许 iPad 多任务 / 分屏；需要在 iPad 上确认横竖屏切换与安全区不溢出 |
| `LSApplicationQueriesSchemes` | **未设置** | 没有 `canOpenURL` 探测外部 App；分享走系统 Share Sheet，不需要白名单 |

## 3. 后台与系统集成检查表

| 能力 | 当前实现（仓库事实） | 需要的系统配置 | 本机结论 |
| --- | --- | --- | --- |
| 切后台暂停播放 | `PlayerPage.didChangeAppLifecycleState` 在非 `resumed` 时暂停控制器、释放常亮并强制写入观看历史（`lib/features/player/presentation/player_page.dart`） | 无 | 代码已核对；iOS 后台 / 来电中断实际表现未验证 |
| 屏幕常亮 | `wakelock_plus`，经可注入的 `KeepAwake` 包装，异常吞掉不影响播放；随播放 / 暂停 / 错误 / 退出开关 | 无 Info.plist key | 代码已核对；iOS 真机未验证 |
| 后台音频 | **未实现**：离开前台即暂停，不配置 `AVAudioSession`，不声明 `UIBackgroundModes` | 若实现：`UIBackgroundModes` 增加 `audio` + 运行期配置 `AVAudioSession` category `.playback` + 后台时不再暂停 | 未实现（评估见 `docs/pip-background-audio-evaluation.md`） |
| 画中画（PiP） | **未实现**：`video_player` 在 iOS 上通过 Flutter 纹理渲染，没有系统 PiP 所需的原生播放层控制；无 PiP 按钮 / 事件桥接 | 若实现：原生 `AVPlayerViewController` / `AVPlayerLayer` + `AVPictureInPictureController`，并声明 `audio` 后台模式 | 未实现（评估见下） |
| 离线下载 | 前台应用内队列，并发 1，完成后写应用文档目录；没有后台 `URLSession` / `BGTaskScheduler` | 当前不需要后台模式；应用挂起时 Dart 侧传输会停，恢复前台后按现有逻辑续传 / 暂停 | 仓库事实；iOS 后台挂起行为未实测（Android 行为见已知限制） |
| 本地通知 | `flutter_local_notifications`；`DarwinInitializationSettings` 在初始化时请求 alert / badge / sound 权限；仅本地提醒，未接入 APNs 远程推送 | 无 Info.plist 用途串；无 Push Notifications Capability | 未在 iOS 验证权限弹窗时机与前台通知展示（若前台不显示，需要在 `AppDelegate` 设置 `UNUserNotificationCenter` delegate 并验证） |
| 深链 | `app_links` + `chisa` scheme → `locationForDeepLink` → `/watch/:id` | `CFBundleURLTypes` 已有 | 未在 iOS 真机 / 模拟器打开验证（Android 已验证同类映射） |
| 分享 / 存储 / 安全存储 | `share_plus`、`path_provider`、`flutter_secure_storage`（Keychain）、`webview_flutter` | 无额外 entitlements；Keychain 默认无需 keychain-access-groups | 未在 iOS 验证 |

> 结论：**不要**为了「提前适配」先写 `UIBackgroundModes`。iOS / App Store 审核以
> 实际使用为准，空声明后台模式可能被要求说明甚至拒审。等对应功能真正实现并验证后
> 再添加。

## 4. PiP 检查表（实现前 / 验收时逐项勾选）

当前状态：未实现。以下清单供立项后使用，本机均未执行。

### 4.1 前置条件

- [ ] 产品确认范围：哪些页面允许进入 PiP、是否默认自动 PiP、是否允许锁屏后台音频、是否支持音频后台继续播放。
- [ ] 明确内容合规边界：仅对视频播放启用 PiP，不用 PiP 变相做纯音频后台播放；确认站点条款与 App Store Review Guidelines 要求。
- [ ] 方案选型（详见评估文档）：原生 `AVPlayerViewController` + 系统控件，或 `AVPlayer` + `AVPlayerLayer` + `AVPictureInPictureController` 自绘；评估是否保留现有 Flutter 播放控件。
- [ ] `video_player` 纹理路径不提供系统 PiP：需要平台视图 / 自建原生插件或替换 iOS 播放层，不能只加一个 Flutter 按钮。
- [ ] `UIBackgroundModes` 增加 `audio`（仅在 PiP / 后台音频真正实现后）。
- [ ] `AVAudioSession` 配置 `.playback`，处理激活 / 释放、中断（来电 / 闹钟 / 其他 App 抢占）、耳机拔出、静音开关语义。
- [ ] 运行时检查 `AVPictureInPictureController.isPictureInPictureSupported()`（设备 / 系统不支持时隐藏入口）。
- [ ] Flutter ↔ 原生桥接：play / pause / seek / 倍速 / 当前时间 / 缓冲 / 错误 / 播完事件双向同步，PiP 窗口内 play / pause / 关闭 / 回到 App 行为明确。
- [ ] 返回 App 后恢复全屏控件与进度一致；退出播放页时停止 PiP、恢复音频会话、释放 `AVPictureInPictureController` 与 delegate（避免循环引用）。
- [ ] 观看历史：PiP 期间暂停 / 关闭 / 切后台都要落盘进度，避免丢失。
- [ ] Android 并行评估：若也要 Android PiP，需要 Activity 支持 PiP（`supportsPictureInPicture` / `PictureInPictureParams`）与对应布局；与本 iOS 清单分开验收。

### 4.2 真机验收项（实现后）

- [ ] 播放中点击 PiP 按钮进入小窗，返回桌面小窗继续播放；点击小窗回到 App 全屏。
- [ ] 小窗内暂停 / 继续 / 关闭正常；关闭后音频停止，App 内状态一致。
- [ ] 锁屏 / 切到其他 App 行为符合产品定义；锁屏媒体控制（如实现）可播放 / 暂停。
- [ ] 来电、闹钟、耳机拔出后按预期暂停，恢复后可继续；音频焦点不残留。
- [ ] 播放中旋转、iPad 分屏 / 多任务、深色模式、不同屏幕尺寸下小窗与控件正常。
- [ ] 网络中断 / 直链过期 / 播完时退出 PiP并给出原有错误或重播处理。
- [ ] 退出播放页 / 返回首页后音频彻底停止，无常驻后台会话。
- [ ] TestFlight / App Store Connect 对后台模式、出口合规与隐私清单无警告。

## 5. macOS 上待执行的验证步骤

```bash
# 1) 依赖与 CocoaPods
flutter pub get
cd ios && pod install && cd ..

# 2) plist 语法与本轮新增键
/bin/plutil -lint ios/Runner/Info.plist
/usr/libexec/PlistBuddy -c "Print :CFBundleLocalizations" ios/Runner/Info.plist
/usr/libexec/PlistBuddy -c "Print :ITSAppUsesNonExemptEncryption" ios/Runner/Info.plist
/usr/libexec/PlistBuddy -c "Print :UIBackgroundModes" ios/Runner/Info.plist   # 目前应报 Does Not Exist

# 3) 无签名构建（需 Xcode 与 iOS SDK）
flutter build ios --release --no-codesign

# 4) 模拟器 / 真机运行
flutter run -d <device-id>

# 5) 深链（模拟器已启动并安装 App）
xcrun simctl openurl booted "chisa://watch/A80"
```

### 5.1 设备 / 模拟器验收表（待填写）

| 检查项 | 期望 | 状态 |
| --- | --- | --- |
| 冷启动 / 热启动 | 首页骨架 → 内容加载，不白屏 | 待 macOS 验证 |
| 语言切换 | zh-Hant / English / 日本語 即时切换并重启保持；系统语言列表包含三种 | 待 macOS 验证（Dart 层已有单测） |
| 深链 | `chisa://watch/<id>` 直达详情；无效链接被忽略不崩溃 | 待 macOS 验证（解析有单测） |
| 横竖屏 / iPad 分屏 | 播放全屏横屏，页面安全区不遮挡 | 待 macOS 验证 |
| 切后台 | 暂停并保存进度，回来保持当前播放页 | 待 macOS 验证 |
| 屏幕常亮 | 播放时不自动锁屏，暂停 / 切后台释放 | 待 macOS 验证 |
| 本地通知 | 首次初始化弹权限；收到新片提醒可点击跳转 | 待 macOS 验证 |
| WebView / Cloudflare | 应用内验证可完成，会话复用 | 待 macOS 验证 |
| HTTPS 媒体播放与分享 | 直链播放、Share Sheet 弹出 | 待 macOS 验证 |
| 后台音频 / PiP | 当前不支持；不出现空白后台模式声明 | 未实现，见评估文档 |

## 6. 本轮改动与遗留

- 已改 `ios/Runner/Info.plist`：新增 `CFBundleLocalizations`（`zh-Hant` / `en` / `ja`）与 `ITSAppUsesNonExemptEncryption=false`。
- 有意未改：`UIBackgroundModes`、`NSAppTransportSecurity`、各权限用途串、`UIRequiresFullScreen`。
- 遗留风险：iOS 构建、CocoaPods、签名、通知前台展示、深链与所有运行时行为均需在 macOS 上补验证；本轮未产生任何 iOS 构建产物。
