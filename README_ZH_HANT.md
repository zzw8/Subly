<div align="center">

<img src="https://subly.abits.top/assets/banner.jpg" alt="訂記 Subly Banner" width="100%" />

<br />

<img src="https://subly.abits.top/assets/app-icon.png" alt="訂記 Subly 淺色液態玻璃圖示" width="96" height="96" />

# 訂記 Subly

**原創 Android 液態玻璃訂閱管家 · 18 款服務 × 26 國價格監控 2.0 · 續費靈動島膠囊 · 家庭組 AA · 桌面小工具**

[简体中文](./README.md) · **繁體中文** · [English](./README_EN.md)

<p>
  <img src="https://img.shields.io/badge/Original-100%25_原創獨立開發-0A84FF?style=for-the-badge" alt="100% Original" />
  <img src="https://img.shields.io/badge/Android-7.0%2B_(API_24%2B)-16A34A?style=for-the-badge&logo=android&logoColor=white" alt="Android 7.0+" />
  <img src="https://img.shields.io/badge/Release-v1.3.1-10B981?style=for-the-badge" alt="v1.3.1" />
  <img src="https://img.shields.io/badge/Price-¥0_永久免費-F59E0B?style=for-the-badge" alt="Free Forever" />
  <img src="https://img.shields.io/badge/Languages-简体_%7C_繁體_%7C_EN-06B6D4?style=for-the-badge" alt="Trilingual" />
</p>

**[🌐 官方網站 & 線上互動體驗](https://subly.abits.top/)　·　[📦 GitHub Releases 下載 (`v1.3.1`)](https://github.com/zzw8/Subly/releases/latest)　·　[⬇️ 官網直鏈下載](https://subly.abits.top/#release)**

</div>

---

## ©️ 原創性聲明（Originality & Authorship）

**訂記 Subly** 由作者 **[@zzw8](https://github.com/zzw8)** 完全原創獨立設計與開發，所有應用程式介面、圖示視覺、底層資料結構及後端介面均為自主實作，基於 [MIT License](./LICENSE) 開源分享：

- **原創用戶端架構（Flutter + 原生 Kotlin）**：完整自主編寫的本地 `SQLite` 資料庫引擎、訂閱週期與月底日期鉗位演算法、預存錢包餘額聯動系統，以及基於 Android `MethodChannel` 與 `AlarmManager` / `NotificationManager` / `AppWidgetProvider` 的原生橋接層。
- **原創視覺與互動體驗**：原創淺色瓷釉液態玻璃（Porcelain Liquid Glass）App 圖示、實體卡面光影與金屬蝕刻紋路、3D 螺旋翻卡動畫、觸壓回饋以及自動適配淺/深色系統的 3 款原生桌面小工具佈局。
- **原創價格監控與匯率後端**：自主設計並維護的 Cloudflare Worker + KV 每日價格快照管道、多區官網網頁報價抓取解析器，以及歐洲央行 ECB + Open ER-API 雙源即時匯率彙總服務（同步內建於 [官網](https://subly.abits.top/)）。
- **純淨零侵入承諾**：不整合任何商業閉源廣告 SDK 或行為分析追蹤碼，不收集任何個人訂閱帳單隱私。

---

## 📱 實機介面預覽

<table>
  <tr>
    <td align="center" width="25%">
      <img src="https://subly.abits.top/assets/screens/wallet-3d.png" alt="3D 螺旋液態玻璃卡包" width="210" /><br />
      <sub><b>3D 螺旋卡包與列表檢視</b><br/>金額、AA 分攤與剩餘天數一目了然</sub>
    </td>
    <td align="center" width="25%">
      <img src="https://subly.abits.top/assets/screens/calendar-year.png" alt="即時倒數與年曆檢視" width="210" /><br />
      <sub><b>秒級續費倒數與年曆</b><br/>月度與年度帳單峰值分佈清晰呈現</sub>
    </td>
    <td align="center" width="25%">
      <img src="https://subly.abits.top/assets/screens/add-subscription.png" alt="熱門範本建卡與家庭 AA" width="210" /><br />
      <sub><b>58+ 服務範本與家庭 AA</b><br/>智慧辨識官方家庭方案按席位分攤</sub>
    </td>
    <td align="center" width="25%">
      <img src="https://subly.abits.top/assets/screens/settings-pro-free.png" alt="設定與桌面小工具、三語切換" width="210" /><br />
      <sub><b>三語切換與 26 國即時匯率</b><br/>Pro 全能力永久免費，無廣告零追蹤</sub>
    </td>
  </tr>
</table>

---

## ⚙️ 具體功能清單（v1.3.1）

### 1. 🪪 3D 液態玻璃卡包與 60+ 服務範本
- **三種檢視自由切換**：支援 **3D 螺旋卡包**、**完整平鋪**、**緊湊列表檢視**，伴隨跟手觸壓縮放與細膩震動回饋。
- **60+ 國內外熱門服務預設**：內建 ChatGPT Plus / **ChatGPT Go ($8)** / **ChatGPT Business ($25/席·2人起)**、Claude、Google AI、Spotify、Netflix、YouTube、iCloud+、Apple Music、Cursor、QQ 音樂、網易雲音樂、嗶哩嗶哩、88VIP、京東 PLUS、百度網盤等精細向量圖示與配色皮膚，並支援完全自訂卡片。
- **6 種計費週期與到期自動滾動續費**：支援 **每週 / 每月 / 每季 / 半年 / 每年 / 終身買斷**；到期自動續費時自動推進至下個計費週期並完成入帳扣款（同時處理月底日期鉗位）。
- **一鍵隱私遮罩與帳單卡片分享**：支援全鏈路隱私遮罩，並可一鍵產生 **3× 超清「訂閱帳單卡片」** PNG（液態淺白/曜石黑金 + 隱私遮罩）。

### 2. 📊 支出總覽、多維統計與預算看板
- **本月 / 本年預算與進度條**：即時區分 **已記帳**、**待記帳** 與 **預計總支出**，超支自動變色預警。
- **未來 12 個月扣費預測長條圖**：按真實扣費日預測全年各月支出高峰（含年付集中月份）。
- **分類佔比圓環圖與排行**：自動排查 AI 工具、影音娛樂等同類重複訂閱，定位高花費主力項目。
- **未來 7 天付款日程**：支援首頁直接點選日期並一鍵「記一筆」完成入帳。

### 3. ⏳ 秒級續費倒數與全景年曆
- **即時倒數卡片**：下一筆扣費倒數精確到秒（`天 時:分:秒`），配合週期進度條直覺掌握距下次扣款的時間比例。
- **月曆 / 年曆雙檢視**：年曆熱力圖一覽全年 12 個月帳單分佈；點選特定日期可查看當期金額、今年累計實付及首次訂閱至今的連續時長。

### 4. 📉 價格監控 2.1：CF 官網直抓為主 + 10 站容災補全
- **18 款全球熱門服務監控**：涵蓋 ChatGPT（Plus / Go / Business）、Claude Pro/Max、Spotify、Apple Music、Netflix 4K、iCloud+、YouTube Premium、Disney+、Google AI Pro、Microsoft 365、Cursor、GitHub Copilot、Obsidian、1Password、Notion、Dropbox。
- **CF Worker 官網直抓為主 + 10 站容災單源切換**：內建 10 個第三方價格監測池，每個服務依容災優先順序僅啟用 1 個有效輔助源補全官網直抓盲區，底部精簡單行標註來源。
- **優雅 ISO 貨幣排版、26 國篩選與分地區走勢**：低價區貨幣改為 `TRY 899` / `PHP 1,450` / `INR 2,099` 對齊排版（自動去除整數 `.00`），支援 `實抓 · 參考` 計數與家庭人均 AA 切換。

### 5. 🌍 26 國官方即時匯率引擎
- 接入 **歐洲央行 ECB (Frankfurter)** 與 **Open ER-API** 雙重權威來源（經 `Cloudflare Worker` 主源 + `subly.abits.top` 備源），支援 **11 個常用貨幣 + 15 個低價區貨幣**共 **26 種貨幣**自動聯網校準，並提供離線保底匯率與自訂微調視窗。

### 6. 👨‍👩‍👧‍👦 智慧家庭組拼車 AA 分攤
- **依應用精準辨識**：自動判斷服務是否提供官方家庭/團隊方案（如 Spotify Family、iCloud+、YouTube、Netflix、Google AI、1Password 等），自動展開 AA 席位分攤面板（如 `共 6 席 / 自佔 1 席`）；對僅單人版的服務（如 QQ 音樂、網易雲、嗶哩嗶哩、Cursor 等）預設維持單人全額記帳，並將手動開關摺疊收起不干擾畫面。
- **全鏈路口徑聯動**：月均支出、支出總覽、統計榜單、預存錢包自動扣款與桌面小工具皆依您的 **AA 實付分攤金額** 計算。

### 7. 🧩 3 款原生 Android 液態玻璃桌面小工具
- **零額外依賴純原生實作**：採用 Kotlin `AppWidgetProvider` + XML 液態玻璃圓角漸層背景，自動適配系統 **淺色純淨 / 深色曜石** 主題：
  1. **2×2 緊湊月均卡片**：月均/AA 總支出、活躍數量、隱私遮罩自動同步。
  2. **4×2 即將續費清單**：顯示未來待扣款佇列、AA 標記與對應日期。
  3. **4×1 倒數膠囊條**：桌面橫條直覺顯示下一筆扣費倒數計時與金額。
- 支援於 App 內 **設定 → Android 桌面小工具** 即時預覽樣式並一鍵釘選（Pin）至系統桌面（`v1.1.1` 已採用純 `FrameLayout` + 輕量 PNG 重構小工具，徹底修復部分機型載入異常問題）。

### 8. 💳 多預存錢包、本地鬧鐘提醒與全量三語
- **多預存錢包**：管理禮品卡、外幣虛擬卡及各類儲值帳戶，支援多套精選錢包封面皮膚，關聯訂閱扣款時自動更新可用餘額。
- **原生頂部懸浮靈動島膠囊 & 清爽通知提醒**：支援在續費當天彈出貼合頂部挖孔的純黑懸浮靈動島膠囊（所有待續費應用圖示自適應縮小排布，點擊平滑展開液態玻璃卡片），配合清爽原生通知樣式。
- **國內極速更新（arm64 瘦身 + 4 執行緒斷點續傳 + 自動刪包）**：依 CPU 架構自動拉取 `21.44 MB` 的 `arm64-v8a` 輕量包，支援 4 路鏡像測速擇優、4 執行緒斷點續傳、SHA-256 校驗與重啟自動清理舊安裝包快取。

---

## 📦 下載與校驗（v1.3.1）

- **輕量版推薦（arm64-v8a，體積減少 64%）**：[`Subly-v1.3.1-arm64.apk`](https://l4fu6yphqiyksnlg.public.blob.vercel-storage.com/Subly-v1.3.1-arm64.apk)（`21.44 MB` / `22,482,209` 位元組）
- **全架構通用版（Universal）**：[`Subly-v1.3.1.apk`](https://l4fu6yphqiyksnlg.public.blob.vercel-storage.com/Subly-v1.3.1.apk)（`59.54 MB` / `62,433,631` 位元組）
- **GitHub Releases 下載**：[`https://github.com/zzw8/Subly/releases/latest`](https://github.com/zzw8/Subly/releases/latest)
- **官方網站直下**：[`https://subly.abits.top/`](https://subly.abits.top/)
- **適用系統**：Android 7.0+（API 24+）
- **SHA-256 校驗碼**：
  ```text
  arm64-v8a : c653fab979fba693e73b3a169ef56614c82f9e9f36a0b1ea616a80b130295075
  universal : bf954bc16c2c24bd49bc6b9bdfe4d8b62e6c7e20cce2cc86e01989c6f920d3b6
  ```

> 提示：目前 APK 使用 Android Debug 憑證簽章，安裝前請核對上方 SHA-256 校驗碼。

---

## 📄 開源協議

本專案基於 [MIT License](./LICENSE) 開源。
