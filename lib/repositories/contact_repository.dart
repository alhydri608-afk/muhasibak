import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';
import '../models/contact.dart';

class ContactRepository {
  ContactRepository({AppDatabase? database}) : _database = database ?? AppDatabase.instance;
  final AppDatabase _database;

  Future<int> save(Contact contact) async {
    final db = await _database.database;
    if (contact.id == null) {
      return db.insert('contacts', contact.toMap(), conflictAlgorithm: ConflictAlgorithm.abort);
    }
    await db.update('contacts', contact.toMap(), where: 'id = ?', whereArgs: [contact.id]);
    return contact.id!;
  }

  Future<List<Contact>> getCustomers() => _getByRole('is_customer = 1');
  Future<List<Contact>> getSuppliers() => _getByRole('is_supplier = 1');

  Future<List<Contact>> _getByRole(String where) async {
    final db = await _database.database;
    final rows = await db.query('contacts', where: '$where AND is_active = 1', orderBy: 'name COLLATE NOCASE');
    return rows.map(Contact.fromMap).toList();
  }

  Future<Map<String, Object?>?> getCustomerBalance(int contactId) async {
    final db = await _database.database;
    final rows = await db.query('v_customer_account_balances', where: 'contact_id = ?', whereArgs: [contactId], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  Future<Map<String, Object?>?> getSupplierBalance(int contactId) async {
    final db = await _database.database;
    final rows = await db.query('v_supplier_account_balances', where: 'contact_id = ?', whereArgs: [contactId], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  /// ملخص موحد للأطراف، مع تحويل الرصيد إلى اصطلاح الواجهة: موجب = له، سالب = عليه.
  Future<List<Map<String, Object?>>> getAccountContacts({required bool customers}) async {
    final db = await _database.database;
    final rows = await db.rawQuery(customers ? '''
      SELECT c.*, COALESCE(v.receivable_yer,0) AS gross_balance,
        COALESCE((SELECT SUM(s.total_yer) FROM sales s WHERE s.customer_id=c.id AND s.status='posted'),0) AS total_deal_yer
      FROM contacts c LEFT JOIN v_customer_account_balances v ON v.contact_id=c.id
      WHERE c.is_customer=1 AND c.is_active=1 ORDER BY c.name COLLATE NOCASE
    ''' : '''
      SELECT c.*, COALESCE(v.payable_yer,0) AS gross_balance,
        COALESCE((SELECT SUM(p.total_yer) FROM purchases p WHERE p.supplier_id=c.id AND p.status='posted'),0) AS total_deal_yer
      FROM contacts c LEFT JOIN v_supplier_account_balances v ON v.contact_id=c.id
      WHERE c.is_supplier=1 AND c.is_active=1 ORDER BY c.name COLLATE NOCASE
    ''');
    return rows.map((r) {
      final m = Map<String, Object?>.from(r);
      final gross = (m['gross_balance'] as num?)?.toInt() ?? 0;
      m['account_balance_yer'] = customers ? -gross : gross;
      return m;
    }).toList();
  }

  Future<List<Map<String, Object?>>> getAccountInvoices({required bool customers, required int contactId}) async {
    final db = await _database.database;
    return db.rawQuery(customers ? '''
      SELECT id, invoice_number, invoice_date, total_yer, paid_yer, remaining_yer, 'sale' AS kind
      FROM v_sales_balances WHERE customer_id=? ORDER BY invoice_date DESC, id DESC
    ''' : '''
      SELECT id, invoice_number, invoice_date, total_yer, paid_yer, remaining_yer, 'purchase' AS kind
      FROM v_purchase_balances WHERE supplier_id=? ORDER BY invoice_date DESC, id DESC
    ''', [contactId]);
  }

  Future<List<Map<String, Object?>>> getAccountPayments({required int contactId}) async {
    final db = await _database.database;
    return db.rawQuery('''
      SELECT p.id, p.payment_date, p.amount_yer, p.payment_direction, p.method, p.notes,
        w.name AS wallet_name,
        COALESCE((SELECT GROUP_CONCAT(x.invoice_number, '، ') FROM (
          SELECT s.invoice_number FROM sale_payment_allocations a JOIN sales s ON s.id=a.sale_id WHERE a.payment_id=p.id
          UNION ALL
          SELECT pu.invoice_number FROM purchase_payment_allocations a JOIN purchases pu ON pu.id=a.purchase_id WHERE a.payment_id=p.id
        ) x), '') AS invoice_numbers
      FROM payments p LEFT JOIN wallets w ON w.id=p.wallet_id
      WHERE p.contact_id=? ORDER BY p.payment_date DESC, p.id DESC
    ''', [contactId]);
  }

  Future<List<Map<String, Object?>>> getActiveWallets() async {
    final db = await _database.database;
    return db.query('wallets', where: 'is_active=1', orderBy: 'name COLLATE NOCASE');
  }
}
