import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';
import '../models/product.dart';

/// الوصول الموحد إلى الأصناف والأقسام وحركات المخزون.
class ProductRepository {
  ProductRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  static const List<String> defaultCategories = [
    'مواد غذائية',
    'مشروبات',
    'حلويات',
    'منظفات',
  ];

  Future<void> ensureDefaultCategories() async {
    final db = await _database.database;
    final count = Sqflite.firstIntValue(await db.rawQuery(
          "SELECT COUNT(*) FROM categories WHERE category_type = 'product' AND is_active = 1",
        )) ??
        0;
    if (count != 0) return;
    await db.transaction((txn) async {
      for (final name in defaultCategories) {
        await txn.insert(
          'categories',
          {'name': name, 'category_type': 'product'},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });
  }

  Future<List<Map<String, Object?>>> getCategories() async {
    final db = await _database.database;
    return db.query(
      'categories',
      where: "category_type = 'product' AND is_active = 1",
      orderBy: 'name COLLATE NOCASE ASC',
    );
  }

  Future<int> addCategory(String name) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw ArgumentError('اسم القسم مطلوب');
    final db = await _database.database;
    return db.insert(
      'categories',
      {'name': cleanName, 'category_type': 'product'},
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  /// يعرض الأصناف الفعالة والمؤقتة، ويحسب الكمية المباعة من فواتير البيع
  /// بدلاً من تخزين رقم قابل للتعديل قد يخالف سجل الفواتير.
  Future<List<Map<String, Object?>>> getInventoryRows() async {
    final db = await _database.database;
    return db.rawQuery('''
      SELECT p.*, c.name AS category_name,
        COALESCE((
          SELECT SUM(si.quantity)
          FROM sale_items si
          JOIN sales s ON s.id = si.sale_id
          WHERE si.product_id = p.id AND s.status = 'posted'
        ), 0) + COALESCE(p.initial_sold_quantity, 0) AS sold_quantity
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      WHERE p.product_status IN ('active', 'temporary')
      ORDER BY COALESCE(c.name, 'بدون قسم') COLLATE NOCASE, p.name COLLATE NOCASE
    ''');
  }

  Future<List<Product>> getActive() => _get('active');
  Future<List<Product>> getTemporary() => _get('temporary');

  Future<List<Product>> _get(String status) async {
    final db = await _database.database;
    final rows = await db.query(
      'products',
      where: 'product_status = ?',
      whereArgs: [status],
      orderBy: 'name COLLATE NOCASE',
    );
    return rows.map(Product.fromMap).toList();
  }

  Future<int> save(Product product) async {
    final db = await _database.database;
    return db.transaction((txn) async {
      if (product.id == null) {
        final map = product.toMap()..remove('current_stock');
        final id = await txn.insert('products', map);
        if (product.currentStock != 0) {
          await txn.insert('stock_movements', {
            'product_id': id,
            'movement_type': 'opening',
            'quantity_delta': product.currentStock,
            'movement_date': DateTime.now().toIso8601String(),
            'reference_type': 'manual_opening',
            'notes': 'رصيد افتتاحي عند إنشاء الصنف',
          });
        }
        return id;
      }

      final oldRows = await txn.query(
        'products',
        columns: ['current_stock'],
        where: 'id = ?',
        whereArgs: [product.id],
        limit: 1,
      );
      if (oldRows.isEmpty) throw StateError('الصنف غير موجود');
      final oldStock = (oldRows.first['current_stock'] as num).toDouble();
      final map = product.toMap()..remove('current_stock');
      await txn.update('products', map, where: 'id = ?', whereArgs: [product.id]);
      final delta = product.currentStock - oldStock;
      if (delta != 0) {
        await txn.insert('stock_movements', {
          'product_id': product.id,
          'movement_type': delta > 0 ? 'adjustment_in' : 'adjustment_out',
          'quantity_delta': delta,
          'movement_date': DateTime.now().toIso8601String(),
          'reference_type': 'manual_adjustment',
          'notes': 'تعديل كمية الصنف من شاشة المخزون',
        });
      }
      return product.id!;
    });
  }



  /// إنشاء صنف مؤقت وفق قواعد شاشة HTML الأصلية.
  /// الاسم والقسم وسعر البيع إلزامية؛ بقية الحقول اختيارية ويمكن استكمالها لاحقاً.
  Future<int> createTemporary({
    required String name,
    required int categoryId,
    required int salePriceYer,
    double? currentStock,
    double? initialSoldQuantity,
    int? purchasePriceYer,
    double? minimumStock,
    String? imagePath,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw ArgumentError('اسم الصنف مطلوب');
    if (salePriceYer < 0) throw ArgumentError('سعر البيع غير صحيح');
    if ((currentStock ?? 0) < 0 || (initialSoldQuantity ?? 0) < 0 ||
        (purchasePriceYer ?? 0) < 0 || (minimumStock ?? 0) < 0) {
      throw ArgumentError('لا تقبل القيم السالبة');
    }

    final db = await _database.database;
    return db.transaction((txn) async {
      final category = await txn.query(
        'categories', columns: ['id'],
        where: "id = ? AND category_type = 'product' AND is_active = 1",
        whereArgs: [categoryId], limit: 1,
      );
      if (category.isEmpty) throw StateError('القسم المحدد غير موجود');

      final quantity = currentStock ?? 0;
      final id = await txn.insert('products', {
        'name': cleanName,
        'category_id': categoryId,
        'purchase_price_yer': purchasePriceYer ?? 0,
        'sale_price_yer': salePriceYer,
        'current_stock': 0,
        'minimum_stock': minimumStock ?? 0,
        'image_path': imagePath,
        'product_status': 'temporary',
        'stock_quantity_provided': currentStock == null ? 0 : 1,
        'cost_price_provided': purchasePriceYer == null ? 0 : 1,
        'minimum_stock_provided': minimumStock == null ? 0 : 1,
        'initial_sold_quantity': initialSoldQuantity ?? 0,
      });

      // المشغّل في SQLite يحدّث current_stock من حركة المخزون.
      if (quantity > 0) {
        await txn.insert('stock_movements', {
          'product_id': id,
          'movement_type': 'opening',
          'quantity_delta': quantity,
          'movement_date': DateTime.now().toIso8601String(),
          'reference_type': 'temporary_product_opening',
          'notes': 'كمية أولية عند إضافة صنف مؤقت',
        });
      }
      return id;
    });
  }

  /// ينشئ صنفاً فعّالاً برصيد صفري ليُضاف مباشرة إلى فاتورة المشتريات.
  /// تُضاف الكمية إلى المخزون لاحقاً مرة واحدة عند ترحيل الفاتورة.
  Future<int> createForPurchase({
    required String name,
    required int categoryId,
    required int purchasePriceYer,
    required int salePriceYer,
    double minimumStock = 0,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw ArgumentError('اسم الصنف مطلوب');
    if (purchasePriceYer < 0 || salePriceYer < 0 || minimumStock < 0) {
      throw ArgumentError('القيم لا يمكن أن تكون سالبة');
    }
    final db = await _database.database;
    return db.insert('products', {
      'name': cleanName,
      'category_id': categoryId,
      'purchase_price_yer': purchasePriceYer,
      'sale_price_yer': salePriceYer,
      'current_stock': 0,
      'minimum_stock': minimumStock,
      'product_status': 'active',
    });
  }

  Future<void> saveFromInventory({
    required int id,
    required String name,
    required int? categoryId,
    required double currentStock,
    required double minimumStock,
    required int purchasePriceYer,
    required int salePriceYer,
    required String? imagePath,
    required String status,
  }) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      final oldRows = await txn.query(
        'products',
        columns: ['current_stock'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (oldRows.isEmpty) throw StateError('الصنف غير موجود');
      final oldStock = (oldRows.first['current_stock'] as num).toDouble();
      await txn.update(
        'products',
        {
          'name': name.trim(),
          'category_id': categoryId,
          'purchase_price_yer': purchasePriceYer,
          'sale_price_yer': salePriceYer,
          'minimum_stock': minimumStock,
          'image_path': imagePath,
          'product_status': status,
          'stock_quantity_provided': 1,
          'cost_price_provided': purchasePriceYer > 0 ? 1 : 0,
          'minimum_stock_provided': minimumStock > 0 ? 1 : 0,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      final delta = currentStock - oldStock;
      if (delta != 0) {
        await txn.insert('stock_movements', {
          'product_id': id,
          'movement_type': delta > 0 ? 'adjustment_in' : 'adjustment_out',
          'quantity_delta': delta,
          'movement_date': DateTime.now().toIso8601String(),
          'reference_type': 'manual_adjustment',
          'notes': 'تعديل كمية الصنف من شاشة المخزون',
        });
      }
    });
  }

  /// إضافة رصيد افتتاحي أو تعديل مخزون دون إنشاء فاتورة مشتريات.
  /// المشغّل في SQLite هو الذي يحدّث current_stock؛ لذلك لا نزيده يدوياً هنا.
  Future<void> addOpeningStock({
    required int productId,
    required double quantity,
    required String date,
    String? notes,
  }) async {
    if (quantity <= 0) throw ArgumentError('الكمية يجب أن تكون أكبر من صفر');
    final db = await _database.database;
    await db.transaction((txn) async {
      final rows = await txn.query('products',
          columns: ['id'], where: 'id = ?', whereArgs: [productId], limit: 1);
      if (rows.isEmpty) throw StateError('الصنف غير موجود');
      await txn.insert('stock_movements', {
        'product_id': productId,
        'movement_type': 'opening',
        'quantity_delta': quantity,
        'movement_date': date,
        'reference_type': 'manual_opening',
        'notes': notes,
      });
    });
  }
}
