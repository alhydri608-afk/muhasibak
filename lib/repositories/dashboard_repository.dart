import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';

class DashboardRepository {
  DashboardRepository._();
  static final DashboardRepository instance = DashboardRepository._();

  Future<List<Map<String, Object?>>> getLowStockProducts() async {
    final db = await AppDatabase.instance.database;
    return db.rawQuery('''
      SELECT id, name, current_stock, minimum_stock
      FROM products
      WHERE product_status = 'active'
        AND minimum_stock > 0
        AND current_stock <= minimum_stock
      ORDER BY current_stock ASC, name COLLATE NOCASE ASC
    ''');
  }

  Future<List<Map<String, Object?>>> getWallets() async {
    final db = await AppDatabase.instance.database;
    return db.query('wallets',
        where: 'is_active = 1', orderBy: 'name COLLATE NOCASE ASC');
  }

  Future<int> addWallet(String name) async {
    final db = await AppDatabase.instance.database;
    return db.insert('wallets', {'name': name.trim()});
  }

  Future<void> setSetting(String key, String value) async {
    final db = await AppDatabase.instance.database;
    await db.insert(
      'app_settings',
      {
        'setting_key': key,
        'setting_value': value,
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String?> getSetting(String key) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('app_settings',
        columns: ['setting_value'],
        where: 'setting_key = ?',
        whereArgs: [key],
        limit: 1);
    return rows.isEmpty ? null : rows.first['setting_value'] as String?;
  }
}
