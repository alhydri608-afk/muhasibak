import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';

/// حفظ واسترجاع بيانات المتجر من قاعدة SQLite المشتركة.
class StoreRepository {
  StoreRepository._();
  static final StoreRepository instance = StoreRepository._();

  Future<int> saveStore({
    required String merchantName,
    required String storeName,
    required String phone,
    required String businessType,
    required String governorate,
    required String district,
  }) async {
    final db = await AppDatabase.instance.database;
    return db.insert('stores', {
      'merchant_name': merchantName.trim(),
      'store_name': storeName.trim(),
      'phone': phone.trim(),
      'business_type': businessType,
      'governorate': governorate.trim(),
      'district': district.trim(),
    });
  }

  Future<Map<String, Object?>?> getLatestStore() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('stores', orderBy: 'id DESC', limit: 1);
    if (rows.isEmpty) return null;
    final store = Map<String, Object?>.from(rows.first);
    final address = await getSetting('store_address');
    store['address'] = address ?? '';
    return store;
  }

  Future<void> updateStore({
    required int id,
    required String merchantName,
    required String storeName,
    required String phone,
    required String businessType,
    required String address,
  }) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      await txn.update(
        'stores',
        {
          'merchant_name': merchantName.trim(),
          'store_name': storeName.trim(),
          'phone': phone.trim(),
          'business_type': businessType.trim(),
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await txn.insert(
        'app_settings',
        {
          'setting_key': 'store_address',
          'setting_value': address.trim(),
          'updated_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<String?> getSetting(String key) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('app_settings',
        columns: ['setting_value'],
        where: 'setting_key = ?',
        whereArgs: [key],
        limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['setting_value'] as String?;
  }
}
