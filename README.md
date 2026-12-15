<div align="center">

<img src="https://subly.abits.top/assets/banner.jpg" alt="订记 Subly Banner" width="100%" />

<br />

<img src="https://subly.abits.top/assets/app-icon.png" alt="订记 Subly 浅色液态玻璃图标" width="96" height="96" />

# 订记 Subly

**原创 Android 液态玻璃订阅管家 · 18 款服务 × 26 国价格监控 2.0 · 续费灵动岛胶囊 · 家庭组 AA · 桌面小组件**

**简体中文** · [繁體中文](./README_ZH_HANT.md) · [English](./README_EN.md)

<p>
  <img src="https://img.shields.io/badge/Original-100%25_原创独立开发-0A84FF?style=for-the-badge" alt="100% Original" />
  <img src="https://img.shields.io/badge/Android-7.0%2B_(API_24%2B)-16A34A?style=for-the-badge&logo=android&logoColor=white" alt="Android 7.0+" />
  <img src="https://img.shields.io/badge/Release-v1.3.1-10B981?style=for-the-badge" alt="v1.3.1" />
  <img src="https://img.shields.io/badge/Price-¥0_永久免费-F59E0B?style=for-the-badge" alt="Free Forever" />
  <img src="https://img.shields.io/badge/Languages-简体_%7C_繁體_%7C_EN-06B6D4?style=for-the-badge" alt="Trilingual" />
</p>

**[🌐 官方网站 & 在线交互体验](https://subly.abits.top/)　·　[📦 GitHub Releases 下载 (`v1.3.1`)](https://github.com/zzw8/Subly/releases/latest)　·　[⬇️ 官网直链下载](https://subly.abits.top/#release)**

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

## ⚙️ 具体功能清单（v1.3.1）

### 1. 🪪 3D 液态玻璃卡包与 60+ 服务模板
- **三种视图自由切换**：支持 **3D 螺旋卡包**、**完整平铺**、**紧凑列表视图**，伴随跟手触压缩放与细腻震动反馈。
- **60+ 国内外热门服务预设**：内置 ChatGPT Plus / **ChatGPT Go ($8)** / **ChatGPT Business ($25/席·2人起)**、Claude、Google AI、Spotify、Netflix、YouTube、iCloud+、Apple Music、Cursor、QQ 音乐、网易云音乐、哔哩哔哩、88VIP、京东 PLUS、百度网盘等精细矢量图标与配色皮肤，并支持完全自定义卡片。
- **6 种计费周期与到期自动滚动续费**：支持 **按周 / 按月 / 按季 / 半年 / 按年 / 终身买断**；到期自动续费时自动推进至下个计费周期并完成入账扣款（同时修复月末日期钳位）。
- **一键隐私遮挡与账单卡片分享**：支持全链路隐私遮罩，以及一键生成 **3× 超清「订阅账单卡片」** PNG（液态浅白/曜石黑金 + 隐私脱敏模式）。

### 2. 📊 支出概览、多维统计与预算看板
- **本月 / 本年预算与进度条**：实时区分 **已记账**、**待记账** 与 **预计总支出**，超支自动变色预警。
- **未来 12 个月扣费预测柱状图**：按真实扣费日预测全年各月支出高峰（含年付集中月份）。
- **分类占比环形图与排行**：自动排查 AI 工具、影音娱乐等同类重复订阅，定位高花费主力项目。
- **未来 7 天付款日程**：支持首页直接点选日期并一键「记一笔」完成入账。

### 3. ⏳ 秒级续费倒计时与全景年历
- **实时倒计时卡片**：下一笔扣费倒计时精确到秒（`天 时:分:秒`），配合周期进度条直观掌握距下次扣款的时间比例。
- **月历 / 年历双视图**：年历热力图一览全年 12 个月账单分布；点选具体某天可查看当期金额、今年累计实付及首次订阅至今的连续时长。

### 4. 📉 价格监控 2.1：CF 官网直抓为主 + 10 站容灾补全
- **18 款全球热门服务监控**：涵盖 ChatGPT（Plus / Go / Business）、Claude Pro/Max、Spotify、Apple Music、Netflix 4K、iCloud+、YouTube Premium、Disney+、Google AI Pro、Microsoft 365、Cursor、GitHub Copilot、Obsidian、1Password、Notion、Dropbox。
- **CF Worker 官网直抓为主 + 10 站容灾单源切换**：内置 10 个第三方价格监测池（AI价网 `aiprice.club`、Geopriced、Subscription Land、Subpricing、Evendeals、Converterhub、Subsaver、Global App Store Price Index、PlanTrack、YouFundCEO），每个服务按容灾优先级仅启用 1 个有效辅助源补全官网直抓盲区，底部精简单行标注来源，页面更清爽。
- **优雅 ISO 货币排版、26 国筛选、家庭人均与分地区走势**：小众/低价区货币自动切换 `TRY 899` / `PHP 1,450` / `INR 2,099` 对齐排版（自动省去整数 `.00`），支持 `实抓 · 参考` 计数、个人/家庭人均切换、原币/折合主币双视角与分地区历史查价。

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
- **原生顶部悬浮灵动岛胶囊 & 清爽通知提醒**：支持在续费当天弹出真正贴合顶部挖孔的纯黑悬浮灵动岛胶囊（所有待续费应用图标自适应缩小排布，轻点平滑展开液态玻璃卡片），配合 Android 16 Promoted Ongoing 原生清爽通知；同时修复部分启动器桌面小组件空括号 `()` 问题。
- **国内极速更新（arm64 瘦身 + 4 线程断点续传 + 自动删包）**：App 内更新按 CPU 架构自动拉取 `21.44 MB` 的 `arm64-v8a` 轻量包，支持 4 路镜像测速择优、4 线程 HTTP `Range` 分片下载、SHA-256 严格校验以及更新重启后自动清理旧安装包缓存；并保留防更新覆盖本地 SQLite 安全快照护栏。

---

## 📦 下载与校验（v1.3.1）

- **轻量版推荐（arm64-v8a，体积减少 64%）**：[`Subly-v1.3.1-arm64.apk`](https://l4fu6yphqiyksnlg.public.blob.vercel-storage.com/Subly-v1.3.1-arm64.apk)（`21.44 MB` / `22,482,209` 字节）
- **全架构通用版（Universal）**：[`Subly-v1.3.1.apk`](https://l4fu6yphqiyksnlg.public.blob.vercel-storage.com/Subly-v1.3.1.apk)（`59.54 MB` / `62,433,631` 字节）
- **GitHub Releases**：[`https://github.com/zzw8/Subly/releases/latest`](https://github.com/zzw8/Subly/releases/latest)
- **官方网站直下**：[`https://subly.abits.top/`](https://subly.abits.top/)
- **适用系统**：Android 7.0+（API 24+）
- **SHA-256 校验码**：
  ```text
  arm64-v8a : c653fab979fba693e73b3a169ef56614c82f9e9f36a0b1ea616a80b130295075
  universal : bf954bc16c2c24bd49bc6b9bdfe4d8b62e6c7e20cce2cc86e01989c6f920d3b6
  ```

> 提示：当前 APK 使用 Android Debug 证书签名，安装前请核对上方 SHA-256 校验码。

---

## 📄 开源协议

本项目基于 [MIT License](./LICENSE) 开源。
