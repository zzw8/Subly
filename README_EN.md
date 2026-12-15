<div align="center">

<img src="https://subly.abits.top/assets/banner.jpg" alt="Subly Banner" width="100%" />

<br />

<img src="https://subly.abits.top/assets/app-icon.png" alt="Subly Porcelain Liquid Glass Icon" width="96" height="96" />

# Subly · 订记

**Original Liquid Glass Android Subscription Manager · Price Watch 2.0 (18 Services × 26 Countries) · Renewal Dynamic Island · Family AA · Native Widgets**

[简体中文](./README.md) · [繁體中文](./README_ZH_HANT.md) · **English**

<p>
  <img src="https://img.shields.io/badge/Original-100%25_Independent_Work-0A84FF?style=for-the-badge" alt="100% Original" />
  <img src="https://img.shields.io/badge/Android-7.0%2B_(API_24%2B)-16A34A?style=for-the-badge&logo=android&logoColor=white" alt="Android 7.0+" />
  <img src="https://img.shields.io/badge/Release-v1.3.0-10B981?style=for-the-badge" alt="v1.3.0" />
  <img src="https://img.shields.io/badge/Price-Free_Forever-F59E0B?style=for-the-badge" alt="Free Forever" />
  <img src="https://img.shields.io/badge/Languages-简体_%7C_繁體_%7C_EN-06B6D4?style=for-the-badge" alt="Trilingual" />
</p>

**[🌐 Official Website & Interactive Demo](https://subly.abits.top/)　·　[📦 GitHub Releases (`v1.3.0`)](https://github.com/zzw8/Subly/releases/latest)　·　[⬇️ Direct Website Download](https://subly.abits.top/#release)**

</div>

---

## ©️ Originality & Authorship

**Subly (订记)** is 100% originally designed and independently engineered by **[@zzw8](https://github.com/zzw8)** and released under the [MIT License](./LICENSE):

- **Original Client Architecture (Flutter + Native Kotlin)**: Built from scratch with a local `SQLite` persistence engine, month-end date-clamping billing calculator, prepaid wallet ledger, and native Kotlin bridges (`MethodChannel`, `AlarmManager`, `NotificationManager`, and `AppWidgetProvider`).
- **Original Porcelain Liquid Glass UI & Artwork**: Bespoke porcelain light Liquid Glass app icon, metallic micro-engraved card surfaces, 3D spiral deck physics, tactile haptics, and light/dark adaptive home-screen widget layouts.
- **Original Price Watch & FX Backend**: Independently authored Cloudflare Worker + KV daily price snapshot pipeline, live official web price scrapers, and dual-source ECB + Open ER-API FX aggregator (also serving the [official website](https://subly.abits.top/)).
- **Zero-Telemetry Pledge**: Zero closed-source ad SDKs, zero analytics trackers, zero login walls, and strictly local-first subscription data.

---

## 📱 Screenshots

<table>
  <tr>
    <td align="center" width="25%">
      <img src="https://subly.abits.top/assets/screens/wallet-3d.png" alt="3D Spiral Liquid Glass Wallet" width="210" /><br />
      <sub><b>3D Spiral Wallet & List View</b><br/>Monthly avg, Family AA split & days left on every card</sub>
    </td>
    <td align="center" width="25%">
      <img src="https://subly.abits.top/assets/screens/calendar-year.png" alt="Live Countdown & Year Calendar" width="210" /><br />
      <sub><b>Second-Accurate Countdown</b><br/>Annual heatmap & upcoming daily billing calendar</sub>
    </td>
    <td align="center" width="25%">
      <img src="https://subly.abits.top/assets/screens/add-subscription.png" alt="58+ Presets & Family Group AA" width="210" /><br />
      <sub><b>58+ Presets & Family AA</b><br/>Smart detection for official Family/Team seat splitting</sub>
    </td>
    <td align="center" width="25%">
      <img src="https://subly.abits.top/assets/screens/settings-pro-free.png" alt="Trilingual Settings & Home Widgets" width="210" /><br />
      <sub><b>3 Languages & 26 Live FX Rates</b><br/>All Pro capabilities free forever, zero ads</sub>
    </td>
  </tr>
</table>

---

## ⚙️ Detailed Feature Specifications (`v1.3.0`)

### 1. 🪪 3D Liquid Glass Wallet & 60+ Brand Presets
- **Three Switchable Views**: **3D Spiral Deck**, **Flat Cards**, and **Compact List**, paired with tactile press feedback.
- **60+ Global & Regional Presets**: Ready-to-pick vector icons and custom card skins for ChatGPT Plus / **ChatGPT Go ($8)** / **ChatGPT Business ($25/seat, 2+ seats)**, Claude, Google AI, Spotify, Netflix, YouTube, iCloud+, Apple Music, Cursor, QQ Music, NetEase Cloud Music, Bilibili, 88VIP, JD PLUS, Baidu Netdisk, plus full custom card creation.
- **6 Billing Cycles & Auto-Renewal Roll-Forward**: Weekly, Monthly, Quarterly, Semi-Annual, Yearly, and Lifetime plans; active auto-renewing plans automatically advance to the next billing cycle upon renewal completion and log wallet deductions cleanly with end-of-month clamping.
- **Privacy Mask & 1-Tap Bill Share Card**: Blur sensitive names and amounts everywhere, or generate **3× HD Subscription Bill Cards** (Light Glass / Obsidian Gold, with Privacy Mask toggle) to save or share directly.

### 2. 📊 Spend Overview, Analytics & Monthly Budget
- **Paid / Pending / Estimated Totals**: Track recorded charges versus upcoming scheduled renewals against your configurable monthly budget bar.
- **12-Month Renewal Forecast**: Stacked bar chart projecting actual renewal peaks (including annual-plan months).
- **Category Donut & Spend Ranking**: Spot duplicate subscriptions inside overlapping categories (such as multiple AI tools) at a glance.
- **7-Day Upcoming Schedule**: Pick any day in the next week and record a bill in one tap.

### 3. ⏳ Second-Accurate Countdown & Full-Year Calendar
- **Live Next-Charge Timer**: Real-time `Xd HH:MM:SS` countdown with cycle progress bar.
- **Month & Annual Heatmap Views**: Inspect monthly charge density across all 12 months, plus per-subscription YTD total and months subscribed.

### 4. 📉 Price Watch 2.0: 18 Services × All 26 Countries
- **18 Monitored Global Services**: Covers ChatGPT (Plus / Go / Business), Claude Pro/Max, Spotify (24 regions live), Apple Music (21 regions live), Netflix 4K (25 regions live), iCloud+ 200GB (24 regions live), YouTube Premium, Disney+, Google AI Pro, Microsoft 365, Cursor, GitHub Copilot, Obsidian, 1Password, Notion, and Dropbox.
- **26-Country Filter, Family Per-Seat AA & Per-Region History Curves**: Browse all 26 supported countries in one horizontal filter bar, toggle **Individual vs. Family per-seat AA**, switch between **Native vs. Primary Currency** charts, and inspect per-country historical price curves and date lookups.
- **Sharded Cloudflare Worker + KV Snapshots**: Scrapes official web pages across 3 subrequest-safe batches and archives per-region historical snapshots cleanly.
- **All 26 Official FX Rates**: Compare `All / Common / Low-Price` regions converted into your primary currency with `% Saved` and cheapest-region badges.

### 5. 🌍 26 Official Live FX Rates
- Powered by **European Central Bank (`Frankfurter`)** + **`Open ER-API`** dual authoritative feeds (`Cloudflare Worker` primary + `subly.abits.top` fallback), covering **11 major currencies + 15 low-price currencies** with timestamped sync status, offline defaults, and manual override support.

### 6. 👨‍👩‍👧‍👦 Smart Family Group AA Seat Splitting
- **Per-Service Family Awareness**: Automatically detects services with official Family/Team tiers (Spotify Family, iCloud+, YouTube, Netflix, Google AI, 1Password, etc.) and expands AA seat splitting (`my seats / total seats`); solo-only apps default cleanly to full solo billing with a collapsible manual toggle.
- **Unified Accounting**: All monthly/daily totals, budgets, analytics charts, prepaid deductions, and home widgets reflect your exact effective AA share.

### 7. 🧩 3 Native Android Liquid Glass Home-Screen Widgets
- **Zero-Bloat Native Kotlin `AppWidgetProvider`**: Adaptive Light Porcelain & Dark Obsidian glass layouts with automatic Flutter sync:
  1. **2×2 Compact Monthly Card**: Monthly/AA total, active count, privacy-mask aware.
  2. **4×2 Upcoming Renewals List**: Next scheduled charges with AA tags and due dates.
  3. **4×1 Next-Due Capsule Strip**: Sleek countdown strip showing days left and bill amount.
- Preview all 3 sizes inside **Settings → Home Widgets** and pin directly to your Android launcher in one tap (`v1.1.1` fixes `RemoteViews` inflation compatibility across launchers using `<FrameLayout>` containers and lightweight PNG icons).

### 8. 💳 Prepaid Wallets, Local Reminders & Trilingual UI
- **Multi-Prepaid Wallets**: Manage gift cards and virtual cards with custom leather/glass covers and automatic balance deductions.
- **Renewal-Day Android Dynamic Island & Local Alerts**: Native `AlarmManager` + Android 16 Promoted Ongoing (`Live Updates`) renders a **Dynamic Island multi-app capsule showing every due subscription's icon on renewal day**, scaling icon sizes proportionally when multiple renewals land on the same day (with a 1-tap preview in Settings); also removes stray empty `()` from launcher widget labels.
- **Data-Safe Upgrade Protection & Trilingual UI**: Guards local SQLite user data against accidental overwrite across upgrades and writes automatic safety snapshots prior to in-app APK updates; full `简体中文` / `繁體中文` / `English` UI, streamed in-app updates with SHA-256 verification, and portable JSON backup.

---

## 📦 Download & Verification (`v1.3.0`)

- **Direct CDN Download (`v1.3.0`)**: [`Subly-v1.3.0.apk`](https://l4fu6yphqiyksnlg.public.blob.vercel-storage.com/Subly-v1.3.0.apk)
- **GitHub Releases**: [`https://github.com/zzw8/Subly/releases/latest`](https://github.com/zzw8/Subly/releases/latest)
- **Official Website**: [`https://subly.abits.top/`](https://subly.abits.top/)
- **APK Size**: `59.53 MB` (`62,417,207 bytes`)
- **Minimum Android**: Android 7.0+ (`API 24+`)
- **SHA-256 Checksum**:
  ```text
  209a075f57c05be9edf9e6f6aa9aeec76baebb0998d7115f9b64c77d09f464e9
  ```

> Note: Signed with the Android Debug key; please verify the SHA-256 digest above prior to installation.

---

## 📄 License

Released under the [MIT License](./LICENSE).
