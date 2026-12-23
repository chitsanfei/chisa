# 验证记录（2026-12-15 · 第三轮）

本轮覆盖四项：无障碍与字号、崩溃恢复、首页继续观看、包体积。

- 设备：MuMu 模拟器，Android 15（API 35），x86_64，1080×1920（横屏截图为 1920×1080）
- 代码基线：本轮改动后的本地工作树；`flutter analyze` 无问题，`flutter test` 127 项全部通过
- 说明：下文严格区分「设备实测」「组件测试」与「本地构建测量」，未执行的项目列在最后。

## 1. 无障碍与字号

### 组件测试（通过）

`test/features/text_scale_test.dart` 在 1170×2532 @3x 下分别以 1.3x / 2.0x
字号渲染首页、发现、收藏、我的，逐页断言 `tester.takeException()` 为空；
同时验证 PosterCard / GlassPill 暴露 `button` + label + 点击动作语义。

### 设备实测（通过）

- `adb shell settings put system font_scale 1.3`，重启应用：
  顶栏同时显示 `chisa` 与「私人放映厅」，泳道与底部导航无溢出。
- `font_scale 2.0`：顶栏收起副标题，
  头图与继续观看卡片随内容增高，没有黄黑溢出条。
- 以上取自第 1 项改动后的 debug 包实测；验证结束后已把字号重置为 1.0。

## 2. 崩溃恢复（设备实测，通过）

构建并安装了本轮 release 包：

```bash
flutter build apk --release --split-per-abi --obfuscate \
  --split-debug-info=build/app/outputs/symbols
adb install build/app/outputs/flutter-apk/app-x86_64-release.apk
```

1. 首次启动完成 18+ 确认，Cloudflare 页选择「稍后再说」进入应用。
2. 停留在「收藏」页（路由 `/library`），从**前台**执行
   `am force-stop me.chitsanfei.chisa`。
3. 重新启动：首页之上出现「上次异常退出」卡片，带「重新开始 / 继续上次」。
4. 点「继续上次」直接回到「收藏」页，说明最后路由已持久化。
5. 再按 Home 退到后台（触发 `paused`，清除标记），随后 `force-stop` 杀死后台进程；
   重新启动不再出现提示，说明正常离开后跨进程重启不会误报。

## 3. 首页继续观看

### 组件测试（通过）

`test/features/home_continue_test.dart` 预置 8 条未看完历史 + 1 条已看完记录：

- 首页只显示最近 6 条，顺序与历史一致，首位进度为 13/30；
- mock / 站点自带的「继续观看」泳道被替换，普通泳道保留；
- 点击首张 ContinueCard 后，播放页收到 `videoId=8` 且
  `initialPosition=13:00`（即路由 `?t=780`）。

`test/data/home_feed_merge_test.dart` 另外覆盖已看完、0 进度、重复记录、
时长未知与空历史。

### 未在设备验证

真机继续观看需要先实际播放一段视频产生历史；本轮没有在模拟器上完成这条链路，
以上结论来自组件测试。

## 4. 包体积

本机用临时自签名 keystore（仓库外生成，验证后已删除）构建：

```bash
flutter build apk --release --split-per-abi --obfuscate \
  --split-debug-info=build/app/outputs/symbols
```

| ABI | 体积 |
| --- | --- |
| armeabi-v7a | 18.90 MiB（19,816,778 字节） |
| arm64-v8a | 21.45 MiB（22,492,870 字节） |
| x86_64 | 22.73 MiB（23,837,184 字节） |

符号表位于 `build/app/outputs/symbols/`（三个 `.symbols`，共约 12 MB）。
x86_64 release APK 已在模拟器安装并完成上述恢复验证，说明拆分产物可正常启动。
CI 已改为相同的拆分 / 混淆参数，并单独上传 symbols；README 记录同一组体积。

## 未验证 / 限制

- iOS：需要 macOS + Xcode，本机无法构建。
- CI：GitHub Actions 仍受账户计费问题影响，未实际运行；改动只做了本地命令验证。
- 真实发布密钥：本轮使用临时自签名 keystore 测量体积，未用生产密钥做真机安装验证。
- 首页继续观看的完整播放链路未在设备上走通，仅覆盖组件测试。
