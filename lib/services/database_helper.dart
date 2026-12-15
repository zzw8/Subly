import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../models/payment_record.dart';
import '../models/subscription.dart';
import '../models/wallet.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._internal();

  DatabaseHelper._internal();

  /// Creates an isolated in-memory instance for unit/widget tests.
  DatabaseHelper.inMemory() : _useInMemory = true;

  bool _useInMemory = false;
  Database? _db;

  final List<Subscription> _memSubs = [];
  final List<PaymentRecord> _memPayments = [];
  final List<PrepaidWallet> _memWallets = [];

  static const _webSubsKey = 'cardnest_web_subscriptions_v1';
  static const _webPaymentsKey = 'cardnest_web_payments_v1';
  static const _webWalletsKey = 'cardnest_web_wallets_v1';

  Future<Database> _getDb() async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, 'cardnest.db');
    _db = await openDatabase(
      fullPath,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE subscriptions (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            plan_name TEXT,
            category TEXT,
            amount REAL NOT NULL,
            currency TEXT,
            billing_cycle TEXT,
            custom_cycle_days INTEGER,
            start_date TEXT NOT NULL,
            next_billing_date TEXT NOT NULL,
            is_trial INTEGER,
            trial_end_date TEXT,
            status TEXT,
            auto_renew INTEGER,
            auto_record_time TEXT,
            reminder_days_json TEXT,
            reminder_hour INTEGER,
            reminder_minute INTEGER,
            card_skin_id TEXT,
            brand_key TEXT,
            wallet_id TEXT,
            payment_method TEXT,
            tags_json TEXT,
            custom_fields_json TEXT,
            notes TEXT,
            sort_order INTEGER,
            is_family_share INTEGER DEFAULT 0,
            family_total_seats INTEGER DEFAULT 1,
            family_my_seats INTEGER DEFAULT 1,
            family_members_json TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE payment_records (
            id TEXT PRIMARY KEY,
            subscription_id TEXT NOT NULL,
            subscription_name TEXT NOT NULL,
            amount REAL NOT NULL,
            currency TEXT,
            paid_at TEXT NOT NULL,
            type TEXT,
            wallet_id TEXT,
            note TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE wallets (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            balance REAL NOT NULL,
            currency TEXT,
            cover_id TEXT,
            updated_at TEXT NOT NULL
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          const alters = [
            'ALTER TABLE subscriptions ADD COLUMN is_family_share INTEGER DEFAULT 0',
            'ALTER TABLE subscriptions ADD COLUMN family_total_seats INTEGER DEFAULT 1',
            'ALTER TABLE subscriptions ADD COLUMN family_my_seats INTEGER DEFAULT 1',
            'ALTER TABLE subscriptions ADD COLUMN family_members_json TEXT',
          ];
          for (final sql in alters) {
            try {
              await db.execute(sql);
            } catch (_) {
              // Column already exists on fresh or partially migrated DB.
            }
          }
        }
      },
    );
    return _db!;
  }

  Future<List<Subscription>> getSubscriptions() async {
    if (_useInMemory) {
      return List<Subscription>.from(_memSubs)
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    }
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_webSubsKey);
      if (raw == null || raw.isEmpty) return [];
      final list = (jsonDecode(raw) as List<dynamic>)
          .map((e) => Subscription.fromMap(e as Map<String, dynamic>))
          .toList();
      list.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      return list;
    }
    final db = await _getDb();
    final rows = await db.query('subscriptions', orderBy: 'sort_order ASC');
    return rows.map(Subscription.fromMap).toList();
  }

  Future<void> upsertSubscription(Subscription sub) async {
    if (_useInMemory) {
      _memSubs.removeWhere((e) => e.id == sub.id);
      _memSubs.add(sub);
      return;
    }
    if (kIsWeb) {
      final list = await getSubscriptions();
      list.removeWhere((e) => e.id == sub.id);
      list.add(sub);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _webSubsKey,
        jsonEncode(list.map((e) => e.toMap()).toList()),
      );
      return;
    }
    final db = await _getDb();
    await db.insert(
      'subscriptions',
      sub.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteSubscription(String id) async {
    if (_useInMemory) {
      _memSubs.removeWhere((e) => e.id == id);
      return;
    }
    if (kIsWeb) {
      final list = await getSubscriptions();
      list.removeWhere((e) => e.id == id);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _webSubsKey,
        jsonEncode(list.map((e) => e.toMap()).toList()),
      );
      return;
    }
    final db = await _getDb();
    await db.delete('subscriptions', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<PaymentRecord>> getPaymentRecords() async {
    if (_useInMemory) {
      return List<PaymentRecord>.from(_memPayments)
        ..sort((a, b) => b.paidAt.compareTo(a.paidAt));
    }
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_webPaymentsKey);
      if (raw == null || raw.isEmpty) return [];
      final list = (jsonDecode(raw) as List<dynamic>)
          .map((e) => PaymentRecord.fromMap(e as Map<String, dynamic>))
          .toList();
      list.sort((a, b) => b.paidAt.compareTo(a.paidAt));
      return list;
    }
    final db = await _getDb();
    final rows = await db.query('payment_records', orderBy: 'paid_at DESC');
    return rows.map(PaymentRecord.fromMap).toList();
  }

  Future<void> insertPaymentRecord(PaymentRecord record) async {
    if (_useInMemory) {
      _memPayments.removeWhere((e) => e.id == record.id);
      _memPayments.add(record);
      return;
    }
    if (kIsWeb) {
      final list = await getPaymentRecords();
      list.removeWhere((e) => e.id == record.id);
      list.add(record);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _webPaymentsKey,
        jsonEncode(list.map((e) => e.toMap()).toList()),
      );
      return;
    }
    final db = await _getDb();
    await db.insert(
      'payment_records',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deletePaymentRecord(String id) async {
    if (_useInMemory) {
      _memPayments.removeWhere((e) => e.id == id);
      return;
    }
    if (kIsWeb) {
      final list = await getPaymentRecords();
      list.removeWhere((e) => e.id == id);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _webPaymentsKey,
        jsonEncode(list.map((e) => e.toMap()).toList()),
      );
      return;
    }
    final db = await _getDb();
    await db.delete('payment_records', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<PrepaidWallet>> getWallets() async {
    if (_useInMemory) {
      return List<PrepaidWallet>.from(_memWallets);
    }
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_webWalletsKey);
      if (raw == null || raw.isEmpty) return [];
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => PrepaidWallet.fromMap(e as Map<String, dynamic>))
          .toList();
    }
    final db = await _getDb();
    final rows = await db.query('wallets', orderBy: 'updated_at DESC');
    return rows.map(PrepaidWallet.fromMap).toList();
  }

  Future<void> upsertWallet(PrepaidWallet wallet) async {
    if (_useInMemory) {
      _memWallets.removeWhere((e) => e.id == wallet.id);
      _memWallets.add(wallet);
      return;
    }
    if (kIsWeb) {
      final list = await getWallets();
      list.removeWhere((e) => e.id == wallet.id);
      list.add(wallet);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _webWalletsKey,
        jsonEncode(list.map((e) => e.toMap()).toList()),
      );
      return;
    }
    final db = await _getDb();
    await db.insert(
      'wallets',
      wallet.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteWallet(String id) async {
    if (_useInMemory) {
      _memWallets.removeWhere((e) => e.id == id);
      return;
    }
    if (kIsWeb) {
      final list = await getWallets();
      list.removeWhere((e) => e.id == id);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _webWalletsKey,
        jsonEncode(list.map((e) => e.toMap()).toList()),
      );
      return;
    }
    final db = await _getDb();
    await db.delete('wallets', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> replaceAll({
    required List<Subscription> subscriptions,
    required List<PaymentRecord> payments,
    required List<PrepaidWallet> wallets,
  }) async {
    if (_useInMemory) {
      _memSubs
        ..clear()
        ..addAll(subscriptions);
      _memPayments
        ..clear()
        ..addAll(payments);
      _memWallets
        ..clear()
        ..addAll(wallets);
      return;
    }
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _webSubsKey,
        jsonEncode(subscriptions.map((e) => e.toMap()).toList()),
      );
      await prefs.setString(
        _webPaymentsKey,
        jsonEncode(payments.map((e) => e.toMap()).toList()),
      );
      await prefs.setString(
        _webWalletsKey,
        jsonEncode(wallets.map((e) => e.toMap()).toList()),
      );
      return;
    }
    final db = await _getDb();
    await db.transaction((txn) async {
      await txn.delete('subscriptions');
      await txn.delete('payment_records');
      await txn.delete('wallets');
      for (final s in subscriptions) {
        await txn.insert('subscriptions', s.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final p in payments) {
        await txn.insert('payment_records', p.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final w in wallets) {
        await txn.insert('wallets', w.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }
}
