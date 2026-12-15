import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:cardnest/data/brand_presets.dart';
import 'package:cardnest/data/price_watch_data.dart';
import 'package:cardnest/data/sample_data.dart';
import 'package:cardnest/l10n/app_l10n.dart';
import 'package:cardnest/main.dart';
import 'package:cardnest/models/payment_record.dart';
import 'package:cardnest/models/subscription.dart';
import 'package:cardnest/models/wallet.dart';
import 'package:cardnest/providers/app_store.dart';
import 'package:cardnest/screens/add_edit_subscription_screen.dart';
import 'package:cardnest/screens/price_monitor_screen.dart';
import 'package:cardnest/services/currency_service.dart';
import 'package:cardnest/services/database_helper.dart';
import 'package:cardnest/services/home_widget_service.dart';
import 'package:cardnest/services/notification_service.dart';
import 'package:cardnest/services/update_service.dart';
import 'package:cardnest/widgets/bill_share_sheet.dart';
import 'package:cardnest/widgets/spiral_card_view.dart';
import 'package:cardnest/widgets/subscription_card_deck.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Subscription financial & Family AA calculations', () {
    final rates = CurrencyService.defaultRatesMap();

    test('monthly and daily equivalents for weekly/monthly/yearly/lifetime', () {
      final now = DateTime(2026, 9, 15);
      final weekly = Subscription(
        id: 'w',
        name: 'Weekly',
        amount: 10,
        currency: 'CNY',
        billingCycle: BillingCycle.weekly,
        startDate: now,
        nextBillingDate: now.add(const Duration(days: 7)),
      );
      expect(weekly.monthlyEquivalentIn('CNY', rates), closeTo(43.333, 0.01));

      final yearly = Subscription(
        id: 'y',
        name: 'Yearly',
        amount: 120,
        currency: 'CNY',
        billingCycle: BillingCycle.yearly,
        startDate: now,
        nextBillingDate: DateTime(2027, 9, 15),
      );
      expect(yearly.monthlyEquivalentIn('CNY', rates), closeTo(10.0, 0.001));

      final lifetime = Subscription(
        id: 'l',
        name: 'Lifetime',
        amount: 100,
        currency: 'CNY',
        billingCycle: BillingCycle.lifetime,
        startDate: DateTime(2026, 9, 5),
        nextBillingDate: DateTime(2026, 9, 5),
      );
      expect(lifetime.monthlyEquivalentIn('CNY', rates), 0.0);
      expect(lifetime.dailyEquivalentIn('CNY', rates, now: now), closeTo(10.0, 0.01));
    });

    test('end-of-month clamping when advancing billing date', () {
      final sub = Subscription(
        id: 'm',
        name: 'EndOfMonth',
        amount: 30,
        currency: 'CNY',
        billingCycle: BillingCycle.monthly,
        startDate: DateTime(2026, 1, 31),
        nextBillingDate: DateTime(2026, 1, 31),
      );
      final feb = sub.nextCycleDate();
      expect(feb.year, 2026);
      expect(feb.month, 2);
      expect(feb.day, 28);
    });

    test('yearly subscription only appears in renewal month', () {
      final sub = Subscription(
        id: 'y2',
        name: '1Password',
        amount: 255.47,
        currency: 'CNY',
        billingCycle: BillingCycle.yearly,
        startDate: DateTime(2025, 6, 1),
        nextBillingDate: DateTime(2026, 6, 1),
      );
      expect(sub.billingDatesInMonth(2026, 5), isEmpty);
      expect(sub.billingDatesInMonth(2026, 6).length, 1);
      expect(sub.billingDatesInMonth(2026, 6).first.day, 1);
    });

    test('BrandPresets family support is selective and accurate', () {
      expect(BrandPresets.supportsFamilyKey('spotify'), true);
      expect(BrandPresets.supportsFamilyKey('icloud'), true);
      expect(BrandPresets.supportsFamilyKey('netflix'), true);
      expect(BrandPresets.supportsFamilyKey('qq_music'), false);
      expect(BrandPresets.supportsFamilyKey('jd_plus'), false);
      expect(BrandPresets.supportsFamilyKey('cursor'), false);
    });

    test('Family AA effectiveAmount, monthlyEquivalentIn, fullAmountIn & SQLite map roundtrip', () {
      final now = DateTime(2026, 12, 14);
      final familySub = Subscription(
        id: 'fam_1',
        name: 'Spotify Family',
        brandKey: 'spotify',
        amount: 120.0,
        currency: 'CNY',
        billingCycle: BillingCycle.monthly,
        startDate: now,
        nextBillingDate: now.add(const Duration(days: 15)),
        isFamilyShare: true,
        familyTotalSeats: 6,
        familyMySeats: 1,
        familyMembers: const ['我', '小明', '小红'],
      );
      expect(familySub.hasActiveFamilySplit, true);
      expect(familySub.effectiveAmount, closeTo(20.0, 0.001));
      expect(familySub.amountIn('CNY', rates), closeTo(20.0, 0.001));
      expect(familySub.fullAmountIn('CNY', rates), closeTo(120.0, 0.001));
      expect(familySub.monthlyEquivalentIn('CNY', rates), closeTo(20.0, 0.001));

      final roundtrip = Subscription.fromMap(familySub.toMap());
      expect(roundtrip.isFamilyShare, true);
      expect(roundtrip.familyTotalSeats, 6);
      expect(roundtrip.familyMySeats, 1);
      expect(roundtrip.familyMembers, ['我', '小明', '小红']);

      // Legacy map without family columns must decode safely
      final legacyMap = familySub.toMap()
        ..remove('is_family_share')
        ..remove('family_total_seats')
        ..remove('family_my_seats')
        ..remove('family_members_json');
      final legacy = Subscription.fromMap(legacyMap);
      expect(legacy.isFamilyShare, false);
      expect(legacy.effectiveAmount, closeTo(120.0, 0.001));
    });
  });

  test('ISO prices trim only whole amounts when requested', () {
    String price(double amount, String code) =>
        CurrencyService.format(amount, code, trimZeroDecimals: true);
    expect(price(899, 'TRY'), 'TRY 899');
    expect(price(1450, 'PHP'), 'PHP 1,450');
    expect(price(2099, 'INR'), 'INR 2,099');
    expect(price(99.9, 'MYR'), 'MYR 99.90');
    expect(price(12.99, 'USD'), r'$12.99');
    expect(CurrencyService.format(899, 'TRY'), 'TRY 899.00');
    expect(price(42, 'HKD'), r'HK$ 42');
  });

  test('live sources survive merge, manual edits and JSON cache', () {
    final item = PriceWatchPresets.initialItems().first;
    final result = PriceMonitorService.parsePricesResponse(jsonEncode({
      'services': {item.id: {'sourcesUsed': ['Official', 'Geopriced']}},
      'dataSources': ['Official', 'Geopriced', 'Subscription Land'],
      'officialLiveCount': 3,
      'auxLiveCount': 2,
    }))!;
    expect(result.officialLiveCount, 3);
    expect(result.auxLiveCount, 2);
    expect(result.dataSources.last, 'Subscription Land');
    final merged = item.mergeLivePayload(result.servicesById[item.id]!);
    final saved = merged.copyWithPrice(19).mergeLivePayload({}).toJson();
    expect(PriceWatchItem.fromJson(jsonDecode(jsonEncode(saved))).sourcesUsed,
        ['Official', 'Geopriced']);
  });

  test('ABI mirrors, checksums and sizes stay together', () {
    final mirrors = ['https://a.example/app.apk', 'https://b.example/app.apk'];
    final raw = jsonEncode({
      'versionName': '1.3.1',
      'apkUrl': 'https://example.com/legacy.apk',
      'abiApks': {
        'arm64-v8a': {'urls': mirrors, 'sha256': 'a' * 64, 'fileSizeBytes': 123},
        'universal': {'urls': ['https://example.com/all.apk'], 'sha256': 'b' * 64},
      },
    });
    final release = UpdateService.parseManifestJson(raw,
        supportedAbis: ['arm64-v8a', 'armeabi-v7a'])!;
    expect(release.abiApks['arm64-v8a']!.urls, mirrors);
    expect(release.urls, mirrors);
    expect(release.apkUrl, mirrors.first);
    expect(release.sha256, 'a' * 64);
    expect(release.fileSizeBytes, 123);
    expect(UpdateService.parseManifestJson(raw)!.sha256, 'b' * 64);
  });

  group('CurrencyService (26 Currencies incl. 15 Low-Price Regions)', () {
    test('supports 26 currencies including PHP and 14 other low-price currencies', () {
      expect(CurrencyService.supportedCurrencies.length, 26);
      final codes = CurrencyService.supportedCurrencies.map((e) => e.code).toSet();
      for (final c in [
        'PHP', 'EGP', 'IDR', 'MYR', 'THB', 'VND', 'ZAR', 'COP',
        'TRY', 'NGN', 'INR', 'ARS', 'UAH', 'BRL', 'PKR',
      ]) {
        expect(codes.contains(c), true, reason: 'Missing $c');
      }
      final rates = CurrencyService.defaultRatesMap();
      final phpToCny = CurrencyService.convert(149, 'PHP', 'CNY', rates);
      expect(phpToCny, closeTo(18.327, 0.5));
      expect(CurrencyService.format(phpToCny, 'CNY', masked: true), '¥••••');
    });

    test('parses Subly API, ECB Frankfurter and Open ER-API payloads cleanly', () {
      final sublyRes = CurrencyService.parseSublyRatesApi(jsonEncode({
        'ok': true,
        'source': '欧洲央行 ECB + Open ER-API (CF)',
        'updatedAt': '2026-12-14T12:00:00Z',
        'ratesToCny': {'CNY': 1.0, 'USD': 7.25, 'PHP': 0.125, 'TRY': 0.14},
      }));
      expect(sublyRes, isNotNull);
      expect(sublyRes!.ratesToCny['USD'], 7.25);
      expect(sublyRes.ratesToCny['PHP'], 0.125);
      expect(sublyRes.ratesToCny['TRY'], 0.14);

      final ecb = CurrencyService.parseFrankfurterRates(jsonEncode({
        'rates': {'USD': 0.14, 'EUR': 0.13},
      }));
      expect(ecb['USD'], closeTo(1 / 0.14, 0.0001));
      expect(ecb['EUR'], closeTo(1 / 0.13, 0.0001));

      final openEr = CurrencyService.parseOpenErRates(jsonEncode({
        'rates': {'PHP': 8.0, 'NGN': 200.0},
      }));
      expect(openEr['PHP'], closeTo(0.125, 0.0001));
      expect(openEr['NGN'], closeTo(0.005, 0.0001));
    });
  });

  group('PriceWatchItem historical lookup & live merge', () {
    test('looks up price on exact/prior dates, computes min/max & merges CF payload', () {
      final items = PriceWatchPresets.initialItems();
      expect(items.length, 18);
      final spotify = items.firstWhere((e) => e.id == 'pw_spotify');
      expect(spotify.lowestPoint.price, 11.99);
      expect(spotify.highestPoint.price, 12.99);

      // On 2026-06-01 (before Aug 15 raise), price was still $11.99
      final junePt = spotify.pricePointOnDate(DateTime(2026, 6, 1));
      expect(junePt.price, 11.99);

      // On 2026-09-01 (after Aug 15 raise), price became $12.99
      final septPt = spotify.pricePointOnDate(DateTime(2026, 9, 1));
      expect(septPt.price, 12.99);

      // Includes Philippines low-price quote
      expect(
        spotify.regionalQuotes.any((q) => q.currency == 'PHP' && q.isLowPriceRegion),
        true,
      );

      // Merge CF live payload + JSON roundtrip
      final merged = spotify.mergeLivePayload({
        'sourceLabel': 'Spotify 官网网页版',
        'primaryAmount': 13.49,
        'quotes': [
          {'region': '菲律宾', 'tier': 'low', 'currency': 'PHP', 'amount': 169, 'live': true},
        ],
        'history': [
          {'date': '2026-12-14', 'price': 12.99, 'note': 'CF 官网实抓', 'live': true},
        ],
      });
      expect(merged.regionalQuotes.single.region, '菲律宾');
      expect(merged.regionalQuotes.single.isLiveFetched, true);
      expect(merged.liveQuoteCount, 1);
      expect(merged.totalQuoteCount, 1);
      expect(merged.history.last.price, 13.49);
      expect(merged.history.last.isLive, true);

      final decoded = PriceWatchItem.fromJson(merged.toJson());
      expect(decoded.id, merged.id);
      expect(decoded.history.length, merged.history.length);
      expect(decoded.regionalQuotes.length, 1);
    });
  });

  group('AppStore, HomeWidgetService & 3-Language Widget Smoke Tests', () {
    test('detects duplicate category groups and records AA effectiveAmount', () async {
      final db = DatabaseHelper.inMemory();
      final now = DateTime(2026, 9, 15);
      await db.replaceAll(
        subscriptions: SampleData.createSubscriptions(now),
        payments: SampleData.createPaymentRecords(now),
        wallets: SampleData.createWallets(now),
      );
      final store = AppStore(db: db, skipPrefs: true);
      await store.load();

      expect(store.activeSubscriptions.length, 11);
      expect(store.duplicateCategoryGroups.isNotEmpty, true);
      expect(store.duplicateCategoryGroups.first.category, 'AI 工具');

      // Record AA subscription payment: full 120, 6 seats, 1 seat -> deducts 20
      final fam = Subscription(
        id: 'sub_fam_test',
        name: 'Apple One Family',
        amount: 120,
        currency: 'CNY',
        billingCycle: BillingCycle.monthly,
        startDate: now,
        nextBillingDate: now.add(const Duration(days: 30)),
        walletId: 'wallet_apple',
        isFamilyShare: true,
        familyTotalSeats: 6,
        familyMySeats: 1,
      );
      await store.addOrUpdateSubscription(fam);

      final beforeBal =
          store.wallets.firstWhere((w) => w.id == 'wallet_apple').balance;
      await store.recordPayment(subscription: fam);
      final afterBal =
          store.wallets.firstWhere((w) => w.id == 'wallet_apple').balance;
      expect(afterBal, closeTo(beforeBal - 20.0, 0.01));

      // HomeWidgetService payload respects En localization & AA label
      final enPayload = HomeWidgetService.buildPayload(store, const AppL10n(AppLanguage.en));
      expect(enPayload['monthlyTitle'], 'Monthly');
      expect((enPayload['upcomingItems'] as List).isNotEmpty, true);

      // Privacy mode masks widget names & amounts
      await store.togglePrivacyMode();
      final maskedPayload = HomeWidgetService.buildPayload(store, const AppL10n(AppLanguage.zhHans));
      expect(maskedPayload['monthlyAmount'].toString().contains('••••'), true);
      expect(maskedPayload['nextName'], '••••');
    });

    testWidgets('renders all 5 tabs & PriceMonitorScreen across zhHans/zhHant/en at 390x844 with zero overflow',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = DatabaseHelper.inMemory();
      final now = DateTime.now();
      await db.replaceAll(
        subscriptions: SampleData.createSubscriptions(now),
        payments: SampleData.createPaymentRecords(now),
        wallets: SampleData.createWallets(now),
      );
      final store = AppStore(db: db, skipPrefs: true);
      await store.load();

      // 1. Simplified Chinese + view mode switch + all 5 tabs
      await store.setAppLanguage(AppLanguage.zhHans);
      await tester.pumpWidget(CardNestApp(store: store));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      expect(find.byType(SpiralCardView), findsOneWidget);

      await store.setWalletViewMode(WalletViewMode.flatDeck);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(SubscriptionCardDeck), findsOneWidget);
      expect(tester.takeException(), isNull);

      for (final tab in ['概览', '日历', '统计', '设置']) {
        await tester.tap(find.text(tab));
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.takeException(), isNull, reason: 'Overflow in zhHans $tab');
      }

      // 2. Traditional Chinese
      await store.setAppLanguage(AppLanguage.zhHant);
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull);
      for (final tab in ['卡包', '總覽', '日曆', '統計', '設定']) {
        await tester.tap(find.text(tab));
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.takeException(), isNull, reason: 'Overflow in zhHant $tab');
      }

      // 3. English on narrow 390x844 screen
      await store.setAppLanguage(AppLanguage.en);
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull);
      for (final tab in ['Wallet', 'Overview', 'Calendar', 'Stats', 'Settings']) {
        await tester.tap(find.text(tab));
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.takeException(), isNull, reason: 'Overflow in en $tab');
      }

      // 4. PriceMonitorScreen smoke test across zhHans / zhHant / en at 390x844
      for (final pair in [
        (AppLanguage.zhHans, const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'), '价格监控与跨区比价'),
        (AppLanguage.zhHant, const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'), '價格監控與跨區比價'),
        (AppLanguage.en, const Locale('en'), 'Price Watch & Regions'),
      ]) {
        await store.setAppLanguage(pair.$1);
        await tester.pumpWidget(
          ChangeNotifierProvider<AppStore>.value(
            value: store,
            child: MaterialApp(
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: const [
                Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
                Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
                Locale('en'),
              ],
              locale: pair.$2,
              home: const PriceMonitorScreen(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull,
            reason: 'Overflow in PriceMonitorScreen ${pair.$1}');
        expect(find.text(pair.$3), findsOneWidget);
      }
    });
  });

  group('JSON Backup Export & Restore Robustness', () {
    test('roundtrips full backup and handles BOM, Markdown fence, empty strings, camelCase & dupes cleanly',
        () async {
      final db = DatabaseHelper.inMemory();
      final now = DateTime(2026, 12, 15);
      await db.replaceAll(
        subscriptions: SampleData.createSubscriptions(now),
        payments: SampleData.createPaymentRecords(now),
        wallets: SampleData.createWallets(now),
      );
      final store = AppStore(db: db, skipPrefs: true);
      await store.load();
      await store.setAppLanguage(AppLanguage.en);
      await store.setMonthlyBudget(888.0);

      final exported = store.exportBackupJson();
      final originalCount = store.subscriptions.length;

      // Wipe store completely then restore from exported JSON
      await db.replaceAll(subscriptions: [], payments: [], wallets: []);
      await store.load();
      expect(store.subscriptions, isEmpty);

      final restoredCount = await store.importBackupJson(exported);
      expect(restoredCount, originalCount);
      expect(store.subscriptions.length, originalCount);
      expect(store.monthlyBudget, 888.0);
      expect(store.appLanguage, AppLanguage.en);

      // Messy input: UTF-8 BOM + Markdown code fence + camelCase + string amount + empty trial_end_date + dup ID
      final messy = '\uFEFF```json\n' +
          jsonEncode({
            'subscriptions': [
              {
                'id': 'dup_1',
                'name': 'Spotify Family',
                'amount': '19.99',
                'currency': 'USD',
                'billingCycle': 'monthly',
                'startDate': '2026-01-01T00:00:00.000',
                'nextBillingDate': '2027-01-01T00:00:00.000',
                'trial_end_date': '',
                'tags_json': '',
                'tags': ['music', 'family'],
                'isFamilyShare': true,
                'familyTotalSeats': 6,
                'familyMySeats': 2,
              },
              {
                'id': 'dup_1',
                'name': 'Spotify Family Updated',
                'amount': '22.50',
                'currency': 'USD',
                'billingCycle': 'monthly',
                'startDate': '2026-01-01T00:00:00.000',
                'nextBillingDate': '2027-01-01T00:00:00.000',
                'trial_end_date': '',
                'isFamilyShare': true,
                'familyTotalSeats': 6,
                'familyMySeats': 2,
              },
            ],
            'payments': [],
            'wallets': [],
          }) +
          '\n```';
      final messyCount = await store.importBackupJson(messy);
      expect(messyCount, 1);
      expect(store.subscriptions.single.name, 'Spotify Family Updated');
      expect(store.subscriptions.single.amount, closeTo(22.50, 0.001));
      expect(store.subscriptions.single.familyMySeats, 2);

      // Top-level array backup support
      final arrCount = await store.importBackupJson(jsonEncode([
        {'name': 'ArraySub', 'amount': 15, 'currency': 'CNY'}
      ]));
      expect(arrCount, 1);
      expect(store.subscriptions.single.name, 'ArraySub');

      // Invalid / unrelated JSON must throw and preserve existing subscriptions untouched
      await expectLater(
        () => store.importBackupJson('{"unrelated": true}'),
        throwsFormatException,
      );
      await expectLater(
        () => store.importBackupJson('{"subscriptions": [{"name": "Broken"'),
        throwsFormatException,
      );
      expect(store.subscriptions.single.name, 'ArraySub');
    });
  });

  group('v1.2.0 Billing Auto-Calc, UpdateService & BillShareCard', () {
    test('Subscription.computeNextBillingDate handles all cycles and EOM clamping', () {
      final ref = DateTime(2026, 12, 15);

      // Monthly from today -> next month
      expect(
        Subscription.computeNextBillingDate(
          startDate: DateTime(2026, 12, 15),
          billingCycle: BillingCycle.monthly,
          referenceNow: ref,
        ),
        DateTime(2027, 1, 15),
      );

      // End-of-month clamping + drift prevention:
      // Started Jan 31, reference Feb 15 -> Feb 28
      expect(
        Subscription.computeNextBillingDate(
          startDate: DateTime(2026, 1, 31),
          billingCycle: BillingCycle.monthly,
          referenceNow: DateTime(2026, 2, 15),
        ),
        DateTime(2026, 2, 28),
      );
      // Started Jan 31, reference Mar 1 -> rolls to Mar 31 (not Mar 28!)
      expect(
        Subscription.computeNextBillingDate(
          startDate: DateTime(2026, 1, 31),
          billingCycle: BillingCycle.monthly,
          referenceNow: DateTime(2026, 3, 1),
        ),
        DateTime(2026, 3, 31),
      );

      // Past start date rolls forward until >= referenceNow
      expect(
        Subscription.computeNextBillingDate(
          startDate: DateTime(2026, 10, 10),
          billingCycle: BillingCycle.monthly,
          referenceNow: DateTime(2026, 12, 15),
        ),
        DateTime(2027, 1, 10),
      );

      // Weekly, quarterly, semiAnnual, yearly, customDays, lifetime
      expect(
        Subscription.computeNextBillingDate(
          startDate: ref,
          billingCycle: BillingCycle.weekly,
          referenceNow: ref,
        ),
        DateTime(2026, 12, 22),
      );
      expect(
        Subscription.computeNextBillingDate(
          startDate: ref,
          billingCycle: BillingCycle.quarterly,
          referenceNow: ref,
        ),
        DateTime(2027, 3, 15),
      );
      expect(
        Subscription.computeNextBillingDate(
          startDate: ref,
          billingCycle: BillingCycle.semiAnnual,
          referenceNow: ref,
        ),
        DateTime(2027, 6, 15),
      );
      expect(
        Subscription.computeNextBillingDate(
          startDate: ref,
          billingCycle: BillingCycle.yearly,
          referenceNow: ref,
        ),
        DateTime(2027, 12, 15),
      );
      expect(
        Subscription.computeNextBillingDate(
          startDate: ref,
          billingCycle: BillingCycle.customDays,
          customCycleDays: 45,
          referenceNow: ref,
        ),
        DateTime(2027, 1, 29),
      );
      expect(
        Subscription.computeNextBillingDate(
          startDate: ref,
          billingCycle: BillingCycle.lifetime,
          referenceNow: ref,
        ),
        ref,
      );
    });

    test('UpdateService parses manifests, GitHub releases, and compares versions', () {
      final manifestRaw = jsonEncode({
        'versionName': '1.3.0',
        'versionCode': 6,
        'apkUrl': 'https://example.com/Subly-v1.3.0.apk',
        'sha256': 'abcd1234',
        'fileSizeBytes': 62000000,
        'changelog': {
          'zhHans': '简体更新说明',
          'zhHant': '繁體更新說明',
          'en': 'English changelog',
        },
      });
      final info = UpdateService.parseManifestJson(manifestRaw);
      expect(info, isNotNull);
      expect(info!.versionName, '1.3.0');
      expect(info.versionCode, 6);
      expect(
        UpdateService.isNewerVersion(info, currentCode: 5, currentName: '1.2.0'),
        isTrue,
      );
      expect(
        UpdateService.isNewerVersion(info, currentCode: 6, currentName: '1.3.0'),
        isFalse,
      );

      final ghRaw = jsonEncode({
        'tag_name': 'v1.2.5',
        'html_url': 'https://github.com/zzw8/Subly/releases/tag/v1.2.5',
        'body': 'Download https://cdn.example.com/Subly-v1.2.5.apk\nSHA256: 0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
      });
      final ghInfo = UpdateService.parseGithubReleaseJson(ghRaw);
      expect(ghInfo, isNotNull);
      expect(ghInfo!.versionName, '1.2.5');
      expect(ghInfo.apkUrl, 'https://cdn.example.com/Subly-v1.2.5.apk');
      expect(
        UpdateService.isNewerVersion(ghInfo, currentCode: 5, currentName: '1.2.0'),
        isTrue,
      );
      expect(
        UpdateService.isNewerVersion(ghInfo, currentCode: 5, currentName: '1.2.5'),
        isFalse,
      );
    });

    testWidgets('AddEditSubscriptionScreen auto-recalculates next billing date on cycle switch',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = DatabaseHelper.inMemory();
      final store = AppStore(db: db, skipPrefs: true);
      await store.load();

      await tester.pumpWidget(
        ChangeNotifierProvider<AppStore>.value(
          value: store,
          child: const MaterialApp(
            localizationsDelegates: [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: [
              Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
            ],
            locale: Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
            home: AddEditSubscriptionScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      String fmt(DateTime d) => '${d.year}年${d.month}月${d.day}日';

      final monthlyNext = Subscription.computeNextBillingDate(
        startDate: today,
        billingCycle: BillingCycle.monthly,
        referenceNow: today,
      );
      expect(find.text(fmt(monthlyNext)), findsOneWidget);

      await tester.ensureVisible(find.text('每年'));
      await tester.tap(find.text('每年'));
      await tester.pump(const Duration(milliseconds: 150));

      final yearlyNext = Subscription.computeNextBillingDate(
        startDate: today,
        billingCycle: BillingCycle.yearly,
        referenceNow: today,
      );
      expect(find.text(fmt(yearlyNext)), findsOneWidget);

      await tester.ensureVisible(find.text('每周'));
      await tester.tap(find.text('每周'));
      await tester.pump(const Duration(milliseconds: 150));

      final weeklyNext = Subscription.computeNextBillingDate(
        startDate: today,
        billingCycle: BillingCycle.weekly,
        referenceNow: today,
      );
      expect(find.text(fmt(weeklyNext)), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('BillShareCard renders in Light, Obsidian, and Privacy modes without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = DatabaseHelper.inMemory();
      final now = DateTime(2026, 12, 15);
      await db.replaceAll(
        subscriptions: SampleData.createSubscriptions(now),
        payments: SampleData.createPaymentRecords(now),
        wallets: SampleData.createWallets(now),
      );
      final store = AppStore(db: db, skipPrefs: true);
      await store.load();

      for (final mode in [
        (false, false, false),
        (true, true, false),
        (true, true, true),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: BillShareCard(
                  store: store,
                  isYearly: mode.$1,
                  obsidianStyle: mode.$2,
                  privacyMasked: mode.$3,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 150));
        expect(tester.takeException(), isNull);
      }
      expect(find.textContaining('••••'), findsWidgets);
    });
  });

  group('v1.3.0 Price Monitor 2.0, ChatGPT plans, Auto-Renewal & Live Island', () {
    test('BrandPresets includes ChatGPT Go and ChatGPT Business', () {
      final go = BrandPresets.all.firstWhere((b) => b.key == 'chatgpt_go');
      final biz = BrandPresets.all.firstWhere((b) => b.key == 'chatgpt_business');
      expect(go.defaultAmount, 8);
      expect(go.defaultCurrency, 'USD');
      expect(biz.defaultAmount, 25);
      expect(biz.supportsFamily, isTrue);
      expect(biz.defaultFamilySeats, 2);
    });

    test('PriceWatchPresets covers 18 services and all 26 countries with Family AA & historyForRegion', () {
      final items = PriceWatchPresets.initialItems();
      expect(items.length, 18);
      expect(items.any((e) => e.id == 'pw_chatgpt_go'), isTrue);
      expect(items.any((e) => e.id == 'pw_chatgpt_business'), isTrue);
      expect(PriceMonitorService.allCountries.length, 26);

      for (final country in PriceMonitorService.allCountries) {
        final matching = items.where((i) => i.hasCountry(country)).toList();
        expect(matching, isNotEmpty, reason: 'Missing coverage for $country');
      }

      final spotify = items.firstWhere((e) => e.id == 'pw_spotify');
      expect(spotify.supportsFamilyPricing, isTrue);
      final usQuote = spotify.quoteForCountry('美国')!;
      expect(usQuote.perSeatFamilyAmount, closeTo(19.99 / 6, 0.01));

      final regPts = spotify.historyForRegion('土耳其');
      expect(regPts.length, greaterThanOrEqualTo(2));

      final merged = spotify.mergeLivePayload({
        'primaryAmount': 12.99,
        'quotes': [
          {
            'region': '土耳其',
            'currency': 'TRY',
            'amount': 115.0,
            'familyAmount': 195.0,
            'familySeats': 6,
            'live': true,
          },
        ],
        'regionHistory': {
          '土耳其': [
            {'date': '2026-06-01', 'price': 99.0, 'note': '历史快照', 'live': false},
            {'date': '2026-12-15', 'price': 115.0, 'note': '官网实时抓取', 'live': true},
          ],
        },
      });
      expect(merged.historyForRegion('土耳其').last.price, 115.0);
    });

    test('AppStore load preserves existing user data even when prefs reset', () async {
      SharedPreferences.setMockInitialValues({});
      final db = DatabaseHelper.inMemory();
      final userSub = Subscription(
        id: 'user_keep_1',
        name: 'My Custom Sub',
        amount: 42,
        currency: 'USD',
        billingCycle: BillingCycle.monthly,
        startDate: DateTime(2026, 11, 1),
        nextBillingDate: DateTime(2027, 1, 1),
      );
      await db.upsertSubscription(userSub);

      final store = AppStore(db: db, skipPrefs: false);
      await store.load();
      expect(store.subscriptions.length, 1);
      expect(store.subscriptions.first.id, 'user_keep_1');
      expect(store.subscriptions.first.name, 'My Custom Sub');
    });

    test('AppStore processAutoRenewals & recordPayment roll overdue billing forward idempotently', () async {
      final db = DatabaseHelper.inMemory();
      final wallet = PrepaidWallet(
        id: 'w1',
        name: 'Visa Card',
        balance: 100,
        currency: 'USD',
        updatedAt: DateTime(2026, 11, 1),
      );
      final dueSub = Subscription(
        id: 'sub_auto_1',
        name: 'ChatGPT Plus',
        brandKey: 'chatgpt_plus',
        amount: 20,
        currency: 'USD',
        billingCycle: BillingCycle.monthly,
        startDate: DateTime(2026, 10, 10),
        nextBillingDate: DateTime(2026, 11, 10),
        autoRenew: true,
        walletId: 'w1',
      );
      await db.replaceAll(
        subscriptions: [dueSub],
        payments: const [],
        wallets: [wallet],
      );

      final store = AppStore(db: db, skipPrefs: true);
      await store.load();
      final rolled = await store.processAutoRenewals(DateTime(2026, 12, 15, 10, 0));
      expect(rolled, 1);
      expect(store.subscriptions.first.nextBillingDate, DateTime(2027, 1, 10));
      expect(store.payments.length, 2);
      expect(store.payments.first.type, PaymentType.autoRenewal);
      expect(store.wallets.first.balance, closeTo(60, 0.01));

      // Idempotent on second pass for the same reference date
      final rolledAgain = await store.processAutoRenewals(DateTime(2026, 12, 15, 10, 0));
      expect(rolledAgain, 0);
      expect(store.payments.length, 2);

      // Manual payment on overdue sub advances past reference date
      final overdueManual = Subscription(
        id: 'sub_man_1',
        name: 'Netflix',
        amount: 15,
        currency: 'USD',
        billingCycle: BillingCycle.monthly,
        startDate: DateTime(2026, 10, 1),
        nextBillingDate: DateTime(2026, 11, 1),
        autoRenew: false,
      );
      await store.addOrUpdateSubscription(overdueManual);
      await store.recordPayment(
        subscription: overdueManual,
        paidAt: DateTime(2026, 12, 15),
      );
      final updatedManual =
          store.subscriptions.firstWhere((s) => s.id == 'sub_man_1');
      expect(
        updatedManual.nextBillingDate.isAfter(DateTime(2026, 12, 15)),
        isTrue,
      );
    });

    test('NotificationService groups multiple due-day subscriptions into one Live Island day', () {
      final d = DateTime(2026, 12, 20);
      final s1 = Subscription(
        id: '1',
        name: 'ChatGPT Go',
        brandKey: 'chatgpt_go',
        amount: 8,
        billingCycle: BillingCycle.monthly,
        startDate: d,
        nextBillingDate: d,
      );
      final s2 = Subscription(
        id: '2',
        name: 'Spotify Premium',
        brandKey: 'spotify',
        amount: 12.99,
        billingCycle: BillingCycle.monthly,
        startDate: d,
        nextBillingDate: d,
      );
      final s3 = Subscription(
        id: '3',
        name: 'Obsidian',
        amount: 4,
        billingCycle: BillingCycle.monthly,
        startDate: d.add(const Duration(days: 3)),
        nextBillingDate: d.add(const Duration(days: 3)),
      );
      final grouped = NotificationService.groupSubscriptionsByDueDay([s1, s2, s3]);
      expect(grouped['2026-12-20']?.length, 2);
      expect(grouped['2026-12-23']?.length, 1);
    });

    testWidgets('PriceMonitorScreen 2.0 renders country filter, Family AA, and dual currency without overflow in zhHans/zhHant/en',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = DatabaseHelper.inMemory();
      final store = AppStore(db: db, skipPrefs: true);
      await store.load();

      final first = PriceWatchPresets.initialItems().first.mergeLivePayload({
        'sourcesUsed': ['Official', 'Geopriced'],
      });
      SharedPreferences.setMockInitialValues({
        'cardnest_price_watch_v4': jsonEncode([first.toJson()]),
        'cardnest_price_watch_sync_v4': DateTime.now().toIso8601String(),
      });
      for (final loc in const [
        Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
        Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
        Locale('en'),
      ]) {
        await tester.pumpWidget(
          ChangeNotifierProvider<AppStore>.value(
            value: store,
            child: MaterialApp(
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: const [
                Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
                Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
                Locale('en'),
              ],
              locale: loc,
              home: const PriceMonitorScreen(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull);
        final prefix = loc.languageCode == 'en'
            ? 'Sources: Official web'
            : loc.scriptCode == 'Hant' ? '資料來源：官網直抓' : '数据来源：官网直抓';
        final badge = loc.languageCode == 'en'
            ? ' live · '
            : loc.scriptCode == 'Hant' ? ' 實抓 · ' : ' 实抓 · ';
        expect(find.textContaining(badge), findsOneWidget);
        final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
        final footer = find.textContaining(prefix);
        for (var page = 0; page < 80 && footer.evaluate().isEmpty; page++) {
          scroll.position.jumpTo(scroll.position.pixels + 720);
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
        expect(footer, findsOneWidget);
        expect(tester.widget<Text>(footer).style!.fontSize, 10);
        expect(tester.widget<Text>(footer).maxLines, 1);
        scroll.position.jumpTo(0);
        await tester.pump();
      }

      // Toggle Family AA mode & select Turkey country chip
      final turkeyFinder = find.text('Turkey');
      expect(turkeyFinder, findsWidgets);
      await tester.tap(turkeyFinder.first);
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.takeException(), isNull);

      final indFinder = find.text('Individual');
      if (indFinder.evaluate().isNotEmpty) {
        await tester.tap(indFinder.first);
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.textContaining('Per-seat'), findsWidgets);
      }
      expect(tester.takeException(), isNull);
    });
  });
}
