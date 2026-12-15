<div align="center">

<img src="https://subly.abits.top/assets/banner.jpg" alt="订记 Subly Banner" width="100%" />

<br />

<img src="https://subly.abits.top/assets/app-icon.png" alt="订记 Subly 浅色液态玻璃图标" width="96" height="96" />

# 订记 Subly

**原创 Android 液态玻璃订阅管家 · 26 国官方汇率 · 15 大低价区查价 · 家庭组 AA · 原生桌面小组件**

**简体中文** · [繁體中文](./README_ZH_HANT.md) · [English](./README_EN.md)

<p>
  <img src="https://img.shields.io/badge/Original-100%25_原创独立开发-0A84FF?style=for-the-badge" alt="100% Original" />
  <img src="https://img.shields.io/badge/Android-7.0%2B_(API_24%2B)-16A34A?style=for-the-badge&logo=android&logoColor=white" alt="Android 7.0+" />
  <img src="https://img.shields.io/badge/Release-v1.2.0-10B981?style=for-the-badge" alt="v1.2.0" />
  <img src="https://img.shields.io/badge/Price-¥0_永久免费-F59E0B?style=for-the-badge" alt="Free Forever" />
  <img src="https://img.shields.io/badge/Languages-简体_%7C_繁體_%7C_EN-06B6D4?style=for-the-badge" alt="Trilingual" />
</p>

**[🌐 官方网站 & 在线交互体验](https://subly.abits.top/)　·　[📦 GitHub Releases 下载 (`v1.2.0`)](https://github.com/zzw8/Subly/releases/latest)　·　[⬇️ 官网直链下载](https://subly.abits.top/#release)**

</div>

---

## ©️ 原创性声明（Originality & Authorship）

**订记 Subly** 由作者 **[@zzw8](https://github.com/zzw8)** 完全原创独立设计与开发，所有应用界面、图标视觉、底层数据结构及后端接口均为自主实现，基于 [MIT License](./LICENSE) 开源分享：

- **原创客户端架构（Flutter + 原生 Kotlin）**：完整自主编写的本地 `SQLite` 数据库引擎、订阅周期与月末日期钳位算法、预存钱包余额联动系统，以及基于 Android `MethodChannel` 与 `AlarmManager` / `NotificationManager` / `AppWidgetProvider` 的原生桥接层。
- **原创视觉与交互体系**：原创浅色瓷釉液态玻璃（Porcelain Liquid Glass）App 图标、实体卡面光影与金属蚀刻纹路、3D 螺旋翻卡动画、触压反馈以及自动适配浅/深色系统的 3 款原生桌面小组件布局。
- **原创价格监控与汇率后端**：自主设计并维护的 Cloudflare Worker + KV 每日价格快照管道、多区官网网页报价抓取解析器，以及欧洲央行 ECB + Open ER-API 双源实时汇率汇总服务（同步内置于 [官网](https://subly.abits.top/)）。
- **纯净零侵入承诺**：不集成任何商业闭源广告 SDK 或行为分析埋点，不收集任何个人订阅账单隐私。

---

## 📱 真机界面预览

<table>
  <tr>
    <td align="center" width="25%">
      <img src="https://subly.abits.top/assets/screens/wallet-3d.png" alt="3D 螺旋液态玻璃卡包" width="210" /><br />
      <sub><b>3D 螺旋卡包与列表视图</b><br/>金额、AA 分摊与剩余天数一目了然</sub>
    </td>
    <td align="center" width="25%">
      <img src="https://subly.abits.top/assets/screens/calendar-year.png" alt="实时倒计时与年历视图" width="210" /><br />
      <sub><b>秒级续费倒计时与年历</b><br/>月度与年度账单峰值分布清晰呈现</sub>
    </td>
    <td align="center" width="25%">
      <img src="https://subly.abits.top/assets/screens/add-subscription.png" alt="热门模板建卡与家庭 AA" width="210" /><br />
      <sub><b>58+ 服务模板与家庭 AA</b><br/>智能识别官方家庭方案按席位分摊</sub>
    </td>
    <td align="center" width="25%">
      <img src="https://subly.abits.top/assets/screens/settings-pro-free.png" alt="设置与桌面小组件、三语切换" width="210" /><br />
      <sub><b>三语切换与 26 国实时汇率</b><br/>Pro 全能力永久免费，无广告零追踪</sub>
    </td>
  </tr>
</table>

---

## ⚙️ 具体功能清单（v1.2.0）

### 1. 🪪 3D 液态玻璃卡包与 58+ 服务模板
- **三种视图自由切换**：支持 **3D 螺旋卡包**、**完整平铺**、**紧凑列表视图**，伴随跟手触压缩放与细腻震动反馈。
- **58+ 国内外热门服务预设**：内置 ChatGPT、Claude、Google AI、Spotify、Netflix、YouTube、iCloud+、Apple Music、Cursor、QQ 音乐、网易云音乐、哔哩哔哩、88VIP、京东 PLUS、百度网盘等精细矢量图标与配色皮肤，并支持完全自定义卡片。
- **6 种计费周期与月末钳位**：支持 **按周 / 按月 / 按季 / 半年 / 按年 / 终身买断**，切换周期或更改首次订阅日自动推算下次扣费日并处理 2 月 28/29 日及大小月扣费日钳位，精准计算月均与日均成本。
- **一键隐私遮挡与账单卡片分享**：支持全链路隐私遮罩，以及在统计/概览页一键生成 **3× 超清「订阅账单卡片」** PNG（液态浅白/曜石黑金 + 隐私脱敏模式），直存系统相册或分享。

### 2. 📊 支出概览、多维统计与预算看板
- **本月 / 本年预算与进度条**：实时区分 **已记账**、**待记账** 与 **预计总支出**，超支自动变色预警。
- **未来 12 个月扣费预测柱状图**：按真实扣费日预测全年各月支出高峰（含年付集中月份）。
- **分类占比环形图与排行**：自动排查 AI 工具、影音娱乐等同类重复订阅，定位高花费主力项目。
- **未来 7 天付款日程**：支持首页直接点选日期并一键「记一笔」完成入账。

### 3. ⏳ 秒级续费倒计时与全景年历
- **实时倒计时卡片**：下一笔扣费倒计时精确到秒（`天 时:分:秒`），配合周期进度条直观掌握距下次扣款的时间比例。
- **月历 / 年历双视图**：年历热力图一览全年 12 个月账单分布；点选具体某天可查看当期金额、今年累计实付及首次订阅至今的连续时长。

### 4. 📉 官网网页价监控、历史日期查价与 15 大低价区
- **9 大高频海外订阅监控（6 项官网实时抓取）**：覆盖 ChatGPT Plus、Claude Pro（官网 3 档实抓）、Google AI Pro、Spotify（18 区实抓）、YouTube Premium、Netflix 4K（16 区帮助中心实抓）、iCloud+ 200GB（17 区 Apple 官方页实抓）、Cursor（Plus/Premium/Super 实抓）、Obsidian Sync（年付/月付实抓）。
- **搜索筛选、省钱比例与一键记账**：支持按服务/地区/币种即时搜索、「已订阅」筛选、相比标准区的省 xx% 徽章、`实抓 / 参考` 来源标识、快捷历史日期芯片（7天前/30天前/90天前/史低日），点击任意地区报价即可一键带入记账页面。
- **Cloudflare Worker + KV 每日快照**：自动抓取官网网页版公开定价并每日定时存档；支持在走势图拖动光标或打开 **「历史查价」** 日期选择器，追溯**任意历史日期**的价格。
- **15 大低价区同屏比价**：按实时汇率全部折算为主币种，支持切换 `全部 / 常用区 / 低价区`，覆盖 **菲律宾 (PHP)、土耳其 (TRY)、尼日利亚 (NGN)、印度 (INR)、阿根廷 (ARS)、乌克兰 (UAH)、巴西 (BRL)、巴基斯坦 (PKR)、埃及 (EGP)、印尼 (IDR)、马来西亚 (MYR)、泰国 (THB)、越南 (VND)、南非 (ZAR)、哥伦比亚 (COP)**，自动高亮实时抓取标识与「最低区」。

### 5. 🌍 26 国官方实时汇率引擎
- 接入 **欧洲央行 ECB (Frankfurter)** 与 **Open ER-API** 双重权威接口（经 `Cloudflare Worker` 主源 + `subly.abits.top` 备源），支持 **11 个常用货币 + 15 个低价区货币**共 **26 种货币**自动联网校准，并提供离线兜底汇率与自定义微调弹窗。

### 6. 👨‍👩‍👧‍👦 智能家庭组拼车 AA 分摊
- **按应用精准识别**：自动判断应用是否提供官方家庭/团队方案（如 Spotify Family、iCloud+、YouTube、Netflix、Google AI、1Password 等），自动展开 AA 席位分摊面板（如 `共 6 席 / 自占 1 席`）；对仅单人版的服务（如 QQ 音乐、网易云、哔哩哔哩、Cursor 等）默认保持单人全额记账，并将手动拼车开关折叠收起不干扰视觉。
- **全链路口径联动**：月均支出、支出概览、统计榜单、预存钱包自动扣款与桌面小组件均按你的 **AA 实付分摊金额** 计算。

### 7. 🧩 3 款原生安卓液态玻璃桌面小组件
- **零额外依赖纯原生实现**：采用 Kotlin `AppWidgetProvider` + XML 液态玻璃圆角渐变背景，自动适配系统 **浅色纯净 / 深色曜石** 主题：
  1. **2×2 紧凑月均卡片**：月均/AA 总支出、活跃数量、隐私遮罩自动同步。
  2. **4×2 即将续费清单**：展示未来待扣款队列、AA 标记与对应日期。
  3. **4×1 倒计时胶囊条**：锁屏外主屏横条直观显示下一笔扣费倒计时与金额。
- 支持在 App 内 **设置 → 安卓桌面小组件** 实时预览样式并一键固定（Pin）到系统桌面（`v1.1.1` 已使用纯 `FrameLayout` + 轻量 PNG 重构小组件，彻底修复部分机型“载入窗口时出现问题”）。

### 8. 💳 多预存钱包、本地闹钟提醒与全量三语
- **多预存钱包**：管理礼品卡、外币虚拟卡及各类储值账户，支持多套精选钱包封面皮肤，关联订阅扣款时自动更新可用余额。
- **原生本地精准提醒**：通过 Kotlin 调用系统 `AlarmManager` 与 `NotificationManager`，支持多提前天数本地推送提醒，不依赖后台常驻与云端消息通道。
- **简 / 繁 / En 全面适配与省心体验**：支持应用内无缝切换 **简体中文 / 繁體中文 / English**；支持 **应用内自动更新推送**（后台检测 + 带进度条流式下载 + SHA-256 校验安装）、**首次打开欢迎引导**、以及 **`.json` 文件导入导出与一键剪贴板恢复**（`v1.2.0` 已完善深色模式、隐私全链路、日历省电与误触确认等 7 项细节）。

---

## 📦 下载与校验（v1.2.0）

- **CDN 直链极速下载（v1.2.0）**：[`Subly-v1.2.0.apk`](https://l4fu6yphqiyksnlg.public.blob.vercel-storage.com/Subly-v1.2.0.apk)
- **GitHub Releases**：[`https://github.com/zzw8/Subly/releases/latest`](https://github.com/zzw8/Subly/releases/latest)
- **官方网站直下**：[`https://subly.abits.top/`](https://subly.abits.top/)
- **安装包大小**：`59.31 MB`（`62,187,811` 字节）
- **适用系统**：Android 7.0+（API 24+）
- **SHA-256 校验码**：
  ```text
  4858c3aafc92576c3b4a3bd5c99266677281f5f50d90336ffc8a3be73fdec278
  ```

> 提示：当前 APK 使用 Android Debug 证书签名，安装前请核对上方 SHA-256 校验码。

---

## 📄 开源协议

本项目基于 [MIT License](./LICENSE) 开源。
