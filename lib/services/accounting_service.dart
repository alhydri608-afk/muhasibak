import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';
import '../models/invoice_line.dart';

class SaleResult {
  const SaleResult({required this.saleId, required this.stockWarning});
  final int saleId;
  final bool stockWarning;
}

class AccountingService {
  AccountingService({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;
  final AppDatabase _database;

  /// ينشئ فاتورة مبيعات. إذا بقي مبلغ غير مدفوع، يجب ربط الفاتورة بعميل.
  /// يسمح بنقص المخزون؛ وتعيد النتيجة تحذيراً ليعرضه التطبيق للمستخدم.
  Future<SaleResult> createSale({
    required String invoiceNumber,
    required String invoiceDate,
    required List<InvoiceLine> lines,
    required int discountYer,
    required int initialPaymentYer,
    int? customerId,
    int? walletId,
    String? notes,
  }) async {
    if (lines.isEmpty) throw ArgumentError('لا يمكن حفظ فاتورة بلا أصناف');
    if (discountYer < 0 || initialPaymentYer < 0) {
      throw ArgumentError('المبالغ لا يمكن أن تكون سالبة');
    }
    final subtotal = lines.fold<int>(0, (sum, line) => sum + line.totalYer);
    if (discountYer > subtotal) throw ArgumentError('الخصم أكبر من إجمالي الفاتورة');
    final total = subtotal - discountYer;
    if (initialPaymentYer > total) throw ArgumentError('المدفوع أكبر من إجمالي الفاتورة');
    if (initialPaymentYer < total && customerId == null) {
      throw ArgumentError('يجب اختيار العميل عند وجود مبلغ متبقٍ حتى يُسجل كدين');
    }

    final db = await _database.database;
    return db.transaction((txn) async {
      var stockWarning = false;
      for (final line in lines) {
        if (line.productId == null) continue;
        final rows = await txn.query('products',
            columns: ['current_stock'], where: 'id = ?', whereArgs: [line.productId], limit: 1);
        if (rows.isEmpty) throw StateError('الصنف ${line.productName} غير موجود');
        final available = (rows.first['current_stock'] as num).toDouble();
        if (line.quantity > available) stockWarning = true;
      }

      final saleId = await txn.insert('sales', {
        'invoice_number': invoiceNumber,
        'customer_id': customerId,
        'invoice_date': invoiceDate,
        'subtotal_yer': subtotal,
        'discount_yer': discountYer,
        'total_yer': total,
        'notes': notes,
        'status': 'posted',
      });

      for (final line in lines) {
        await txn.insert('sale_items', {
          'sale_id': saleId,
          'product_id': line.productId,
          'product_name_snapshot': line.productName,
          'quantity': line.quantity,
          'unit_price_yer': line.unitPriceYer,
          'line_total_yer': line.totalYer,
        });
        if (line.productId != null) {
          await txn.insert('stock_movements', {
            'product_id': line.productId,
            'movement_type': 'sale',
            'quantity_delta': -line.quantity,
            'movement_date': invoiceDate,
            'reference_type': 'sale',
            'reference_id': saleId,
            'notes': 'فاتورة مبيعات $invoiceNumber',
          });
        }
      }

      if (initialPaymentYer > 0) {
        final paymentId = await txn.insert('payments', {
          'contact_id': customerId,
          'payment_direction': 'in',
          'payment_date': invoiceDate,
          'amount_yer': initialPaymentYer,
          'wallet_id': walletId,
          'method': 'invoice_initial_payment',
          'notes': 'دفعة عند إنشاء الفاتورة $invoiceNumber',
        });
        await txn.insert('sale_payment_allocations', {
          'payment_id': paymentId,
          'sale_id': saleId,
          'allocated_yer': initialPaymentYer,
        });
      }
      return SaleResult(saleId: saleId, stockWarning: stockWarning);
    });
  }

  /// ينشئ فاتورة مشتريات ويزيد المخزون. المتبقي يتطلب ربط الفاتورة بمورد.
  Future<int> createPurchase({
    required String invoiceNumber,
    required String invoiceDate,
    required List<InvoiceLine> lines,
    required int discountYer,
    required int initialPaymentYer,
    int? supplierId,
    int? walletId,
    String? notes,
  }) async {
    if (lines.isEmpty) throw ArgumentError('لا يمكن حفظ فاتورة بلا أصناف');
    if (discountYer < 0 || initialPaymentYer < 0) {
      throw ArgumentError('المبالغ لا يمكن أن تكون سالبة');
    }
    final subtotal = lines.fold<int>(0, (sum, line) => sum + line.totalYer);
    if (discountYer > subtotal) throw ArgumentError('الخصم أكبر من إجمالي الفاتورة');
    final total = subtotal - discountYer;
    if (initialPaymentYer > total) throw ArgumentError('المدفوع أكبر من إجمالي الفاتورة');
    if (initialPaymentYer < total && supplierId == null) {
      throw ArgumentError('يجب اختيار المورد عند وجود مبلغ متبقٍ');
    }

    final db = await _database.database;
    return db.transaction((txn) async {
      final purchaseId = await txn.insert('purchases', {
        'invoice_number': invoiceNumber,
        'supplier_id': supplierId,
        'invoice_date': invoiceDate,
        'subtotal_yer': subtotal,
        'discount_yer': discountYer,
        'total_yer': total,
        'notes': notes,
        'status': 'posted',
      });
      for (final line in lines) {
        if (line.productId == null) {
          throw ArgumentError('كل صنف في فاتورة المشتريات يجب ربطه بصنف في المخزون');
        }
        final exists = await txn.query('products',
            columns: ['id'], where: 'id = ?', whereArgs: [line.productId], limit: 1);
        if (exists.isEmpty) throw StateError('الصنف ${line.productName} غير موجود');
        await txn.insert('purchase_items', {
          'purchase_id': purchaseId,
          'product_id': line.productId,
          'product_name_snapshot': line.productName,
          'quantity': line.quantity,
          'unit_cost_yer': line.unitPriceYer,
          'line_total_yer': line.totalYer,
        });
        await txn.update('products', {
          'purchase_price_yer': line.unitPriceYer,
          'updated_at': DateTime.now().toIso8601String(),
        }, where: 'id = ?', whereArgs: [line.productId]);
        await txn.insert('stock_movements', {
          'product_id': line.productId,
          'movement_type': 'purchase',
          'quantity_delta': line.quantity,
          'movement_date': invoiceDate,
          'reference_type': 'purchase',
          'reference_id': purchaseId,
          'notes': 'فاتورة مشتريات $invoiceNumber',
        });
      }
      if (initialPaymentYer > 0) {
        final paymentId = await txn.insert('payments', {
          'contact_id': supplierId,
          'payment_direction': 'out',
          'payment_date': invoiceDate,
          'amount_yer': initialPaymentYer,
          'wallet_id': walletId,
          'method': 'invoice_initial_payment',
          'notes': 'دفعة عند إنشاء فاتورة المشتريات $invoiceNumber',
        });
        await txn.insert('purchase_payment_allocations', {
          'payment_id': paymentId,
          'purchase_id': purchaseId,
          'allocated_yer': initialPaymentYer,
        });
      }
      return purchaseId;
    });
  }

  /// تسجيل دفعة لاحقة من حساب العميل مع اختيار فاتورة بعينها.
  Future<int> recordCustomerPayment({
    required int customerId,
    required int saleId,
    required int amountYer,
    required String paymentDate,
    int? walletId,
    String? notes,
  }) async {
    return _recordAllocatedPayment(
      contactId: customerId,
      invoiceId: saleId,
      amountYer: amountYer,
      paymentDate: paymentDate,
      walletId: walletId,
      notes: notes,
      direction: 'in',
      allocationTable: 'sale_payment_allocations',
      invoiceTable: 'v_sales_balances',
    );
  }

  /// تسجيل دفعة للمورد من حسابه مع اختيار فاتورة مشتريات بعينها.
  Future<int> recordSupplierPayment({
    required int supplierId,
    required int purchaseId,
    required int amountYer,
    required String paymentDate,
    int? walletId,
    String? notes,
  }) async {
    return _recordAllocatedPayment(
      contactId: supplierId,
      invoiceId: purchaseId,
      amountYer: amountYer,
      paymentDate: paymentDate,
      walletId: walletId,
      notes: notes,
      direction: 'out',
      allocationTable: 'purchase_payment_allocations',
      invoiceTable: 'v_purchase_balances',
    );
  }

  Future<int> _recordAllocatedPayment({
    required int contactId,
    required int invoiceId,
    required int amountYer,
    required String paymentDate,
    required String direction,
    required String allocationTable,
    required String invoiceTable,
    int? walletId,
    String? notes,
  }) async {
    if (amountYer <= 0) throw ArgumentError('مبلغ الدفعة يجب أن يكون أكبر من صفر');
    final db = await _database.database;
    return db.transaction((txn) async {
      final invoiceRows = await txn.query(invoiceTable,
          where: 'id = ?', whereArgs: [invoiceId], limit: 1);
      if (invoiceRows.isEmpty) throw StateError('الفاتورة غير موجودة أو ملغاة');
      final invoice = invoiceRows.first;
      final expectedContact = direction == 'in' ? invoice['customer_id'] : invoice['supplier_id'];
      if (expectedContact != contactId) throw StateError('الفاتورة لا تخص هذا الحساب');
      final remaining = (invoice['remaining_yer'] as num).toInt();
      if (amountYer > remaining) throw ArgumentError('مبلغ الدفعة أكبر من المتبقي على الفاتورة');

      final paymentId = await txn.insert('payments', {
        'contact_id': contactId,
        'payment_direction': direction,
        'payment_date': paymentDate,
        'amount_yer': amountYer,
        'wallet_id': walletId,
        'method': 'manual_account_payment',
        'notes': notes,
      });
      await txn.insert(allocationTable, {
        'payment_id': paymentId,
        (direction == 'in' ? 'sale_id' : 'purchase_id'): invoiceId,
        'allocated_yer': amountYer,
      });
      return paymentId;
    });
  }
}
