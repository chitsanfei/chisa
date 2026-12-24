# Third-party notices — native playback

Chisa 的移动端播放器通过 `fvp 0.41.0`（Flutter 插件）使用预编译的 `libmdk` SDK。
以下结论基于 2026-12-24 对上游 `v0.41.0` 源码/发布资产核对：

## fvp 0.41.0

- 来源：pub.dev `fvp` 0.41.0（`pubspec.lock` 固定）。
- 许可：BSD-3-Clause，Copyright 2022 Wang Bin（`LICENSE` 原文第三条模板残留 “Google Inc.”，按原文保留）。
- 义务：再分发时保留版权声明、条件与免责声明；不得用作者名义背书。
- 应用内：`lib/core/player/third_party_notices.dart` 通过 `LicenseRegistry` 注册，可在「关于 → 开源许可」查看。

## libmdk / MDK SDK 0.41.0

- 许可形态：预编译二进制商业包，不是开源许可证。`mdk.podspec` 的 `s.license` 为 `Commercial`，
  正文为 MIT 式许可文本（Copyright 2020-2025 WangBin，要求保留版权与许可声明）。
- 免费使用条款（README）：*“Free for Flutter users. A key is already included. Can be commercial softwares.”*
  因此对当前 Flutter 应用：无需付费、允许商用、随 FVP 已包含密钥；但不属于可自由再分发的开源 SDK。
- 义务：保留 WangBin 版权与许可声明（已加入应用内许可页）；不得把 SDK 本身当作开源组件单独再分发。
- 结论：满足「不付费且许可条款明确」的播放器验收前提；继续使用 FVP + libmdk，不切换替代方案。

## 双端 SDK 固定来源

| 平台 | 固定来源 | 大小 | SHA-256 |
| --- | --- | --- | --- |
| Android | `https://github.com/wang-bin/mdk-sdk/releases/download/v0.41.0/mdk-sdk-android.7z` | 20,494,319 | `4e75c5bf59be2ad9c29765ed1032505fd7a745a9687cc0ed593f1b2f7b12b3f9` |
| iOS | `https://github.com/wang-bin/mdk-sdk/releases/download/v0.41.0/mdk-sdk-apple.zip` | 74,769,328 | `ba4cb4718b660785c3c9bceb763baee9827e6431fabdfffc8f04be31f4131613` |

- Android：`android/build.gradle.kts` 向 FVP 的 CMake 注入 `FVP_DEPS_URL`、`FVP_DEPS_ARCHIVE`、`FVP_DEPS_SHA256`；
  FVP `cmake/deps.cmake` 下载后强制校验 SHA-256（本地构建日志已确认从固定 URL 下载并校验通过）。
- iOS：Flutter 3.50.2 以 Swift Package Manager 集成 `fvp/darwin/fvp/Package.swift`，其 `binaryTarget("mdk")`
  已固定到上述 GitHub Release 资产并带 SwiftPM checksum（即该 zip 的 SHA-256，已下载复核一致）；
  `ios/Podfile` 不重复引入 `mdk` pod，避免 `mdk.framework` 被重复嵌入。

## 单源 MP4 并发能力边界

当前 watch 页只解析单个 MP4 直链；下载器为单 HTTP GET（Range 续传），没有 HLS/DASH 清单或分片并发下载器。

- `player: { 'demux.buffer.ranges': '4' }` 是 demux 缓存区间数量（LRU/合并），**不是**并发连接/并发分片请求。
- `buffer: '1500+8000'` 是缓冲时长范围（最小 + 最大毫秒），也不代表并发。
- 可验证边界：1 个 demux 连接 + 最多 4 个缓存区间 + 解码线程/硬解回退；分片源有限并发与失败回退本版本未实现、无证据。
