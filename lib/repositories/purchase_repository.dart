import '../database/app_database.dart';

class PurchaseRepository {
  Future<List<Map<String, Object?>>> getPurchases() async {
    final db = await AppDatabase.instance.database;
    return db.rawQuery('''
      SELECT p.id, p.invoice_number, p.invoice_date, p.total_yer, p.status,
             p.supplier_id, c.name AS supplier_name,
             COALESCE(v.paid_yer, 0) AS paid_yer,
             COALESCE(v.remaining_yer, p.total_yer) AS remaining_yer
      FROM purchases p
      LEFT JOIN contacts c ON c.id = p.supplier_id
      LEFT JOIN v_purchase_balances v ON v.id = p.id
      WHERE p.status = 'posted'
      ORDER BY p.invoice_date DESC, p.id DESC
    ''');
  }

  Future<List<Map<String, Object?>>> getPurchaseItems(int purchaseId) async {
    final db = await AppDatabase.instance.database;
    return db.query('purchase_items', where: 'purchase_id = ?', whereArgs: [purchaseId], orderBy: 'id');
  }

  Future<List<Map<String, Object?>>> getProductsWithoutPurchase() async {
    final db = await AppDatabase.instance.database;
    return db.rawQuery('''
      SELECT p.id, p.name, p.current_stock, p.purchase_price_yer,
             c.name AS category_name
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      WHERE p.product_status = 'active'
        AND NOT EXISTS (SELECT 1 FROM purchase_items pi WHERE pi.product_id = p.id)
      ORDER BY COALESCE(c.name, 'بدون قسم'), p.name COLLATE NOCASE
    ''');
  }
}
