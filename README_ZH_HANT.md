<div align="center">

<img src="https://subly.abits.top/assets/banner.jpg" alt="訂記 Subly Banner" width="100%" />

<br />

<img src="https://subly.abits.top/assets/app-icon.png" alt="訂記 Subly 淺色液態玻璃圖示" width="96" height="96" />

# 訂記 Subly

**原創 Android 液態玻璃訂閱管家 · 26 國官方匯率 · 15 大低價區查價 · 家庭組 AA · 原生桌面小工具**

[简体中文](./README.md) · **繁體中文** · [English](./README_EN.md)

<p>
  <img src="https://img.shields.io/badge/Original-100%25_原創獨立開發-0A84FF?style=for-the-badge" alt="100% Original" />
  <img src="https://img.shields.io/badge/Android-7.0%2B_(API_24%2B)-16A34A?style=for-the-badge&logo=android&logoColor=white" alt="Android 7.0+" />
  <img src="https://img.shields.io/badge/Release-v1.2.0-10B981?style=for-the-badge" alt="v1.2.0" />
  <img src="https://img.shields.io/badge/Price-¥0_永久免費-F59E0B?style=for-the-badge" alt="Free Forever" />
  <img src="https://img.shields.io/badge/Languages-简体_%7C_繁體_%7C_EN-06B6D4?style=for-the-badge" alt="Trilingual" />
</p>

**[🌐 官方網站 & 線上互動體驗](https://subly.abits.top/)　·　[📦 GitHub Releases 下載 (`v1.2.0`)](https://github.com/zzw8/Subly/releases/latest)　·　[⬇️ 官網直鏈下載](https://subly.abits.top/#release)**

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

## ⚙️ 具體功能清單（v1.2.0）

### 1. 🪪 3D 液態玻璃卡包與 58+ 服務範本
- **三種檢視自由切換**：支援 **3D 螺旋卡包**、**完整平鋪**、**緊湊列表檢視**，伴隨跟手觸壓縮放與細膩震動回饋。
- **58+ 國內外熱門服務預設**：內建 ChatGPT、Claude、Google AI、Spotify、Netflix、YouTube、iCloud+、Apple Music、Cursor、QQ 音樂、網易雲音樂、嗶哩嗶哩、88VIP、京東 PLUS、百度網盤等精細向量圖示與配色皮膚，並支援完全自訂卡片。
- **6 種計費週期與月底鉗位**：支援 **每週 / 每月 / 每季 / 半年 / 每年 / 終身買斷**，切換週期或變更首次訂閱日會自動推算下次扣費日並處理 2 月 28/29 日及大小月鉗位，精準計算月均與日均成本。
- **一鍵隱私遮罩與帳單卡片分享**：支援全鏈路隱私遮罩，並在統計/總覽頁一鍵產生 **3× 超清「訂閱帳單卡片」** PNG（液態淺白/曜石黑金 + 隱私遮罩），直接儲存相簿或分享。

### 2. 📊 支出總覽、多維統計與預算看板
- **本月 / 本年預算與進度條**：即時區分 **已記帳**、**待記帳** 與 **預計總支出**，超支自動變色預警。
- **未來 12 個月扣費預測長條圖**：按真實扣費日預測全年各月支出高峰（含年付集中月份）。
- **分類佔比圓環圖與排行**：自動排查 AI 工具、影音娛樂等同類重複訂閱，定位高花費主力項目。
- **未來 7 天付款日程**：支援首頁直接點選日期並一鍵「記一筆」完成入帳。

### 3. ⏳ 秒級續費倒數與全景年曆
- **即時倒數卡片**：下一筆扣費倒數精確到秒（`天 時:分:秒`），配合週期進度條直覺掌握距下次扣款的時間比例。
- **月曆 / 年曆雙檢視**：年曆熱力圖一覽全年 12 個月帳單分佈；點選特定日期可查看當期金額、今年累計實付及首次訂閱至今的連續時長。

### 4. 📉 官網網頁價監控、歷史日期查價與 15 大低價區
- **9 大高頻海外訂閱監控（6 項官網即時抓取）**：涵蓋 ChatGPT Plus、Claude Pro（官網 3 檔實抓）、Google AI Pro、Spotify（18 區實抓）、YouTube Premium、Netflix 4K（16 區說明中心實抓）、iCloud+ 200GB（17 區 Apple 官方頁實抓）、Cursor（Plus/Premium/Super 實抓）、Obsidian Sync（年付/月付實抓）。
- **搜尋篩選、省錢比例與一鍵記帳**：支援依服務/地區/幣種即時搜尋、「已訂閱」篩選、相對基準區省 xx% 徽章、`實抓 / 參考` 資料來源標記、快捷歷史日期（7天前/30天前/90天前/史低日），點選任意地區報價即可一鍵帶入記帳頁面。
- **Cloudflare Worker + KV 每日快照**：自動抓取官網網頁版公開定價並每日定時存檔；支援在走勢圖拖動游標或開啟 **「歷史查價」** 日期選擇器，追溯**任意歷史日期**的價格。
- **15 大低價區同屏比價**：按即時匯率全部折算為主幣種，支援切換 `全部 / 常用區 / 低價區`，覆蓋 **菲律賓 (PHP)、土耳其 (TRY)、奈及利亞 (NGN)、印度 (INR)、阿根廷 (ARS)、烏克蘭 (UAH)、巴西 (BRL)、巴基斯坦 (PKR)、埃及 (EGP)、印尼 (IDR)、馬來西亞 (MYR)、泰國 (THB)、越南 (VND)、南非 (ZAR)、哥倫比亞 (COP)**，自動標記即時抓取與「最低區」。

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
- **原生本地精準提醒**：透過 Kotlin 呼叫系統 `AlarmManager` 與 `NotificationManager`，支援多提前天數本地推播提醒，無需背景常駐與雲端推播通道。
- **簡 / 繁 / En 全面適配與省心體驗**：支援應用內無縫切換 **简体中文 / 繁體中文 / English**；支援 **App 內自動更新推送**（啟動偵測 + 進度條串流下載 + SHA-256 校驗安裝）、**首次安裝歡迎引導**，以及 **`.json` 檔案匯出/選擇與一鍵貼上剪貼簿**（`v1.2.0` 亦修復深色模式、隱私全鏈路、日曆省電與誤觸確認等 7 項細節）。

---

## 📦 下載與校驗（v1.2.0）

- **CDN 直鏈高速下載（v1.2.0）**：[`Subly-v1.2.0.apk`](https://l4fu6yphqiyksnlg.public.blob.vercel-storage.com/Subly-v1.2.0.apk)
- **GitHub Releases 下載**：[`https://github.com/zzw8/Subly/releases/latest`](https://github.com/zzw8/Subly/releases/latest)
- **官方網站直下**：[`https://subly.abits.top/`](https://subly.abits.top/)
- **安裝包大小**：`59.31 MB`（`62,187,811` 位元組）
- **適用系統**：Android 7.0+（API 24+）
- **SHA-256 校驗碼**：
  ```text
  4858c3aafc92576c3b4a3bd5c99266677281f5f50d90336ffc8a3be73fdec278
  ```

> 提示：目前 APK 使用 Android Debug 憑證簽章，安裝前請核對上方 SHA-256 校驗碼。

---

## 📄 開源協議

本專案基於 [MIT License](./LICENSE) 開源。
