import 'package:flutter/material.dart';

import '../models/contact.dart';
import '../models/invoice_line.dart';
import 'invoice_settlement_screen.dart';
import '../repositories/contact_repository.dart';
import '../repositories/product_repository.dart';
import '../services/accounting_service.dart';
import '../utils/money.dart';

/// شاشة فاتورة المبيعات المبنية على فاتورة 1.html.
/// تحفظ الفاتورة ومخزونها محلياً عبر AccountingService داخل transaction واحدة.
class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key, this.onBack});
  final VoidCallback? onBack;

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _CartLine {
  _CartLine({required this.name, required this.price, required this.quantity,
    this.productId, this.stock = 0});
  final String name;
  final int? productId;
  int price;
  double quantity;
  final double stock;
  int get total => (price * quantity).round();
}

class _SalesScreenState extends State<SalesScreen> {
  final _products = ProductRepository();
  final _contacts = ContactRepository();
  final _accounting = AccountingService();
  final _search = TextEditingController();
  final _cart = <String, _CartLine>{};
  List<Map<String, Object?>> _categories = [];
  List<Map<String, Object?>> _productsRows = [];
  List<Contact> _customers = [];
  String _query = '';
  int? _openCategory;
  bool _loading = true;

  static const _bg = Color(0xFF121824);
  static const _card = Color(0xFF1E293B);
  static const _border = Color(0xFF334155);
  static const _green = Color(0xFF10B981);
  static const _sub = Color(0xFF94A3B8);

  int get _total => _cart.values.fold(0, (s, x) => s + x.total);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await _products.ensureDefaultCategories();
      final values = await Future.wait([
        _products.getCategories(),
        _products.getInventoryRows(),
        _contacts.getCustomers(),
      ]);
      if (!mounted) return;
      setState(() {
        _categories = values[0] as List<Map<String, Object?>>;
        _productsRows = values[1] as List<Map<String, Object?>>;
        _customers = values[2] as List<Contact>;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      _message('تعذر تحميل الأصناف: $e');
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  List<Map<String, Object?>> _categoryProducts(int? categoryId) => _productsRows.where((p) {
    final matchesCategory = categoryId == null
        ? p['category_id'] == null
        : p['category_id'] == categoryId;
    return matchesCategory && p['product_status'] == 'active' && (p['name'] as String).toLowerCase().contains(_query.toLowerCase());
  }).toList();

  void _addProduct(Map<String, Object?> p, [double qty = 1]) {
    final name = p['name'] as String;
    final id = p['id'] as int;
    final key = 'p$id';
    setState(() {
      final line = _cart[key];
      if (line == null) {
        _cart[key] = _CartLine(name: name, productId: id,
          price: (p['sale_price_yer'] as num).toInt(), quantity: qty,
          stock: (p['current_stock'] as num).toDouble());
      } else {
        line.quantity += qty;
      }
    });
  }

  void _changeQty(String key, double value) {
    setState(() {
      if (value <= 0) { _cart.remove(key); } else { _cart[key]!.quantity = value; }
    });
  }

  Future<void> _customItem() async {
    final name = TextEditingController();
    final price = TextEditingController();
    final qty = TextEditingController(text: '1');
    final result = await showDialog<List<String>>(context: context, builder: (context) => AlertDialog(
      backgroundColor: _card,
      title: const Text('إضافة صنف يدوي', style: TextStyle(color: Colors.white)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        _dialogField(name, 'اسم الصنف'), _dialogField(price, 'السعر بالريال اليمني', number: true),
        _dialogField(qty, 'الكمية', number: true),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(context, [name.text, price.text, qty.text]), child: const Text('إضافة'))],
    ));
    if (result == null) return;
    final n = result[0].trim(); final p = int.tryParse(result[1]); final q = double.tryParse(result[2]);
    if (n.isEmpty || p == null || p < 0 || q == null || q <= 0) { _message('أدخل الاسم والسعر والكمية بشكل صحيح'); return; }
    setState(() {
      final key = 'manual:${n.toLowerCase()}';
      final old = _cart[key];
      if (old == null) _cart[key] = _CartLine(name: n, price: p, quantity: q);
      else { old.price = p; old.quantity += q; }
    });
  }

  Future<void> _rechargeItem() async {
    final phone = TextEditingController();
    final type = TextEditingController();
    final amount = TextEditingController();
    final result = await showDialog<List<String>>(context: context, builder: (context) => AlertDialog(
      backgroundColor: _card, title: const Text('خدمات تعبئة الرصيد', style: TextStyle(color: Colors.white)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        _dialogField(phone, 'رقم الهاتف'), _dialogField(type, 'نوع الباقة'), _dialogField(amount, 'قيمة التعبئة بالريال', number: true),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(context, [phone.text, type.text, amount.text]), child: const Text('إضافة للفاتورة'))],
    ));
    if (result == null) return;
    final value = int.tryParse(result[2]);
    if (result[0].trim().isEmpty || result[1].trim().isEmpty || value == null || value <= 0) {
      _message('أدخل رقم الهاتف ونوع الباقة وقيمة صحيحة'); return;
    }
    final name = 'رصيد ${result[1].trim()} (${result[0].trim()})';
    setState(() => _cart['recharge:${DateTime.now().microsecondsSinceEpoch}'] = _CartLine(name: name, price: value, quantity: 1));
  }

  Widget _dialogField(TextEditingController c, String label, {bool number = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(controller: c, keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
      style: const TextStyle(color: Colors.white), decoration: InputDecoration(labelText: label, labelStyle: const TextStyle(color: _sub), filled: true, fillColor: _bg, border: const OutlineInputBorder())),
  );

  Future<void> _checkout() async {
    if (_cart.isEmpty) { _message('أضف صنفاً واحداً على الأقل.'); return; }
    final settlement = await Navigator.of(context).push<InvoiceSettlementData>(
      MaterialPageRoute(builder: (_) => InvoiceSettlementScreen(
        totalYer: _total, customers: _customers,
      )),
    );
    if (settlement == null) return;
    final invoiceTotal = _total;
    final lines = _cart.values.map((x) => InvoiceLine(productId: x.productId,
      productName: x.name, quantity: x.quantity, unitPriceYer: x.price)).toList();
    final shortage = _cart.values.any((x) => x.productId != null && x.quantity > x.stock);
    if (shortage) {
      final proceed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
        backgroundColor: _card, title: const Text('تنبيه نقص المخزون', style: TextStyle(color: Colors.white)),
        content: const Text('بعض الكميات المطلوبة أكبر من المخزون المتاح. سيتم السماح بالبيع وقد يصبح رصيد الصنف سالباً. هل تريد المتابعة؟', style: TextStyle(color: Colors.white)),
        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('مراجعة')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('متابعة البيع'))],
      ));
      if (proceed != true) return;
    }
    try {
      final now = DateTime.now();
      await _accounting.createSale(
        invoiceNumber: 'S-${now.microsecondsSinceEpoch}', invoiceDate: now.toIso8601String(),
        lines: lines, discountYer: 0, initialPaymentYer: settlement.paidYer,
        customerId: settlement.customerId, walletId: settlement.walletId,
        notes: settlement.notes,
      );
      if (!mounted) return;
      setState(_cart.clear);
      await _load();
      if (!mounted) return;
      final remaining = invoiceTotal - settlement.paidYer;
      await showDialog<void>(context: context, builder: (context) => AlertDialog(
        backgroundColor: _card,
        title: const Text('تم حفظ الفاتورة بنجاح', style: TextStyle(color: Colors.white)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _resultRow('نوع الدفع', settlement.walletId != null ? 'حوالة' : (remaining > 0 ? 'دين' : 'نقد')),
          _resultRow('اسم العميل', settlement.customerId == null ? 'عميل نقدي' : _customers.firstWhere((c) => c.id == settlement.customerId).name),
          _resultRow('المبلغ المطلوب', Money.formatYER(invoiceTotal)),
          _resultRow('المبلغ المدفوع', Money.formatYER(settlement.paidYer)),
          if (remaining > 0) _resultRow('المتبقي (دين)', Money.formatYER(remaining)),
          if (settlement.walletName != null) _resultRow('المحفظة', settlement.walletName!),
        ]),
        actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('موافق'))],
      ));
    } catch (e) { _message('تعذر حفظ الفاتورة: $e'); }
  }

  Widget _resultRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: _sub)),
      Flexible(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
    ]),
  );

  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl,
    child: Scaffold(backgroundColor: _bg, appBar: AppBar(backgroundColor: const Color(0xFF1A2332),
      title: const Text('فاتورة جديدة'), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: widget.onBack ?? () => Navigator.maybePop(context)),
      actions: [IconButton(onPressed: _customItem, icon: const Icon(Icons.add_box_outlined))]),
      body: _loading ? const Center(child: CircularProgressIndicator()) : Column(children: [
        Padding(padding: const EdgeInsets.all(12), child: TextField(controller: _search,
          onChanged: (v) => setState(() => _query = v), style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(hintText: 'بحث عن صنف...', hintStyle: const TextStyle(color: _sub), prefixIcon: const Icon(Icons.search),
            filled: true, fillColor: const Color(0xFF273549), border: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: BorderSide.none)))),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(12, 0, 12, 8), children: [
          ..._categories.map((c) {
            final id = c['id'] as int; final opened = _openCategory == id;
            final rows = _categoryProducts(id);
            if (_query.isNotEmpty && rows.isEmpty) return const SizedBox.shrink();
            return Container(margin: const EdgeInsets.only(bottom: 10), decoration: BoxDecoration(border: Border.all(color: opened ? _green : _border), borderRadius: BorderRadius.circular(9)),
              child: Column(children: [ListTile(dense: true, title: Text(c['name'] as String, style: TextStyle(color: opened ? _green : Colors.white, fontWeight: FontWeight.bold)), trailing: Icon(opened ? Icons.expand_less : Icons.expand_more, color: _sub), onTap: () => setState(() => _openCategory = opened ? null : id)),
                if (opened) Padding(padding: const EdgeInsets.all(8), child: GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: rows.length, gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 8, mainAxisSpacing: 8, childAspectRatio: .78), itemBuilder: (context, i) => _productCard(rows[i])))]));
          }),
          if (_query.isNotEmpty && _categoryProducts(null).isNotEmpty) ...[
            const Text('بدون قسم', style: TextStyle(color: Colors.white)),
            GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 3, childAspectRatio: .78, children: _categoryProducts(null).map(_productCard).toList()),
          ],
          _specialCategory('إضافة صنف جديد (يدوي)', Icons.add_circle_outline, _customItem),
          _specialCategory('خدمات تعبئة الرصيد', Icons.phone_android, _rechargeItem),
          _specialCategory('أصناف مؤقتة / غير مكتملة', Icons.inventory_2_outlined, () {},
            child: Wrap(spacing: 8, runSpacing: 8, children: _productsRows.where((p) => p['product_status'] == 'temporary' && (p['name'] as String).toLowerCase().contains(_query.toLowerCase())).map((p) => ActionChip(label: Text('${p['name']} · ${p['sale_price_yer']}'), onPressed: () => _addProduct(p))).toList())),
        ])),
        _cartPanel(),
      ])));

  Widget _productCard(Map<String, Object?> p) {
    final key = 'p${p['id']}'; final qty = _cart[key]?.quantity ?? 0;
    return Container(decoration: BoxDecoration(color: _card, border: Border.all(color: _border), borderRadius: BorderRadius.circular(10)),
      child: Column(children: [Expanded(child: Stack(fit: StackFit.expand, children: [
        if (p['image_path'] != null && (p['image_path'] as String).isNotEmpty) Image.asset(p['image_path'] as String, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.inventory_2, color: _sub)) else const Icon(Icons.inventory_2, color: _sub, size: 34),
        Positioned(bottom: 4, left: 4, right: 4, child: Container(color: Colors.black54, padding: const EdgeInsets.all(3), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p['name'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)), Text(Money.formatYER((p['sale_price_yer'] as num).toInt()), style: const TextStyle(color: Color(0xFF4ADE80), fontSize: 10))]))),
      ])), Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [IconButton(constraints: const BoxConstraints(), padding: EdgeInsets.zero, onPressed: () => _addProduct(p), icon: const Icon(Icons.add, color: _green, size: 20)), Text('$qty', style: const TextStyle(color: Colors.white)), IconButton(constraints: const BoxConstraints(), padding: EdgeInsets.zero, onPressed: () => _changeQty(key, qty - 1), icon: const Icon(Icons.remove, color: _sub, size: 20))])])));
  }

  Widget _specialCategory(String title, IconData icon, VoidCallback action, {Widget? child}) => Container(
    margin: const EdgeInsets.only(bottom: 10), decoration: BoxDecoration(color: const Color(0xFF182232), border: Border.all(color: _border), borderRadius: BorderRadius.circular(9)),
    child: Column(children: [ListTile(dense: true, leading: Icon(icon, color: _green), title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)), trailing: const Icon(Icons.chevron_left, color: _sub), onTap: action), if (child != null) Padding(padding: const EdgeInsets.all(10), child: child)]));

  Widget _cartPanel() => Container(constraints: const BoxConstraints(maxHeight: 230), decoration: const BoxDecoration(color: Color(0xEE121824), border: Border(top: BorderSide(color: _border)), borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    child: Column(children: [const Padding(padding: EdgeInsets.all(8), child: Row(children: [Expanded(child: Text('الصنف', style: TextStyle(color: _sub))), Text('الكمية       السعر       الإجمالي', style: TextStyle(color: _sub, fontSize: 11))])),
      Expanded(child: _cart.isEmpty ? const Center(child: Text('لم تتم إضافة أصناف', style: TextStyle(color: _sub))) : ListView(children: _cart.entries.map((entry) { final x = entry.value; return ListTile(dense: true, title: Text(x.name, style: const TextStyle(color: Colors.white, fontSize: 12)), subtitle: Text('${x.quantity} × ${Money.formatYER(x.price)}', style: const TextStyle(color: _sub, fontSize: 11)), trailing: Row(mainAxisSize: MainAxisSize.min, children: [IconButton(constraints: const BoxConstraints(), padding: EdgeInsets.zero, onPressed: () => _changeQty(entry.key, x.quantity - 1), icon: const Icon(Icons.remove_circle_outline, color: _sub, size: 18)), Text('${x.quantity}', style: const TextStyle(color: Colors.white, fontSize: 11)), IconButton(constraints: const BoxConstraints(), padding: EdgeInsets.zero, onPressed: () => _changeQty(entry.key, x.quantity + 1), icon: const Icon(Icons.add_circle_outline, color: _green, size: 18)), Text(Money.formatYER(x.total), style: const TextStyle(color: _green, fontSize: 11)), IconButton(onPressed: () => _changeQty(entry.key, 0), icon: const Icon(Icons.close, color: Colors.red, size: 18))])); }).toList())),
      Container(color: const Color(0xFF0A0F1A), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [FilledButton(onPressed: _checkout, style: FilledButton.styleFrom(backgroundColor: _green), child: const Text('حفظ الفاتورة')), Column(crossAxisAlignment: CrossAxisAlignment.end, children: [const Text('الإجمالي الكلي', style: TextStyle(color: _sub, fontSize: 11)), Text(Money.formatYER(_total), style: const TextStyle(color: Color(0xFF4ADE80), fontWeight: FontWeight.bold))])]))
    ]);
}

