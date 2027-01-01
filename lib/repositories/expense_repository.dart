import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';

/// إدارة مصروفات المتجر وأقسامها في SQLite.
class ExpenseRepository {
  ExpenseRepository({AppDatabase? database}) : _database = database ?? AppDatabase.instance;
  final AppDatabase _database;

  static const defaultCategories = ['كهرباء', 'إيجار', 'رواتب', 'صيانة', 'مستلزمات'];

  Future<void> ensureDefaultCategories() async {
    final db = await _database.database;
    final rows = await db.rawQuery("SELECT COUNT(*) AS count FROM categories WHERE category_type = 'expense' AND is_active = 1");
    if (((rows.first['count'] as num?)?.toInt() ?? 0) > 0) return;
    await db.transaction((txn) async {
      for (final name in defaultCategories) {
        await txn.insert('categories', {'name': name, 'category_type': 'expense'}, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
  }

  Future<List<Map<String, Object?>>> getCategories() async {
    final db = await _database.database;
    return db.query('categories', where: "category_type = 'expense' AND is_active = 1", orderBy: 'name COLLATE NOCASE ASC');
  }

  Future<int> addCategory(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) throw ArgumentError('اسم القسم مطلوب.');
    final db = await _database.database;
    return db.insert('categories', {'name': clean, 'category_type': 'expense'}, conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<List<Map<String, Object?>>> getExpenses() async {
    final db = await _database.database;
    return db.rawQuery('''
      SELECT e.id, e.category_id, c.name AS category_name, e.amount_yer,
             e.expense_date, e.wallet_id, e.description, e.notes
      FROM expenses e
      LEFT JOIN categories c ON c.id = e.category_id
      ORDER BY e.expense_date DESC, e.id DESC
    ''');
  }

  Future<int> addExpense({required int categoryId, required int amountYer, required DateTime date, String? note}) async {
    if (amountYer <= 0) throw ArgumentError('أدخل مبلغاً صحيحاً أكبر من صفر.');
    final db = await _database.database;
    return db.insert('expenses', {
      'category_id': categoryId,
      'amount_yer': amountYer,
      'expense_date': DateTime(date.year, date.month, date.day).toIso8601String().substring(0, 10),
      'description': note?.trim().isEmpty == true ? null : note?.trim(),
      'notes': null,
      // نموذج HTML لا يطلب تحديد محفظة؛ لذلك يبقى wallet_id فارغاً.
    });
  }

  Future<void> deleteExpense(int id) async {
    final db = await _database.database;
    await db.delete('expenses', where: 'id = ?', whereArgs: [id]);
  }
}
