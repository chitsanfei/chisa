<div align="center">
  <img src="android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" width="96" height="96" alt="Chisa 應用程式圖示">
  <h1>Chisa</h1>
  <p>使用 Flutter 開發的 hanime1 非官方客戶端，支援 Android 與 iOS。</p>
  <p>
    <a href="CHANGELOG.md"><img src="https://img.shields.io/badge/Version-0.1.0%2B1-2F6FED" alt="Version 0.1.0+1"></a>
    <img src="https://img.shields.io/badge/Platform-Android%20%7C%20iOS-3DDC84" alt="Platform: Android | iOS">
    <a href="LICENSE"><img src="https://img.shields.io/badge/License-MITNC--1.0-2F6FED" alt="License: MITNC-1.0"></a>
  </p>
</div>

Chisa 是 hanime1 的非官方客戶端，介面採用深色影院風格與液態玻璃，提供繁體中文、English 與日本語。不需登入，收藏、觀看歷史與設定只儲存在本機。

## 介面

<table align="center">
  <tr>
    <td align="center" width="200"><img src="docs/screenshots/readme/01-home.png" width="180" alt="首頁"><br><sub>首頁</sub></td>
    <td align="center" width="200"><img src="docs/screenshots/readme/02-discover.png" width="180" alt="發現"><br><sub>發現</sub></td>
    <td align="center" width="200"><img src="docs/screenshots/readme/03-detail.png" width="180" alt="詳情"><br><sub>詳情</sub></td>
  </tr>
  <tr>
    <td align="center" width="200"><img src="docs/screenshots/readme/04-library.png" width="180" alt="收藏"><br><sub>收藏</sub></td>
    <td align="center" width="200"><img src="docs/screenshots/readme/05-stats.png" width="180" alt="觀看統計"><br><sub>觀看統計</sub></td>
    <td align="center" width="200"><img src="docs/screenshots/readme/06-profile.png" width="180" alt="我的"><br><sub>我的</sub></td>
  </tr>
</table>

截圖取自 Android 15 模擬器，深色主題、繁體中文介面；封面為離線示範用的漸層佔位圖。

## 功能

### 瀏覽與搜尋

- **首頁**：頭圖推薦、繼續觀看、橫向片單與「瀏覽標籤」。
- **發現**：關鍵字搜尋、題材與排序篩選、捲動載入下一頁；沒有關鍵字時顯示最近搜尋與熱門排行（依觀看次數取前 5 部）。
- **詳情**：評分、觀看次數、標籤、簡介、相關影片與評論，支援下拉重新整理。
- **搜尋歷史**：保留最近 10 個關鍵字，可單筆移除或一次清空。

### 播放

- 支援畫質切換、拖動進度並預覽時間、0.5–2x 倍速、全螢幕橫向、緩衝提示與播完重播。
- 雙擊畫面快進或快退 10 秒；長按以 2x 播放。
- 左半邊上下滑動調整亮度，右半邊上下滑動調整音量；左右滑動快進或快退。全螢幕時可鎖定控制項。
- **續播**：離開後從上次進度繼續，播放期間保持螢幕喚醒。
- **播放設定**：在「我的 → 播放」設定預設畫質（自動／720P／1080P）、預設倍速與片頭／片尾跳過秒數（0–120），播放到片頭或片尾區間時顯示跳過按鈕。

### 收藏、歷史與下載

- **收藏與觀看歷史**：只保存在本機，離線也能查看；觀看進度會自動保存。
- **離線下載**：在詳情頁選擇畫質下載，支援暫停與續傳、僅 Wi-Fi、下載前檢查剩餘空間；Android 會顯示下載進度通知。
- **下載管理**：查看快取與離線下載的空間佔用。可清理快取（不影響收藏、歷史與下載）、清除已完成的下載，也能個別播放、暫停、繼續、重試或刪除。

### 觀看統計與桌面小組件

- **觀看統計**：顯示本週觀看時長與類型分佈；可產生 4:5 觀影卡片並分享。
- **Android 桌面小組件**：顯示「繼續觀看」與「最近更新」，點擊後帶進度續播或進入詳情頁。

### 外觀與個人化

- **主題**：深色影院、淺色暖白與跟隨系統；深色模式可開啟 AMOLED 純黑，Android 12+ 可開啟 Material You 動態取色。
- **液態玻璃**：提供克制與果凍預設，可降低透明度；「我的 → 外觀」內建玻璃參數實驗室，可用滑桿即時預覽模糊與折射效果。

### 其他

- **關於與檢查更新**：顯示版本、性質與原始碼儲存庫，可查看開源授權；可手動檢查更新，只提示新版本與發布連結，不會自動下載或安裝。
- **錯誤提示**：載入失敗時說明原因（如需要驗證、逾時、離線或找不到影片），並提供重試或查看快取等操作。
- **年齡與站點驗證**：首次啟動需確認 18+，並在應用內完成一次站點驗證；驗證過期時會再次提示。

---

[MIT + NO CLAUDE License (MITNC-1.0)](LICENSE) © 2026 chitsanfei
