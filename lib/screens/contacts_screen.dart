import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/contact.dart';
import '../repositories/contact_repository.dart';
import '../services/accounting_service.dart';
import '../utils/money.dart';

/// ملفات العملاء والموردين وملخص الحساب وسجل التعاملات.
class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key, this.onBack});
  final VoidCallback? onBack;
  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  static const bg = Color(0xFF0F0F0F), surface = Color(0xFF121824), card = Color(0xFF1E293B), border = Color(0xFF334155), green = Color(0xFF10B981), price = Color(0xFF4ADE80), blue = Color(0xFF2563EB), red = Color(0xFFEF4444), sub = Color(0xFF94A3B8);
  final _repo = ContactRepository();
  final _accounting = AccountingService();
  final _search = TextEditingController();
  bool _customers = true, _loading = true, _saving = false;
  List<Map<String, Object?>> _contacts = [];
  Map<String, Object?>? _selected;
  List<Map<String, Object?>> _invoices = [], _payments = [], _wallets = [];
  String? _error;

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _search.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await _repo.getAccountContacts(customers: _customers);
      if (!mounted) return;
      setState(() { _contacts = rows; _loading = false; });
    } catch (e) { if (mounted) setState(() { _loading = false; _error = 'تعذر تحميل الحسابات: $e'; }); }
  }

  List<Map<String, Object?>> get _filtered {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return _contacts;
    return _contacts.where((r) => (r['name']?.toString().toLowerCase().contains(q) ?? false) || (r['phone']?.toString().toLowerCase().contains(q) ?? false)).toList();
  }

  Future<void> _switch(bool customers) async {
    if (_customers == customers) return;
    setState(() { _customers = customers; _selected = null; _search.clear(); });
    await _load();
  }

  Future<void> _openAccount(Map<String, Object?> contact) async {
    setState(() { _selected = contact; _loading = true; _error = null; });
    try {
      final id = (contact['id'] as num).toInt();
      final freshRows = await _repo.getAccountContacts(customers: _customers);
      final fresh = freshRows.firstWhere((r) => (r['id'] as num).toInt() == id);
      final results = await Future.wait([_repo.getAccountInvoices(customers: _customers, contactId: id), _repo.getAccountPayments(contactId: id)]);
      if (!mounted) return;
      setState(() { _selected = fresh; _invoices = results[0]; _payments = results[1]; _loading = false; });
    } catch (e) { if (mounted) setState(() { _loading = false; _error = 'تعذر تحميل سجل الحساب: $e'; }); }
  }

  Future<void> _showContactForm({Map<String, Object?>? existing}) async {
    final name = TextEditingController(text: existing?['name']?.toString() ?? '');
    final phone = TextEditingController(text: existing?['phone']?.toString() ?? '');
    final address = TextEditingController(text: existing?['address']?.toString() ?? '');
    final notes = TextEditingController(text: existing?['notes']?.toString() ?? '');
    final formKey = GlobalKey<FormState>();
    final result = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, backgroundColor: surface, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))), builder: (ctx) => Directionality(textDirection: TextDirection.rtl, child: Padding(padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(ctx).viewInsets.bottom + 24), child: Form(key: formKey, child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [Expanded(child: Text(existing == null ? (_customers ? 'إضافة عميل' : 'إضافة مورد') : (_customers ? 'تعديل العميل' : 'تعديل المورد'), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold))), IconButton(onPressed: () => Navigator.pop(ctx, false), icon: const Icon(Icons.close, color: sub))]),
      _field(name, 'اسم العميل / المورد', required: true), _field(phone, 'رقم الهاتف', keyboard: TextInputType.phone),
      _readOnlyInfo('مبلغ الحساب المتبقي', Money.formatYER(existing == null ? 0 : ((existing['account_balance_yer'] as num?)?.toInt() ?? 0).abs())),
      _readOnlyInfo('إجمالي قيمة المشتريات / التعامل', Money.formatYER((existing?['total_deal_yer'] as num?)?.toInt() ?? 0)),
      _field(address, 'العنوان'), _field(notes, 'ملاحظة', maxLines: 3),
      const SizedBox(height: 8), FilledButton(onPressed: () async { if (!formKey.currentState!.validate()) return; try { final id = await _repo.save(Contact(id: existing?['id'] as int?, name: name.text.trim(), phone: phone.text.trim().isEmpty ? null : phone.text.trim(), address: address.text.trim().isEmpty ? null : address.text.trim(), notes: notes.text.trim().isEmpty ? null : notes.text.trim(), isCustomer: _customers || existing?['is_customer'] == 1, isSupplier: !_customers || existing?['is_supplier'] == 1)); if (ctx.mounted) Navigator.pop(ctx, true); } catch (e) { if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('تعذر الحفظ: $e'))); } }, style: FilledButton.styleFrom(backgroundColor: green, padding: const EdgeInsets.all(14)), child: const Text('حفظ'))
    ])))));
    if (result == true) await _load();
    name.dispose(); phone.dispose(); address.dispose(); notes.dispose();
  }

  Widget _field(TextEditingController c, String label, {bool required = false, TextInputType? keyboard, int maxLines = 1}) => Padding(padding: const EdgeInsets.only(bottom: 13), child: TextFormField(controller: c, keyboardType: keyboard, maxLines: maxLines, style: const TextStyle(color: Colors.white, fontSize: 14), validator: required ? (v) => (v == null || v.trim().isEmpty) ? 'يرجى إدخال الاسم' : null : null, decoration: _dec(label)));
  Widget _readOnlyInfo(String label, String value) => Padding(padding: const EdgeInsets.only(bottom: 13), child: InputDecorator(decoration: _dec(label), child: Text(value, style: const TextStyle(color: price, fontWeight: FontWeight.bold))));
  InputDecoration _dec(String label) => InputDecoration(labelText: label, labelStyle: const TextStyle(color: sub, fontSize: 12), filled: true, fillColor: card, contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: border)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: border)));

  Future<void> _payInvoice(Map<String, Object?> invoice) async {
    final amount = TextEditingController(text: (invoice['remaining_yer'] as num).toInt().toString());
    int? walletId;
    String? error;
    bool saving = false;
    try { _wallets = await _repo.getActiveWallets(); } catch (_) { _wallets = []; }
    if (!mounted) return;
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: surface, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))), builder: (ctx) => StatefulBuilder(builder: (ctx, setModal) => Directionality(textDirection: TextDirection.rtl, child: Padding(padding: EdgeInsets.fromLTRB(18, 20, 18, MediaQuery.of(ctx).viewInsets.bottom + 22), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('تسجيل دفعة على الفاتورة', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)), const SizedBox(height: 8), Text('الفاتورة #${invoice['invoice_number']} • المتبقي ${Money.formatYER((invoice['remaining_yer'] as num).toInt())}', style: const TextStyle(color: sub)), const SizedBox(height: 14),
      TextField(controller: amount, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], style: const TextStyle(color: Colors.white), decoration: _dec('مبلغ الدفعة بالريال اليمني')),
      const SizedBox(height: 12), DropdownButtonFormField<int?>(value: walletId, dropdownColor: card, style: const TextStyle(color: Colors.white), decoration: _dec('المحفظة (اختياري)'), items: [const DropdownMenuItem<int?>(value: null, child: Text('بدون محفظة')), ..._wallets.map((w) => DropdownMenuItem<int?>(value: (w['id'] as num).toInt(), child: Text(w['name'].toString())))], onChanged: (v) => setModal(() => walletId = v)),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error!, style: const TextStyle(color: red))), const SizedBox(height: 12), FilledButton(onPressed: saving ? null : () async { final n = int.tryParse(amount.text); final remain = (invoice['remaining_yer'] as num).toInt(); if (n == null || n <= 0 || n > remain) { setModal(() => error = 'أدخل مبلغاً موجباً لا يتجاوز المتبقي.'); return; } setModal(() => saving = true); try { final id = (_selected!['id'] as num).toInt(); if (_customers) { await _accounting.recordCustomerPayment(customerId: id, saleId: (invoice['id'] as num).toInt(), amountYer: n, paymentDate: DateTime.now().toIso8601String(), walletId: walletId); } else { await _accounting.recordSupplierPayment(supplierId: id, purchaseId: (invoice['id'] as num).toInt(), amountYer: n, paymentDate: DateTime.now().toIso8601String(), walletId: walletId); } if (ctx.mounted) Navigator.pop(ctx); await _openAccount(_selected!); } catch (e) { setModal(() { saving = false; error = 'تعذر تسجيل الدفعة: $e'; }); } }, style: FilledButton.styleFrom(backgroundColor: green), child: saving ? const CircularProgressIndicator() : const Text('حفظ الدفعة'))
    ]))));
    amount.dispose();
  }

  String _status(int balance) => balance > 0 ? 'له' : balance < 0 ? 'عليه' : 'متوازن';
  String _debitCreditStatus(int balance) => balance > 0 ? 'دائن' : balance < 0 ? 'مدين' : 'متوازن';
  Color _balanceColor(int balance) => balance > 0 ? price : balance < 0 ? red : sub;
  String _date(Object? v) { final s = v?.toString() ?? ''; return s.length >= 10 ? s.substring(0, 10) : s; }

  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(backgroundColor: bg, appBar: AppBar(backgroundColor: surface, title: Text(_selected == null ? 'العملاء والموردين' : 'حساب ${_selected!['name']}', style: const TextStyle(fontSize: 17)), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () { if (_selected != null) setState(() => _selected = null); else if (widget.onBack != null) widget.onBack!(); else Navigator.maybePop(context); })), body: _loading ? const Center(child: CircularProgressIndicator()) : _error != null ? Center(child: Text(_error!, style: const TextStyle(color: red))) : _selected == null ? _list() : _accountDetails(), floatingActionButton: _selected == null && !_loading ? FloatingActionButton.extended(onPressed: () => _showContactForm(), backgroundColor: green, icon: const Icon(Icons.add), label: Text(_customers ? 'إضافة عميل' : 'إضافة مورد')) : null));

  Widget _list() => Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: TextField(controller: _search, onChanged: (_) => setState(() {}), style: const TextStyle(color: Colors.white, fontSize: 14), decoration: InputDecoration(hintText: _customers ? 'بحث عن عميل...' : 'بحث عن مورد...', hintStyle: const TextStyle(color: sub), prefixIcon: const Icon(Icons.search, color: sub), filled: true, fillColor: card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: border))))),
    Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 8), child: Row(children: [_tab('العملاء', true), const SizedBox(width: 8), _tab('الموردين', false)])),
    Expanded(child: _filtered.isEmpty ? const Center(child: Text('لا توجد نتائج', style: TextStyle(color: sub))) : ListView.separated(padding: const EdgeInsets.fromLTRB(16, 4, 16, 90), itemCount: _filtered.length, separatorBuilder: (_, __) => const SizedBox(height: 10), itemBuilder: (_, i) { final r = _filtered[i]; final balance = (r['account_balance_yer'] as num).toInt(); return InkWell(onTap: () => _openAccount(r), borderRadius: BorderRadius.circular(15), child: Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: card, border: Border.all(color: border), borderRadius: BorderRadius.circular(15)), child: Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(r['name'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)), const SizedBox(height: 6), Text(r['phone']?.toString().isNotEmpty == true ? r['phone'].toString() : 'لا يوجد رقم هاتف', style: const TextStyle(color: sub, fontSize: 12))])), const SizedBox(width: 8), Column(crossAxisAlignment: CrossAxisAlignment.end, children: [const Text('الرصيد', style: TextStyle(color: sub, fontSize: 11)), Text(Money.formatYER(balance.abs()), style: TextStyle(color: _balanceColor(balance), fontWeight: FontWeight.bold)), Container(margin: const EdgeInsets.only(top: 5), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: _balanceColor(balance).withOpacity(.10), borderRadius: BorderRadius.circular(7)), child: Text(_status(balance), style: TextStyle(color: _balanceColor(balance), fontSize: 10, fontWeight: FontWeight.bold)))]), IconButton(onPressed: () => _showContactForm(existing: r), icon: const Icon(Icons.edit_outlined, color: Color(0xFF60A5FA), size: 19))]))); })),
  ]);

  Widget _tab(String label, bool customers) => Expanded(child: InkWell(onTap: () => _switch(customers), borderRadius: BorderRadius.circular(12), child: Container(height: 44, decoration: BoxDecoration(color: _customers == customers ? blue : Colors.transparent, borderRadius: BorderRadius.circular(12)), alignment: Alignment.center, child: Text(label, style: TextStyle(color: _customers == customers ? Colors.white : sub, fontWeight: FontWeight.bold)))));

  Widget _accountDetails() {
    final c = _selected!; final balance = (c['account_balance_yer'] as num?)?.toInt() ?? 0; final total = (c['total_deal_yer'] as num?)?.toInt() ?? 0;
    return ListView(padding: const EdgeInsets.all(15), children: [
      Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: card, border: Border.all(color: border), borderRadius: BorderRadius.circular(14)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(c['name'].toString(), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)), if (c['phone'] != null) Padding(padding: const EdgeInsets.only(top: 5), child: Text(c['phone'].toString(), style: const TextStyle(color: sub))), const Divider(color: border, height: 24), _summary('إجمالي التعامل', total, Colors.white), _summary('الرصيد', balance.abs(), _balanceColor(balance)), Text('حالة الحساب: ${_debitCreditStatus(balance)} (${_status(balance)})', style: TextStyle(color: _balanceColor(balance), fontWeight: FontWeight.bold))])),
      const SizedBox(height: 18), const Text('سجل الفواتير', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)), const SizedBox(height: 8),
      if (_invoices.isEmpty) const Text('لا توجد فواتير مسجلة لهذا الحساب.', style: TextStyle(color: sub)) else ..._invoices.map((inv) { final remain = (inv['remaining_yer'] as num).toInt(); return Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: card, border: Border.all(color: border), borderRadius: BorderRadius.circular(12)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Row(children: [Expanded(child: Text('فاتورة #${inv['invoice_number']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))), Text(_date(inv['invoice_date']), style: const TextStyle(color: sub, fontSize: 12))]), const SizedBox(height: 7), _summary('الإجمالي', (inv['total_yer'] as num).toInt(), Colors.white), _summary('المدفوع', (inv['paid_yer'] as num).toInt(), green), _summary('المتبقي', remain, remain > 0 ? price : sub), if (remain > 0) Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => _payInvoice(inv), icon: const Icon(Icons.payments_outlined), label: const Text('تسجيل دفعة')))])); }),
      const SizedBox(height: 12), const Text('سجل الدفعات', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)), const SizedBox(height: 8),
      if (_payments.isEmpty) const Text('لا توجد دفعات مسجلة لهذا الحساب.', style: TextStyle(color: sub)) else ..._payments.map((p) { final incoming = p['payment_direction'] == 'in'; return Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: card, border: Border.all(color: border), borderRadius: BorderRadius.circular(12)), child: Row(children: [Icon(incoming ? Icons.call_received : Icons.call_made, color: incoming ? green : price), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(incoming ? 'دفعة واردة' : 'دفعة صادرة', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)), Text('${_date(p['payment_date'])} • فاتورة ${p['invoice_numbers']?.toString().isNotEmpty == true ? p['invoice_numbers'] : 'غير محددة'}', style: const TextStyle(color: sub, fontSize: 11)), if (p['wallet_name'] != null) Text('المحفظة: ${p['wallet_name']}', style: const TextStyle(color: sub, fontSize: 11))])), Text(Money.formatYER((p['amount_yer'] as num).toInt()), style: TextStyle(color: incoming ? green : price, fontWeight: FontWeight.bold))])); }),
      const SizedBox(height: 10), OutlinedButton.icon(onPressed: () => _showContactForm(existing: c), icon: const Icon(Icons.edit_outlined), label: const Text('تعديل بيانات الحساب'))
    ]);
  }

  Widget _summary(String label, int value, Color color) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(label, style: const TextStyle(color: sub, fontSize: 13)), Text(Money.formatYER(value), style: TextStyle(color: color, fontWeight: FontWeight.bold))]));
}
