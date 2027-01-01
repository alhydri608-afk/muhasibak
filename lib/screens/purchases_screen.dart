import 'package:flutter/material.dart';

import '../models/contact.dart';
import '../models/invoice_line.dart';
import '../repositories/contact_repository.dart';
import '../repositories/product_repository.dart';
import '../repositories/purchase_repository.dart';
import '../services/accounting_service.dart';
import '../utils/money.dart';

/// شاشة المشتريات: قائمة الفواتير، إنشاء فاتورة، اختيار الأصناف، والأصناف بلا فاتورة.
class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({super.key, this.onBack});
  final VoidCallback? onBack;

  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchaseLine {
  _PurchaseLine({required this.id, required this.name, required this.quantity, required this.cost});
  final int id;
  final String name;
  double quantity;
  int cost;
  int get total => (quantity * cost).round();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  static const bg = Color(0xFF121824);
  static const card = Color(0xFF1E293B);
  static const border = Color(0xFF334155);
  static const green = Color(0xFF10B981);
  static const blue = Color(0xFF2563EB);
  static const red = Color(0xFFEF4444);
  static const sub = Color(0xFF94A3B8);

  final _purchaseRepo = PurchaseRepository();
  final _contactRepo = ContactRepository();
  final _productRepo = ProductRepository();
  final _accounting = AccountingService();
  final _search = TextEditingController();
  final _noInvoiceSearch = TextEditingController();
  final _paid = TextEditingController(text: '0');
  final _notes = TextEditingController();
  List<Map<String, Object?>> _invoices = [];
  List<Map<String, Object?>> _products = [];
  List<Map<String, Object?>> _categories = [];
  List<Contact> _suppliers = [];
  List<Map<String, Object?>> _noInvoice = [];
  final List<_PurchaseLine> _lines = [];
  int? _supplierId;
  DateTime _date = DateTime.now();
  String _period = 'all';
  String _query = '';
  bool _loading = true;
  bool _saving = false;
  bool _showForm = false;
  bool _showNoInvoice = false;

  int get _total => _lines.fold(0, (sum, line) => sum + line.total);
  int get _paidAmount => int.tryParse(_paid.text.trim()) ?? -1;
  int get _remaining => _total - (_paidAmount < 0 ? 0 : _paidAmount);

  @override
  void initState() {
    super.initState();
    _paid.addListener(_refresh);
    _load();
  }

  @override
  void dispose() {
    _search.dispose(); _noInvoiceSearch.dispose(); _paid.dispose(); _notes.dispose();
    super.dispose();
  }

  void _refresh() { if (mounted) setState(() {}); }
  void _msg(String s) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s))); }

  Future<void> _load() async {
    try {
      await _productRepo.ensureDefaultCategories();
      final results = await Future.wait([
        _purchaseRepo.getPurchases(), _productRepo.getInventoryRows(),
        _productRepo.getCategories(), _contactRepo.getSuppliers(),
        _purchaseRepo.getProductsWithoutPurchase(),
      ]);
      if (!mounted) return;
      setState(() {
        _invoices = results[0] as List<Map<String, Object?>>;
        _products = (results[1] as List<Map<String, Object?>>).where((p) => p['product_status'] == 'active').toList();
        _categories = results[2] as List<Map<String, Object?>>;
        _suppliers = results[3] as List<Contact>;
        _noInvoice = results[4] as List<Map<String, Object?>>;
        _loading = false;
      });
    } catch (e) { if (mounted) setState(() => _loading = false); _msg('تعذر تحميل بيانات المشتريات: $e'); }
  }

  List<Map<String, Object?>> get _filteredInvoices {
    final now = DateTime.now();
    return _invoices.where((row) {
      final supplier = (row['supplier_name'] ?? 'مورد غير محدد').toString().toLowerCase();
      if (!supplier.contains(_query.toLowerCase())) return false;
      final date = DateTime.tryParse(row['invoice_date'].toString());
      if (date == null || _period == 'all') return true;
      if (_period == 'daily') return date.year == now.year && date.month == now.month && date.day == now.day;
      if (_period == 'weekly') return !date.isBefore(now.subtract(const Duration(days: 7)));
      if (_period == 'monthly') return date.year == now.year && date.month == now.month;
      return true;
    }).toList();
  }

  void _newInvoice() {
    setState(() {
      _lines.clear(); _supplierId = null; _date = DateTime.now();
      _paid.text = '0'; _notes.clear(); _showNoInvoice = false; _showForm = true;
    });
  }

  void _addProduct(Map<String, Object?> p) {
    final id = p['id'] as int;
    setState(() {
      final index = _lines.indexWhere((x) => x.id == id);
      if (index >= 0) { _lines[index].quantity += 1; }
      else { _lines.add(_PurchaseLine(id: id, name: p['name'].toString(), quantity: 1, cost: (p['purchase_price_yer'] as num).toInt())); }
    });
  }

  Future<void> _chooseProducts() async {
    final search = TextEditingController();
      await showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: card,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setModal) {
        final q = search.text.toLowerCase();
        final filtered = _products.where((p) => p['name'].toString().toLowerCase().contains(q) || (p['category_name'] ?? '').toString().toLowerCase().contains(q)).toList();
        return Directionality(textDirection: TextDirection.rtl, child: SafeArea(child: SizedBox(height: MediaQuery.of(ctx).size.height * .82,
          child: Column(children: [
            Padding(padding: const EdgeInsets.all(14), child: Row(children: [const Expanded(child: Text('اختيار أصناف من المخزون', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17))), IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close, color: Colors.white))])),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: TextField(controller: search, onChanged: (_) => setModal(() {}), style: const TextStyle(color: Colors.white), decoration: _dec('بحث عن صنف أو قسم', Icons.search))),
            Expanded(child: ListView(children: _categories.map((cat) {
              final id = cat['id'] as int;
              final rows = filtered.where((p) => p['category_id'] == id).toList();
              if (rows.isEmpty) return const SizedBox.shrink();
              final expanded = q.isNotEmpty || selectedCategory.contains(id);
              return ExpansionTile(key: ValueKey('cat$id'), initiallyExpanded: expanded, collapsedIconColor: sub, iconColor: green,
                title: Text('${cat['name']} (${rows.length})', style: const TextStyle(color: Colors.white)),
                children: rows.map((p) { final count = _lines.where((l) => l.id == p['id']).fold<double>(0, (a, l) => a + l.quantity);
                  return ListTile(title: Text(p['name'].toString(), style: const TextStyle(color: Colors.white)), subtitle: Text('التكلفة: ${Money.formatYER((p['purchase_price_yer'] as num).toInt())}  |  المخزون: ${p['current_stock']}', style: const TextStyle(color: sub, fontSize: 12)), trailing: Row(mainAxisSize: MainAxisSize.min, children: [if (count > 0) Text('×$count ', style: const TextStyle(color: green)), IconButton(onPressed: () { _addProduct(p); setModal(() {}); }, icon: const Icon(Icons.add_circle, color: green))]));
                }).toList());
            }).toList())),
            Padding(padding: const EdgeInsets.all(12), child: SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق وتم')))),
          ]))));
      }));
    search.dispose();
  }

  Future<void> _addNewProduct() async {
    final name = TextEditingController();
    final cost = TextEditingController();
    final sale = TextEditingController();
    final minimum = TextEditingController();
    int? categoryId = _categories.isEmpty ? null : _categories.first['id'] as int;
    bool newCategory = false;
    final newCategoryName = TextEditingController();
    final result = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
      backgroundColor: card, title: const Text('إضافة صنف جديد', style: TextStyle(color: Colors.white)),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        _textField(name, 'اسم الصنف *'), const SizedBox(height: 9),
        DropdownButtonFormField<int>(value: categoryId, dropdownColor: card, decoration: _dec('القسم *'), items: [
          ..._categories.map((c) => DropdownMenuItem(value: c['id'] as int, child: Text(c['name'].toString()))),
          const DropdownMenuItem<int>(value: -1, child: Text('+ قسم جديد')),
        ], onChanged: (v) => setDialog(() { newCategory = v == -1; if (!newCategory) categoryId = v; })),
        if (newCategory) ...[const SizedBox(height: 9), _textField(newCategoryName, 'اسم القسم الجديد *')],
        const SizedBox(height: 9), _textField(cost, 'سعر التكلفة للوحدة *', numeric: true),
        const SizedBox(height: 9), _textField(sale, 'سعر البيع للوحدة *', numeric: true),
        const SizedBox(height: 9), _textField(minimum, 'الحد الأدنى (اختياري)', numeric: true),
        const SizedBox(height: 8), const Text('سيُنشأ الصنف برصيد صفر، ثم تُضاف كميته مرة واحدة عند حفظ فاتورة الشراء.', style: TextStyle(color: sub, fontSize: 12)),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إضافة للفاتورة'))],
    )));
    if (result != true) return;
    try {
      final costValue = int.tryParse(cost.text.trim()); final saleValue = int.tryParse(sale.text.trim());
      final minValue = minimum.text.trim().isEmpty ? 0.0 : double.tryParse(minimum.text.trim());
      if (name.text.trim().isEmpty || costValue == null || costValue < 0 || saleValue == null || saleValue < 0 || minValue == null || minValue < 0) throw ArgumentError('أكمل الاسم والأسعار بقيم صحيحة.');
      if (newCategory) {
        final categoryName = newCategoryName.text.trim();
        if (categoryName.isEmpty) throw ArgumentError('اسم القسم الجديد مطلوب.');
        categoryId = await _productRepo.addCategory(categoryName);
      }
      if (categoryId == null) throw ArgumentError('اختر قسماً للصنف.');
      final id = await _productRepo.createForPurchase(name: name.text, categoryId: categoryId!, purchasePriceYer: costValue, salePriceYer: saleValue, minimumStock: minValue);
      setState(() => _lines.add(_PurchaseLine(id: id, name: name.text.trim(), quantity: 1, cost: costValue)));
      await _load();
      _msg('أُضيف الصنف إلى الفاتورة. أدخل الكمية المطلوبة في جدول الفاتورة.');
    } catch (e) { _msg(e.toString().replaceFirst('ArgumentError: ', '')); }
  }

  Future<void> _saveInvoice() async {
    if (_lines.isEmpty) { _msg('لا يمكن حفظ فاتورة فارغة بدون أصناف.'); return; }
    if (_supplierId == null) { _msg('اختر المورد من قائمة الموردين المسجلين.'); return; }
    if (_paidAmount < 0 || _paidAmount > _total) { _msg('المبلغ المدفوع غير صحيح أو أكبر من الإجمالي.'); return; }
    setState(() => _saving = true);
    try {
      final now = _date;
      final outstandingAtSave = _remaining;
      final number = 'P-${now.microsecondsSinceEpoch}';
      await _accounting.createPurchase(
        invoiceNumber: number,
        invoiceDate: DateTime(now.year, now.month, now.day).toIso8601String(),
        lines: _lines.map((l) => InvoiceLine(productId: l.id, productName: l.name, quantity: l.quantity, unitPriceYer: l.cost)).toList(),
        discountYer: 0, initialPaymentYer: _paidAmount, supplierId: _supplierId,
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      );
      if (!mounted) return;
      setState(() { _saving = false; _showForm = false; _lines.clear(); });
      await _load();
      _msg(outstandingAtSave > 0 ? 'تم حفظ فاتورة المشتريات وتسجيل المتبقي في حساب المورد.' : 'تم حفظ فاتورة المشتريات وتحديث المخزون.');
    } catch (e) { if (mounted) setState(() => _saving = false); _msg('تعذر حفظ الفاتورة: $e'); }
  }

  Future<void> _showInvoice(Map<String, Object?> invoice) async {
    final id = invoice['id'] as int;
    final items = await _purchaseRepo.getPurchaseItems(id);
    if (!mounted) return;
    final remaining = (invoice['remaining_yer'] as num).toInt();
    await showModalBottomSheet<void>(context: context, backgroundColor: card, isScrollControlled: true,
      builder: (ctx) => Directionality(textDirection: TextDirection.rtl, child: SafeArea(child: Padding(padding: const EdgeInsets.all(18), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('فاتورة ${invoice['invoice_number']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17)),
        const SizedBox(height: 6), Text('المورد: ${invoice['supplier_name'] ?? 'غير محدد'}', style: const TextStyle(color: sub)),
        Text('التاريخ: ${invoice['invoice_date']}', style: const TextStyle(color: sub)), const Divider(color: border),
        ...items.map((item) => ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(item['product_name_snapshot'].toString(), style: const TextStyle(color: Colors.white)), subtitle: Text('${item['quantity']} × ${Money.formatYER((item['unit_cost_yer'] as num).toInt())}', style: const TextStyle(color: sub)), trailing: Text(Money.formatYER((item['line_total_yer'] as num).toInt()), style: const TextStyle(color: green)))),
        const Divider(color: border), _summary('الإجمالي', (invoice['total_yer'] as num).toInt()), _summary('المدفوع', (invoice['paid_yer'] as num).toInt()),
        _summary('المتبقي', remaining, danger: remaining > 0), const SizedBox(height: 10),
        if (remaining > 0) const Text('تُسدد الدفعات اللاحقة يدوياً من قسم حسابات الموردين باختيار هذه الفاتورة.', style: TextStyle(color: sub, fontSize: 12)),
        const SizedBox(height: 10), FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
      ])))));
  }

  Widget _summary(String label, int value, {bool danger = false}) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [Expanded(child: Text(label, style: const TextStyle(color: sub))), Text(Money.formatYER(value), style: TextStyle(color: danger ? red : green, fontWeight: FontWeight.bold))]));

  InputDecoration _dec(String label, [IconData? icon]) => InputDecoration(labelText: label, labelStyle: const TextStyle(color: sub, fontSize: 13), prefixIcon: icon == null ? null : Icon(icon, color: sub), filled: true, fillColor: const Color(0xFF0F172A), border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: border)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: border)));
  Widget _textField(TextEditingController c, String label, {bool numeric = false}) => TextField(controller: c, keyboardType: numeric ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text, style: const TextStyle(color: Colors.white), decoration: _dec(label));

  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    backgroundColor: bg,
    appBar: AppBar(backgroundColor: const Color(0xFF1A2332), title: Text(_showForm ? 'فاتورة مشتريات' : (_showNoInvoice ? 'أصناف بدون فاتورة مشتريات' : 'فواتير المشتريات'), style: const TextStyle(fontSize: 17)),
      leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () { if (_showForm || _showNoInvoice) setState(() { _showForm = false; _showNoInvoice = false; _noInvoiceSearch.clear(); }); else { if (widget.onBack != null) { widget.onBack!(); } else { Navigator.maybePop(context); } } }),
      actions: [if (_showForm) IconButton(onPressed: _addNewProduct, icon: const Icon(Icons.add_box_outlined), tooltip: 'صنف جديد')]),
    body: _loading ? const Center(child: CircularProgressIndicator()) : _showForm ? _form() : _showNoInvoice ? _noInvoiceView() : _listView(),
    floatingActionButton: (!_showForm && !_showNoInvoice) ? FloatingActionButton(backgroundColor: green, onPressed: _newInvoice, child: const Icon(Icons.add, color: Colors.white)) : null,
  ));

  Widget _listView() => Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(14, 12, 14, 8), child: Row(children: [Expanded(child: TextField(controller: _search, onChanged: (v) => setState(() => _query = v), style: const TextStyle(color: Colors.white), decoration: _dec('بحث باسم المورد', Icons.search))), const SizedBox(width: 8), DropdownButton<String>(value: _period, dropdownColor: card, underline: const SizedBox(), style: const TextStyle(color: Colors.white), items: const [DropdownMenuItem(value: 'all', child: Text('الكل')), DropdownMenuItem(value: 'daily', child: Text('يومي')), DropdownMenuItem(value: 'weekly', child: Text('أسبوعي')), DropdownMenuItem(value: 'monthly', child: Text('شهري'))], onChanged: (v) => setState(() => _period = v ?? 'all'))])),
    InkWell(onTap: () => setState(() => _showNoInvoice = true), child: Container(margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 5), padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: const Color(0xFF182232), border: Border.all(color: border), borderRadius: BorderRadius.circular(9)), child: const Row(children: [Icon(Icons.file_present, color: Color(0xFFF59E0B)), SizedBox(width: 9), Expanded(child: Text('أصناف بدون فاتورة مشتريات', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))), Icon(Icons.chevron_left, color: sub)]))),
    Expanded(child: _filteredInvoices.isEmpty ? const Center(child: Text('لا توجد فواتير مشتريات', style: TextStyle(color: sub))) : ListView.builder(padding: const EdgeInsets.all(14), itemCount: _filteredInvoices.length, itemBuilder: (ctx, i) {
      final row = _filteredInvoices[i]; final debt = (row['remaining_yer'] as num).toInt() > 0;
      return Card(color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11), side: const BorderSide(color: border)), child: ListTile(onTap: () => _showInvoice(row), title: Text(row['supplier_name']?.toString() ?? 'مورد غير محدد', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)), subtitle: Text('${row['invoice_date']}  •  ${row['invoice_number']}', style: const TextStyle(color: sub, fontSize: 12)), trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [Text(Money.formatYER((row['total_yer'] as num).toInt()), style: const TextStyle(color: Color(0xFF4ADE80), fontWeight: FontWeight.bold)), if (debt) const Text('آجل / دين', style: TextStyle(color: red, fontSize: 11))])));
    })),
  ]);

  Widget _form() => Column(children: [Expanded(child: ListView(padding: const EdgeInsets.all(14), children: [
    DropdownButtonFormField<int>(value: _supplierId, isExpanded: true, dropdownColor: card, style: const TextStyle(color: Colors.white), decoration: _dec('اسم المورد *'), items: _suppliers.map((s) => DropdownMenuItem(value: s.id!, child: Text(s.name))).toList(), onChanged: (v) => setState(() => _supplierId = v)),
    if (_suppliers.isEmpty) const Padding(padding: EdgeInsets.only(top: 6), child: Text('لا يوجد موردون مسجلون. أضف المورد أولاً من قسم العملاء والموردين.', style: TextStyle(color: Color(0xFFF59E0B), fontSize: 12))),
    const SizedBox(height: 12), Row(children: [const Expanded(child: Text('تاريخ الفاتورة', style: TextStyle(color: sub))), TextButton.icon(onPressed: () async { final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime(2100), builder: (c, child) => Theme(data: ThemeData.dark(), child: child!)); if (d != null) setState(() => _date = d); }, icon: const Icon(Icons.calendar_month), label: Text('${_date.year}-${_date.month.toString().padLeft(2,'0')}-${_date.day.toString().padLeft(2,'0')}'))]),
    const SizedBox(height: 8), OutlinedButton.icon(onPressed: _chooseProducts, icon: const Icon(Icons.inventory_2), label: const Text('اختر من أقسام المخزون'), style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: blue), padding: const EdgeInsets.all(13))),
    const SizedBox(height: 12), Container(decoration: BoxDecoration(color: card, border: Border.all(color: border), borderRadius: BorderRadius.circular(9)), child: Column(children: [Container(padding: const EdgeInsets.all(10), child: const Row(children: [Expanded(flex: 4, child: Text('الصنف', style: TextStyle(color: sub))), Expanded(child: Text('الكمية', style: TextStyle(color: sub))), Expanded(child: Text('السعر', style: TextStyle(color: sub))), Expanded(child: Text('الإجمالي', style: TextStyle(color: sub)))])), const Divider(height: 1, color: border),
      if (_lines.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('لم تتم إضافة أصناف للفاتورة', style: TextStyle(color: sub))),
      ..._lines.asMap().entries.map((entry) { final i = entry.key; final l = entry.value; return Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), child: Row(children: [Expanded(flex: 4, child: Text(l.name, style: const TextStyle(color: Colors.white, fontSize: 12))), Expanded(child: SizedBox(width: 52, child: TextFormField(initialValue: l.quantity.toString(), keyboardType: const TextInputType.numberWithOptions(decimal: true), style: const TextStyle(color: Colors.white, fontSize: 12), decoration: const InputDecoration(isDense: true), onChanged: (v) { final n = double.tryParse(v); if (n != null && n > 0) setState(() => l.quantity = n); }))), Expanded(child: Text(Money.formatYER(l.cost), style: const TextStyle(color: sub, fontSize: 11))), Expanded(child: Text(Money.formatYER(l.total), style: const TextStyle(color: green, fontSize: 11))), IconButton(onPressed: () => setState(() => _lines.removeAt(i)), icon: const Icon(Icons.delete_outline, color: red, size: 19))])); }),
    ])),
    const SizedBox(height: 12), _summary('الإجمالي الكلي', _total), const SizedBox(height: 10),
    _textField(_paid, 'المبلغ المدفوع الآن'), const SizedBox(height: 8), _summary('المتبقي', _remaining < 0 ? 0 : _remaining, danger: _remaining > 0), const SizedBox(height: 10), _textField(_notes, 'ملاحظة (اختياري)'),
    const SizedBox(height: 10), const Text('إذا بقي مبلغ غير مدفوع، يُسجل في حساب المورد، وتُسدد الدفعات اللاحقة من قسم حسابات الموردين يدوياً باختيار الفاتورة.', style: TextStyle(color: sub, fontSize: 12)),
  ])), Container(padding: const EdgeInsets.all(14), decoration: const BoxDecoration(color: Color(0xFF1A2332), border: Border(top: BorderSide(color: border))), child: SizedBox(width: double.infinity, child: FilledButton(onPressed: _saving ? null : _saveInvoice, style: FilledButton.styleFrom(backgroundColor: green, padding: const EdgeInsets.all(14)), child: _saving ? const CircularProgressIndicator() : const Text('حفظ الفاتورة وتحديث المخزون'))))]);

  Widget _noInvoiceView() {
    final q = _noInvoiceSearch.text.trim().toLowerCase();
    final rows = _noInvoice.where((p) => p['name'].toString().toLowerCase().contains(q) || (p['category_name'] ?? '').toString().toLowerCase().contains(q)).toList();
    return Column(children: [Padding(padding: const EdgeInsets.all(14), child: TextField(controller: _noInvoiceSearch, onChanged: (_) => setState(() {}), style: const TextStyle(color: Colors.white), decoration: _dec('بحث عن صنف', Icons.search))), Expanded(child: rows.isEmpty ? const Center(child: Text('لا توجد أصناف بدون فاتورة مشتريات', style: TextStyle(color: sub))) : ListView(padding: const EdgeInsets.symmetric(horizontal: 14), children: rows.map((p) => Card(color: card, child: ListTile(title: Text(p['name'].toString(), style: const TextStyle(color: Colors.white)), subtitle: Text('القسم: ${p['category_name'] ?? 'بدون قسم'}  •  الكمية: ${p['current_stock']}', style: const TextStyle(color: sub)), trailing: Text(Money.formatYER((p['purchase_price_yer'] as num).toInt()), style: const TextStyle(color: green))))).toList()))]);
  }
}
