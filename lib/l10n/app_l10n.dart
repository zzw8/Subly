import 'package:flutter/material.dart';

import '../models/subscription.dart';

enum AppLanguage {
  system,
  zhHans,
  zhHant,
  en;

  static AppLanguage fromName(String? raw) {
    return AppLanguage.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => AppLanguage.zhHans,
    );
  }
}

class AppL10n {
  final AppLanguage lang;

  const AppL10n(this.lang);

  bool get isEn => lang == AppLanguage.en;
  bool get isHant => lang == AppLanguage.zhHant;
  bool get isHans => lang == AppLanguage.zhHans;

  static AppL10n of(BuildContext context) {
    final locale = Localizations.maybeLocaleOf(context);
    if (locale == null) return const AppL10n(AppLanguage.zhHans);
    if (locale.languageCode == 'en') return const AppL10n(AppLanguage.en);
    if (locale.languageCode == 'zh') {
      if (locale.scriptCode == 'Hant' ||
          const {'TW', 'HK', 'MO'}.contains(locale.countryCode)) {
        return const AppL10n(AppLanguage.zhHant);
      }
      return const AppL10n(AppLanguage.zhHans);
    }
    return const AppL10n(AppLanguage.en);
  }

  String t(String zhHans, String zhHant, String en) {
    switch (lang) {
      case AppLanguage.zhHant:
        return zhHant;
      case AppLanguage.en:
        return en;
      case AppLanguage.zhHans:
      case AppLanguage.system:
        return zhHans;
    }
  }

  String languageName(AppLanguage l) {
    switch (l) {
      case AppLanguage.system:
        return t('跟随系统', '跟隨系統', 'Follow System');
      case AppLanguage.zhHans:
        return '简体中文';
      case AppLanguage.zhHant:
        return '繁體中文';
      case AppLanguage.en:
        return 'English';
    }
  }

  String category(String key) {
    switch (key) {
      case '全部':
        return t('全部', '全部', 'All');
      case 'AI 工具':
        return t('AI 工具', 'AI 工具', 'AI Tools');
      case '音乐听歌':
        return t('音乐听歌', '音樂聽歌', 'Music');
      case '影音视频':
        return t('影音视频', '影音視頻', 'Video');
      case '效率办公':
        return t('效率办公', '效率辦公', 'Productivity');
      case '云端存储':
        return t('云端存储', '雲端儲存', 'Cloud');
      case '云盘存储':
        return t('云盘存储', '雲端硬碟', 'Cloud');
      case '生活购物':
        return t('生活购物', '生活購物', 'Lifestyle');
      case '购物生活':
        return t('购物生活', '購物生活', 'Lifestyle');
      case '游戏社交':
        return t('游戏社交', '遊戲社交', 'Gaming');
      case '游戏娱乐':
        return t('游戏娱乐', '遊戲娛樂', 'Gaming');
      case '阅读学习':
        return t('阅读学习', '閱讀學習', 'Reading');
      case '出行汽车':
        return t('出行汽车', '出行汽車', 'Mobility');
      case '其他':
        return t('其他', '其他', 'Other');
      default:
        return key;
    }
  }

  String cycle(BillingCycle c) {
    switch (c) {
      case BillingCycle.weekly:
        return t('每周', '每週', 'Weekly');
      case BillingCycle.monthly:
        return t('每月', '每月', 'Monthly');
      case BillingCycle.quarterly:
        return t('每季', '每季', 'Quarterly');
      case BillingCycle.semiAnnual:
        return t('每半年', '每半年', 'Half-yearly');
      case BillingCycle.yearly:
        return t('每年', '每年', 'Yearly');
      case BillingCycle.customDays:
        return t('自定义周期', '自訂週期', 'Custom');
      case BillingCycle.lifetime:
        return t('永久买断', '永久買斷', 'Lifetime');
    }
  }

  String shortCycle(BillingCycle c) {
    switch (c) {
      case BillingCycle.weekly:
        return t('周付', '週付', 'wk');
      case BillingCycle.monthly:
        return t('月付', '月付', 'mo');
      case BillingCycle.quarterly:
        return t('季付', '季付', 'qtr');
      case BillingCycle.semiAnnual:
        return t('半年付', '半年付', '6m');
      case BillingCycle.yearly:
        return t('年付', '年付', 'yr');
      case BillingCycle.customDays:
        return t('定制', '訂製', 'cust');
      case BillingCycle.lifetime:
        return t('买断', '買斷', 'once');
    }
  }

  String statusLabel(SubscriptionStatus s) {
    switch (s) {
      case SubscriptionStatus.active:
        return t('活跃订阅', '活躍訂閱', 'Active');
      case SubscriptionStatus.paused:
        return t('已暂停', '已暫停', 'Paused');
      case SubscriptionStatus.archived:
        return t('已归档', '已封存', 'Archived');
      case SubscriptionStatus.wishlist:
        return t('心愿清单', '願望清單', 'Wishlist');
    }
  }

  String currencyName(String code) {
    switch (code) {
      case 'CNY':
        return t('人民币', '人民幣', 'Chinese Yuan');
      case 'USD':
        return t('美元', '美元', 'US Dollar');
      case 'HKD':
        return t('港币', '港幣', 'Hong Kong Dollar');
      case 'JPY':
        return t('日元', '日圓', 'Japanese Yen');
      case 'EUR':
        return t('欧元', '歐元', 'Euro');
      case 'GBP':
        return t('英镑', '英鎊', 'British Pound');
      case 'TWD':
        return t('新台币', '新台幣', 'New Taiwan Dollar');
      case 'KRW':
        return t('韩元', '韓元', 'South Korean Won');
      case 'SGD':
        return t('新加坡元', '新加坡元', 'Singapore Dollar');
      case 'CAD':
        return t('加元', '加幣', 'Canadian Dollar');
      case 'AUD':
        return t('澳元', '澳幣', 'Australian Dollar');
      case 'TRY':
        return t('土耳其里拉', '土耳其里拉', 'Turkish Lira');
      case 'NGN':
        return t('尼日利亚奈拉', '奈及利亞奈拉', 'Nigerian Naira');
      case 'INR':
        return t('印度卢比', '印度盧比', 'Indian Rupee');
      case 'ARS':
        return t('阿根廷比索', '阿根廷披索', 'Argentine Peso');
      case 'UAH':
        return t('乌克兰格里夫纳', '烏克蘭格里夫納', 'Ukrainian Hryvnia');
      case 'BRL':
        return t('巴西雷亚尔', '巴西雷亞爾', 'Brazilian Real');
      case 'PKR':
        return t('巴基斯坦卢比', '巴基斯坦盧比', 'Pakistani Rupee');
      case 'PHP':
        return t('菲律宾比索', '菲律賓披索', 'Philippine Peso');
      case 'EGP':
        return t('埃及镑', '埃及鎊', 'Egyptian Pound');
      case 'IDR':
        return t('印尼盾', '印尼盾', 'Indonesian Rupiah');
      case 'MYR':
        return t('马来西亚林吉特', '馬來西亞令吉', 'Malaysian Ringgit');
      case 'THB':
        return t('泰铢', '泰銖', 'Thai Baht');
      case 'VND':
        return t('越南盾', '越南盾', 'Vietnamese Dong');
      case 'ZAR':
        return t('南非兰特', '南非蘭特', 'South African Rand');
      case 'COP':
        return t('哥伦比亚比索', '哥倫比亞披索', 'Colombian Peso');
      default:
        return code;
    }
  }

  String regionName(String region) {
    switch (region) {
      case '中国大陆':
        return t('中国大陆', '中國大陸', 'China Mainland');
      case '中国大陆大促':
        return t('中国大陆大促', '中國大陸大促', 'China Promo');
      case '香港':
        return t('香港', '香港', 'Hong Kong');
      case '美国':
        return t('美国', '美國', 'United States');
      case '日本':
        return t('日本', '日本', 'Japan');
      case '台湾':
        return t('台湾', '台灣', 'Taiwan');
      case '新加坡':
        return t('新加坡', '新加坡', 'Singapore');
      case '欧洲区':
        return t('欧洲区', '歐洲區', 'Europe');
      case '土耳其':
        return t('土耳其', '土耳其', 'Turkey');
      case '尼日利亚':
        return t('尼日利亚', '奈及利亞', 'Nigeria');
      case '印度':
        return t('印度', '印度', 'India');
      case '巴西':
        return t('巴西', '巴西', 'Brazil');
      case '乌克兰':
        return t('乌克兰', '烏克蘭', 'Ukraine');
      case '巴基斯坦':
        return t('巴基斯坦', '巴基斯坦', 'Pakistan');
      case '阿根廷':
        return t('阿根廷', '阿根廷', 'Argentina');
      case '菲律宾':
        return t('菲律宾', '菲律賓', 'Philippines');
      case '埃及':
        return t('埃及', '埃及', 'Egypt');
      case '印尼':
        return t('印尼', '印尼', 'Indonesia');
      case '马来西亚':
        return t('马来西亚', '馬來西亞', 'Malaysia');
      case '泰国':
        return t('泰国', '泰國', 'Thailand');
      case '越南':
        return t('越南', '越南', 'Vietnam');
      case '南非':
        return t('南非', '南非', 'South Africa');
      case '哥伦比亚':
        return t('哥伦比亚', '哥倫比亞', 'Colombia');
      case '官网网页版 (Standard)':
        return t('官网网页版 (Standard)', '官網網頁版 (Standard)', 'Web (Standard)');
      case '官网网页版 (Plus)':
        return t('官网网页版 (Plus)', '官網網頁版 (Plus)', 'Web (Plus)');
      case '美国 (月付)':
        return t('美国 (月付)', '美國 (月付)', 'US (Monthly)');
      case '美国 (年付折算)':
        return t('美国 (年付折算)', '美國 (年付折算)', 'US (Annual/mo)');
      case 'Max 月付 (官网)':
        return t('Max 月付 (官网)', 'Max 月付 (官網)', 'Max (Official Web)');
      case 'Sync 年付折算':
        return t('Sync 年付折算', 'Sync 年付折算', 'Sync (Annual/mo)');
      case 'Sync 按月付费':
        return t('Sync 按月付费', 'Sync 按月付費', 'Sync (Monthly)');
      case 'Plus (官网网页版)':
        return t('Plus (官网网页版)', 'Plus (官網網頁版)', 'Plus (Official Web)');
      case 'Pro (官网网页版)':
        return t('Pro (官网网页版)', 'Pro (官網網頁版)', 'Pro (Official Web)');
      case 'Premium (官网网页版)':
        return t('Premium (官网网页版)', 'Premium (官網網頁版)', 'Premium (Official Web)');
      case 'Super (官网网页版)':
        return t('Super (官网网页版)', 'Super (官網網頁版)', 'Super (Official Web)');
      case 'App Store 内购':
        return t('App Store 内购', 'App Store 內購', 'App Store IAP');
      case '官方原价':
        return t('官方原价', '官方原價', 'Official List');
      default:
        return region;
    }
  }

  String viewMode(String modeName) {
    switch (modeName) {
      case 'spiral3d':
        return t('3D 螺旋', '3D 螺旋', '3D Spiral');
      case 'flatDeck':
        return t('完整平铺', '完整平鋪', 'Deck');
      case 'compactList':
        return t('列表视图', '列表檢視', 'List');
      default:
        return modeName;
    }
  }

  String sortMode(String modeName) {
    switch (modeName) {
      case 'nextBilling':
        return t('按扣费日期', '按扣費日期', 'Next Billing');
      case 'amountDesc':
        return t('按月均金额', '按月均金額', 'Monthly Spend');
      case 'nameAsc':
        return t('按名称排序', '按名稱排序', 'Name');
      case 'customOrder':
        return t('自定义排序', '自訂排序', 'Custom');
      default:
        return modeName;
    }
  }

  static const _enMonths = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  String formatShortDate(DateTime d) {
    if (isEn) return '${_enMonths[d.month - 1]} ${d.day}';
    return '${d.month}月${d.day}日';
  }

  String formatFullDate(DateTime d) {
    if (isEn) return '${_enMonths[d.month - 1]} ${d.day}, ${d.year}';
    return '${d.year}年${d.month}月${d.day}日';
  }

  String formatMonthTitle(int year, int month) {
    if (isEn) return '${_enMonths[month - 1]} $year';
    return '$year年$month月';
  }

  String formatYearTitle(int year) {
    if (isEn) return '$year';
    return '$year年';
  }

  String daysLeft(int days) {
    if (days <= 0) return t('今天', '今天', 'Today');
    if (days == 1) return t('明天', '明天', 'Tomorrow');
    return isEn ? '${days}d' : '$days 天';
  }

  String daysAgoOrLeft(int days) {
    if (days < 0) {
      final abs = -days;
      return isEn ? '${abs}d ago' : '$abs 天前';
    }
    return daysLeft(days);
  }

  List<String> get weekdayHeaders {
    if (isEn) return const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    return const ['日', '一', '二', '三', '四', '五', '六'];
  }

  String weekdayLabel(DateTime d, DateTime today) {
    if (d.year == today.year && d.month == today.month && d.day == today.day) {
      return t('今天', '今天', 'Today');
    }
    if (isEn) {
      const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return names[d.weekday - 1];
    }
    const zh = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    const zhHant = ['週一', '週二', '週三', '週四', '週五', '週六', '週日'];
    return isHant ? zhHant[d.weekday - 1] : zh[d.weekday - 1];
  }

  String familyBadge(int mySeats, int totalSeats) => 'AA $mySeats/$totalSeats';

  String countdownBadge(Subscription sub, [DateTime? now]) {
    if (sub.billingCycle == BillingCycle.lifetime) {
      return t('买断', '買斷', 'Lifetime');
    }
    if (sub.status == SubscriptionStatus.paused) {
      return t('已暂停', '已暫停', 'Paused');
    }
    if (sub.status == SubscriptionStatus.archived) {
      return t('已归档', '已封存', 'Archived');
    }
    if (sub.status == SubscriptionStatus.wishlist) {
      return t('心愿单', '願望清單', 'Wishlist');
    }
    final d = sub.daysUntilNextBilling(now);
    if (d < 0) return isEn ? 'Overdue ${-d}d' : '已逾期 ${-d} 天';
    if (d == 0) return t('今天', '今天', 'Today');
    if (d == 1) return t('明天', '明天', 'Tomorrow');
    if (d == 2) return t('后天', '後天', '2d');
    return isEn ? '${d}d' : '$d 天';
  }

  String cycleSummary(Subscription sub) {
    if (sub.billingCycle == BillingCycle.lifetime) {
      final label = t('永久买断', '永久買斷', 'Lifetime');
      return sub.planName.isNotEmpty ? '${sub.planName} · $label' : label;
    }
    final cycleText = sub.billingCycle == BillingCycle.customDays
        ? (isEn ? 'Every ${sub.customCycleDays}d' : '每${sub.customCycleDays}天')
        : cycle(sub.billingCycle);
    return sub.planName.isNotEmpty ? '${sub.planName} · $cycleText' : cycleText;
  }
}
