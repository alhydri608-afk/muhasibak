import '../database/app_database.dart';

/// قراءة الفواتير المستحقة وتفاصيلها من عروض الأرصدة المحاسبية.
class DebtRepository {
  Future<List<Map<String, Object?>>> getOutstanding({required bool customers}) async {
    final db = await AppDatabase.instance.database;
    final view = customers ? 'v_sales_balances' : 'v_purchase_balances';
    final table = customers ? 'sales' : 'purchases';
    final contactColumn = customers ? 'customer_id' : 'supplier_id';
    return db.rawQuery('''
      SELECT b.id, b.invoice_number, b.${contactColumn}, b.invoice_date,
             b.total_yer, b.paid_yer, b.remaining_yer, c.name AS party_name
      FROM $view b
      JOIN $table i ON i.id=b.id
      LEFT JOIN contacts c ON c.id=i.$contactColumn
      WHERE b.remaining_yer > 0
      ORDER BY b.invoice_date DESC, b.id DESC
    ''');
  }

  Future<List<Map<String, Object?>>> getInvoiceItems({required bool customers, required int invoiceId}) async {
    final db = await AppDatabase.instance.database;
    final table = customers ? 'sale_items' : 'purchase_items';
    final idColumn = customers ? 'sale_id' : 'purchase_id';
    final priceColumn = customers ? 'unit_price_yer' : 'unit_cost_yer';
    return db.rawQuery('''SELECT product_name_snapshot AS product_name, quantity,
      $priceColumn AS unit_price_yer, line_total_yer FROM $table
      WHERE $idColumn=? ORDER BY id''', [invoiceId]);
  }

  Future<List<Map<String, Object?>>> getWallets() async {
    final db = await AppDatabase.instance.database;
    return db.query('wallets', where: 'is_active=1', orderBy: 'name');
  }
}
