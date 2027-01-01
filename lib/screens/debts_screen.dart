import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../repositories/debt_repository.dart';
import '../services/accounting_service.dart';
import '../utils/money.dart';

/// سجل الديون غير المسددة للعملاء والموردين.
class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key, this.onBack});
  final VoidCallback? onBack;
  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  static const bg = Color(0xFF121824), card = Color(0xFF1E293B), border = Color(0xFF334155), amber = Color(0xFFF59E0B), blue = Color(0xFF2563EB), green = Color(0xFF10B981), sub = Color(0xFF94A3B8), red = Color(0xFFEF4444);
  final _repo = DebtRepository();
  final _accounting = AccountingService();
  bool _customers = true, _loading = true, _saving = false;
  String _period = 'all';
  List<Map<String, Object?>> _invoices = [], _wallets = [], _items = [];
  Map<String, Object?>? _selected;
  final _payment = TextEditingController();
  int? _walletId;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _payment.dispose(); super.dispose(); }

  Future<void> _load() async {
    try {
      final results = await Future.wait([_repo.getOutstanding(customers: _customers), _repo.getWallets()]);
      if (!mounted) return;
      setState(() { _invoices = results[0]; _wallets = results[1]; _loading = false; });
    } catch (e) { if (mounted) setState(() { _loading = false; _error = 'تعذر تحميل الديون: $e'; }); }
  }

  List<Map<String, Object?>> get _filtered => _invoices.where((r) {
    if (_period == 'all') return true;
    final d = DateTime.tryParse(r['invoice_date'].toString()); if (d == null) return false;
    final now = DateTime.now();
    if (_period == 'weekly') { final start = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 7)); return !d.isBefore(start) && !d.isAfter(now); }
    if (_period == 'monthly') return d.year == now.year && d.month == now.month;
    return d.year == now.year;
  }).toList();
  int get _total => _filtered.fold(0, (s, r) => s + (r['remaining_yer'] as num).toInt());

  Future<void> _switch(bool customers) async { setState(() { _customers = customers; _selected = null; _loading = true; _error = null; }); await _load(); }

  Future<void> _openInvoice(Map<String, Object?> invoice) async {
    setState(() { _selected = invoice; _items = []; _payment.clear(); _walletId = null; _error = null; });
    final rows = await _repo.getInvoiceItems(customers: _customers, invoiceId: (invoice['id'] as num).toInt());
    if (mounted) setState(() => _items = rows);
  }

  Future<void> _pay() async {
    final invoice = _selected; if (invoice == null) return;
    final amount = int.tryParse(_payment.text.trim());
    final remaining = (invoice['remaining_yer'] as num).toInt();
    if (amount == null || amount <= 0 || amount > remaining) { setState(() => _error = 'أدخل مبلغاً صحيحاً لا يتجاوز المتبقي.'); return; }
    setState(() { _saving = true; _error = null; });
    try {
      final date = DateTime.now().toIso8601String();
      if (_customers) {
        await _accounting.recordCustomerPayment(customerId: (invoice['customer_id'] as num).toInt(), saleId: (invoice['id'] as num).toInt(), amountYer: amount, paymentDate: date, walletId: _walletId);
      } else {
        await _accounting.recordSupplierPayment(supplierId: (invoice['supplier_id'] as num).toInt(), purchaseId: (invoice['id'] as num).toInt(), amountYer: amount, paymentDate: date, walletId: _walletId);
      }
      if (!mounted) return;
      setState(() { _saving = false; _selected = null; });
      await _load();
      _message('تم تسجيل الدفعة وتحديث رصيد الفاتورة.');
    } catch (e) { if (mounted) setState(() { _saving = false; _error = 'تعذر تسجيل الدفعة: $e'; }); }
  }

  void _message(String s) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s))); }
  String _date(String s) => s.length >= 10 ? s.substring(0, 10) : s;

  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    backgroundColor: bg,
    appBar: AppBar(backgroundColor: const Color(0xFF1A2332), title: Text(_selected == null ? 'سجل الديون غير المسددة' : 'تفاصيل الفاتورة', style: const TextStyle(fontSize: 17)), leading: IconButton(icon: const Icon(Icons.chevron_right), onPressed: () { if (_selected != null) setState(() => _selected = null); else if (widget.onBack != null) widget.onBack!(); else Navigator.maybePop(context); })),
    body: _loading ? const Center(child: CircularProgressIndicator()) : _selected == null ? _list() : _details(),
  ));

  Widget _list() => Column(children: [
    Container(color: const Color(0xFF182232), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: Row(children: [const Expanded(child: Text('عرض الديون:', style: TextStyle(color: sub))), DropdownButton<String>(value: _period, dropdownColor: card, underline: const SizedBox(), style: const TextStyle(color: Colors.white), items: const [DropdownMenuItem(value: 'all', child: Text('كل الفترات')), DropdownMenuItem(value: 'weekly', child: Text('أسبوعي')), DropdownMenuItem(value: 'monthly', child: Text('شهري')), DropdownMenuItem(value: 'yearly', child: Text('سنوي'))], onChanged: (v) => setState(() => _period = v ?? 'all'))])),
    Row(children: [_tab('ديون العملاء', true), _tab('ديون الموردين', false)]),
    Expanded(child: _error != null ? Center(child: Text(_error!, style: const TextStyle(color: red))) : _filtered.isEmpty ? const Center(child: Text('لا توجد فواتير مستحقة لهذه الفترة', style: TextStyle(color: sub))) : ListView.separated(padding: const EdgeInsets.all(14), itemCount: _filtered.length, separatorBuilder: (_, __) => const SizedBox(height: 9), itemBuilder: (_, i) { final r = _filtered[i]; return InkWell(onTap: () => _openInvoice(r), borderRadius: BorderRadius.circular(10), child: Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: card, border: Border.all(color: border), borderRadius: BorderRadius.circular(10)), child: Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(r['party_name']?.toString() ?? 'غير محدد', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)), const SizedBox(height: 5), Text('${_date(r['invoice_date'].toString())} • فاتورة #${r['invoice_number']}', style: const TextStyle(color: sub, fontSize: 12))])), Column(crossAxisAlignment: CrossAxisAlignment.end, children: [const Text('المتبقي', style: TextStyle(color: sub, fontSize: 11)), Text(Money.formatYER((r['remaining_yer'] as num).toInt()), style: const TextStyle(color: amber, fontWeight: FontWeight.bold))]), const SizedBox(width: 6), const Icon(Icons.chevron_left, color: sub)]))); })),
    Container(padding: const EdgeInsets.all(15), decoration: const BoxDecoration(color: Color(0xFF1A2332), border: Border(top: BorderSide(color: border))), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(_customers ? 'إجمالي ديون العملاء:' : 'إجمالي ديون الموردين:', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)), Text(Money.formatYER(_total), style: const TextStyle(color: amber, fontWeight: FontWeight.bold, fontSize: 17))]))
  ]);

  Widget _tab(String label, bool customers) => Expanded(child: InkWell(onTap: _customers == customers ? null : () => _switch(customers), child: Container(padding: const EdgeInsets.symmetric(vertical: 13), decoration: BoxDecoration(color: const Color(0xFF1A2332), border: Border(bottom: BorderSide(color: _customers == customers ? amber : Colors.transparent, width: 3))), child: Center(child: Text(label, style: TextStyle(color: _customers == customers ? amber : sub, fontWeight: FontWeight.bold))))));

  Widget _details() {
    final inv = _selected!; final total = (inv['total_yer'] as num).toInt(), paid = (inv['paid_yer'] as num).toInt(), remaining = (inv['remaining_yer'] as num).toInt();
    return ListView(padding: const EdgeInsets.all(15), children: [
      Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: card, border: Border.all(color: border), borderRadius: BorderRadius.circular(12)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Expanded(child: Text(inv['party_name']?.toString() ?? 'غير محدد', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17))), Text('#${inv['invoice_number']}', style: const TextStyle(color: blue, fontWeight: FontWeight.bold))]), const SizedBox(height: 5), Text(_date(inv['invoice_date'].toString()), style: const TextStyle(color: sub)), const Divider(color: border, height: 24),
        const Text('أصناف الفاتورة', style: TextStyle(color: sub, fontWeight: FontWeight.bold)), const SizedBox(height: 7),
        if (_items.isEmpty) const Text('لا توجد أصناف مسجلة.', style: TextStyle(color: sub)) else ..._items.map((it) => Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: Row(children: [Expanded(flex: 4, child: Text(it['product_name'].toString(), style: const TextStyle(color: Colors.white, fontSize: 12))), Expanded(child: Text((it['quantity'] as num).toString(), textAlign: TextAlign.center, style: const TextStyle(color: sub, fontSize: 12))), Expanded(flex: 2, child: Text(Money.formatYER((it['unit_price_yer'] as num).toInt()), textAlign: TextAlign.end, style: const TextStyle(color: sub, fontSize: 11))), Expanded(flex: 2, child: Text(Money.formatYER((it['line_total_yer'] as num).toInt()), textAlign: TextAlign.end, style: const TextStyle(color: Colors.white, fontSize: 11)))]))), const Divider(color: border, height: 22), _summary('المبلغ الإجمالي', total, Colors.white), _summary('المدفوع', paid, green), _summary('المتبقي (الدين)', remaining, amber),
      ])), const SizedBox(height: 15),
      Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: card, border: Border.all(color: border), borderRadius: BorderRadius.circular(12)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [const Text('إضافة مبلغ مدفوع جديد', style: TextStyle(color: blue, fontWeight: FontWeight.bold)), const SizedBox(height: 12), TextField(controller: _payment, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], style: const TextStyle(color: Colors.white), decoration: InputDecoration(hintText: 'أدخل المبلغ بالريال اليمني', hintStyle: const TextStyle(color: sub), filled: true, fillColor: const Color(0xFF0F172A), border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: border)))), Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => setState(() => _payment.text = remaining.toString()), child: const Text('تصفية المتبقي بالكامل'))), DropdownButtonFormField<int?>(value: _walletId, dropdownColor: card, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'المحفظة (اختياري)', labelStyle: TextStyle(color: sub)), items: [const DropdownMenuItem<int?>(value: null, child: Text('بدون محفظة')), ..._wallets.map((w) => DropdownMenuItem<int?>(value: (w['id'] as num).toInt(), child: Text(w['name'].toString())))], onChanged: (v) => setState(() => _walletId = v)), if (_error != null) Padding(padding: const EdgeInsets.only(top: 9), child: Text(_error!, style: const TextStyle(color: red))), const SizedBox(height: 10), FilledButton(onPressed: _saving ? null : _pay, style: FilledButton.styleFrom(backgroundColor: green, padding: const EdgeInsets.all(13)), child: _saving ? const CircularProgressIndicator() : const Text('حفظ الدفعة وتحديث الدين'))]))
    ]);
  }

  Widget _summary(String label, int value, Color color) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(label, style: const TextStyle(color: sub)), Text(Money.formatYER(value), style: TextStyle(color: color, fontWeight: FontWeight.bold))]));
}
