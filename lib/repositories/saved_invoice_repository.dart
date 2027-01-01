import '../database/app_database.dart';

/// قراءة فواتير المبيعات المحفوظة وتفاصيلها من SQLite.
class SavedInvoiceRepository {
  Future<List<Map<String, Object?>>> getInvoices() async {
    final db = await AppDatabase.instance.database;
    return db.rawQuery('''
      SELECT b.id, b.invoice_number, b.customer_id, b.invoice_date, b.total_yer,
             b.paid_yer, b.remaining_yer, s.notes, c.name AS customer_name,
             COALESCE((SELECT GROUP_CONCAT(DISTINCT p.method) FROM sale_payment_allocations a
               JOIN payments p ON p.id=a.payment_id WHERE a.sale_id=b.id), '') AS payment_methods
      FROM v_sales_balances b
      JOIN sales s ON s.id=b.id
      LEFT JOIN contacts c ON c.id=b.customer_id
      ORDER BY b.invoice_date DESC, b.id DESC
    ''');
  }

  Future<List<Map<String, Object?>>> getItems(int saleId) async {
    final db = await AppDatabase.instance.database;
    return db.query('sale_items', columns: ['product_name_snapshot','quantity','unit_price_yer','line_total_yer'], where: 'sale_id=?', whereArgs: [saleId], orderBy: 'id');
  }
}
