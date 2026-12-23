# 真机验证记录 · 2026-12-14（P0 播放闭环与错误分类）

## 环境

| 项 | 值 |
| --- | --- |
| 设备 | MuMu 模拟器，`127.0.0.1:16384` |
| 系统 | Android 15（API 35），型号 `ABR-AL80` |
| 分辨率 | 1920×1080（横屏） |
| Flutter | 3.50.2 stable，Dart 3.14.2 |
| 构建 | `flutter build apk --debug`（Impeller / Vulkan） |
| 应用 | `me.chitsanfei.chisa`（debug，0.1.0 build 1） |

本轮验证蓝图 P0 的五项：断点续播、屏幕常亮、画质 / 倍速记忆、冷启动、
错误分类。所有设备操作均在 debug 包上完成。

## 自动化门槛

| 项 | 结果 |
| --- | --- |
| `flutter analyze` | `No issues found!` |
| `flutter test` | 93 项全部通过 |
| 新增测试 | `player_resume_test` 3 项、`playback_settings_test` 3 项、`keep_awake_test` 2 项、`hanime_error_copy_test` 2 项 |

其中与验收直接对应的用例：

- `未传 t 时从历史 5:00 处续播`：注入 5:00 历史后播放器 seek 到 5:00±2s。
- `播放设置里的 1080P 与 1.5x 会应用到新播放`：选源 URL 为 1080p，播放速率为 1.5x。
- `播放时开启常亮，暂停时关闭`：切后台 / 暂停走 disable，恢复播放走 enable。
- `六种错误码各自映射到不同文案与动作`：blocked / timeout / offline / parse /
  notFound / sourceExpired 得到六种文案，blocked / offline / parse 附带动作。

## 设备验证

### 1. 断点续播

- 从首页「立即观看」进入《着世恋 (Marin) - 03 + EXTRA》（05:14），
  播放到约 04:49 时按返回退出。
- 再次点击「立即观看」，6 秒后控制层显示 `04:58 / 05:14`：
  从上次位置继续，而不是从 00:00 开始。
- 详情页 / 首页跳转已带 `t`，播放页在缺少 `t` 时回读本地历史；
  `resume < duration - 2s` 的守卫保留。

### 2. 屏幕常亮（10 分钟）

- 将系统熄屏时间临时改为 15 秒：`settings put system screen_off_timeout 15000`。
- 打开 47:09 的长视频（1080p，1x），连续播放 10 分钟，每分钟检查一次：

| 时间 | 检查 | 结果 |
| --- | --- | --- |
| 17:15:56 – 17:25:00 | `dumpsys power` 的 `mWakefulness` | 每次均为 `Awake` |
| 17:15:56 – 17:25:00 | `dumpsys window` 的 `fl=KEEP_SCREEN_ON` | 每次均为 1 |
| 结束后 | 播放器进度 | `10:42 / 47:09`，仍在播放 |

15 秒的熄屏阈值下持续 10 分钟未熄屏，说明播放期间的常亮生效。
测试结束后已把 `screen_off_timeout` 恢复为 600000。

### 3. 画质与倍速记忆

- 在「我的 → 播放」选择 1080P + 1.5x，进入播放器后右上角显示 `1080p`、`1.5x`，
  画质选择不再固定为「≤720 最高档」。
- 强杀进程后重新启动：`LaunchState: COLD`，再次进入「我的 → 播放」，
  仍选中 1080P + 1.5x；播放器仍应用 1080p / 1.5x。
- 为完成 10 分钟测试曾临时改为 1x，测试后已恢复 1.5x。

### 4. 冷启动

- 第一次 `am start -W`（此前已有进程）：`TotalTime: 4700ms`。
- 强杀后第二次冷启动：`LaunchState: COLD`，`TotalTime: 2756ms`。
- 结构变化：`main` 先 `runApp`，玻璃 shader、选择器、缓存清理与会话恢复
  移入 `AppBootstrap`，数据 provider 等待 bootstrap 时首页显示骨架。
- **如实说明**：没有保留改动前的基线构建，因此上面两个数字不能作为
  「首帧提前 X ms」的 A/B 对比；只能证明冷启动可用、且首帧不再被预加载阻塞。
  debug + 模拟器的绝对耗时不代表 release 表现。

### 5. 错误分类

- 六类错误码到文案 / 动作的映射由单元测试注入验证（见上）。
- 设备上没有逐个注入六类故障；页面的「去验证 / 先看缓存 / 上报问题」按钮
  已接到对应行为，但未在真机逐项点击验证。

## 追加验证 · 首页中心光晕移除

- 首页中心光晕移除已合入 master：`AmbientBackground` 只保留 `backgroundTop → background` 纵向渐变，移除三团 `_Glow` 与居中径向暗角；MuMu `127.0.0.1:16384`（Android 15）深色 / 浅色首页实测背景水平行亮度极差 ≤ 1/255（深色 y=945 为 0.2，浅色 y=945 为 1.0），中心不再发亮、四周无硬暗角。

## 日志

`adb logcat -d -s flutter` 在 10 分钟播放期间只有 Impeller 与 Dart VM service
启动日志，无未捕获异常、无播放错误栈。

## 结论

- P0 五项均已落地；断点续播、屏幕常亮、画质 / 倍速记忆在设备上通过。
- 冷启动改为首帧优先，但「提前多少」缺 A/B 基线，按结构变化如实记录。
- 错误分类的六种文案与动作由单元测试覆盖，设备侧只做了普通流程回归。
- 仍未覆盖：release 签名包、iOS（需 macOS）、真实弱网 / 超时注入。
