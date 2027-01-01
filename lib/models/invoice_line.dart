class InvoiceLine {
  const InvoiceLine({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPriceYer,
  }) : assert(quantity > 0),
       assert(unitPriceYer >= 0);

  final int? productId;
  final String productName;
  final double quantity;
  final int unitPriceYer;

  int get totalYer => (quantity * unitPriceYer).round();
}
