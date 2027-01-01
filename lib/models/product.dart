class Product {
  const Product({
    this.id,
    required this.name,
    this.categoryId,
    this.purchasePriceYer = 0,
    this.salePriceYer = 0,
    this.currentStock = 0,
    this.minimumStock = 0,
    this.imagePath,
    this.status = 'active',
    this.notes,
  });

  final int? id;
  final String name;
  final int? categoryId;
  final int purchasePriceYer;
  final int salePriceYer;
  final double currentStock;
  final double minimumStock;
  final String? imagePath;
  /// temporary أو active أو archived
  final String status;
  final String? notes;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'category_id': categoryId,
        'purchase_price_yer': purchasePriceYer,
        'sale_price_yer': salePriceYer,
        'current_stock': currentStock,
        'minimum_stock': minimumStock,
        'image_path': imagePath,
        'product_status': status,
        'notes': notes,
      };

  factory Product.fromMap(Map<String, Object?> map) => Product(
        id: map['id'] as int?,
        name: map['name'] as String,
        categoryId: map['category_id'] as int?,
        purchasePriceYer: map['purchase_price_yer'] as int? ?? 0,
        salePriceYer: map['sale_price_yer'] as int? ?? 0,
        currentStock: (map['current_stock'] as num?)?.toDouble() ?? 0,
        minimumStock: (map['minimum_stock'] as num?)?.toDouble() ?? 0,
        imagePath: map['image_path'] as String?,
        status: map['product_status'] as String? ?? 'active',
        notes: map['notes'] as String?,
      );
}
