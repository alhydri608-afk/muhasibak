import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/contact.dart';
import '../repositories/dashboard_repository.dart';
import '../utils/money.dart';

/// شاشة تسوية الفاتورة، مستندة إلى فاتورة 2.html.
/// لا تحفظ الدفعة بنفسها؛ تعيد بيانات التسوية إلى شاشة المبيعات لحفظها
/// مع الفاتورة والمخزون داخل معاملة SQLite واحدة.
class InvoiceSettlementScreen extends StatefulWidget {
  const InvoiceSettlementScreen({super.key, required this.totalYer, required this.customers});
  final int totalYer;
  final List<Contact> customers;

  @override
  State<InvoiceSettlementScreen> createState() => _InvoiceSettlementScreenState();
}

class InvoiceSettlementData {
  const InvoiceSettlementData({required this.customerId, required this.paidYer,
    required this.walletId, required this.walletName, required this.notes});
  final int? customerId;
  final int paidYer;
  final int? walletId;
  final String? walletName;
  final String? notes;
}

class _InvoiceSettlementScreenState extends State<InvoiceSettlementScreen> {
  static const _bg = Color(0xFF121824);
  static const _card = Color(0xFF1E293B);
  static const _border = Color(0xFF334155);
  static const _green = Color(0xFF10B981);
  static const _blue = Color(0xFF2563EB);
  static const _sub = Color(0xFF94A3B8);

  final _customerName = TextEditingController();
  final _note = TextEditingController();
  late final TextEditingController _paid;
  List<Map<String, Object?>> _wallets = [];
  int? _walletId;
  int? _customerId;
  bool _loadingWallets = true;
  String? _error;

  int get _paidValue => int.tryParse(_paid.text.trim()) ?? 0;
  int get _remaining => widget.totalYer - _paidValue;

  @override
  void initState() {
    super.initState();
    _paid = TextEditingController(text: '${widget.totalYer}');
    _loadWallets();
  }

  @override
  void dispose() {
    _customerName.dispose();
    _note.dispose();
    _paid.dispose();
    super.dispose();
  }

  Future<void> _loadWallets() async {
    try {
      final wallets = await DashboardRepository.instance.getWallets();
      if (mounted) setState(() { _wallets = wallets; _loadingWallets = false; });
    } catch (_) {
      if (mounted) setState(() => _loadingWallets = false);
    }
  }

  void _validateAndReturn() {
    final paid = _paidValue;
    final customerName = _customerName.text.trim();
    if (_paid.text.trim().isEmpty || paid < 0 || paid > widget.totalYer) {
      setState(() => _error = 'أدخل مبلغاً صحيحاً لا يتجاوز إجمالي الفاتورة.'); return;
    }
    if ((_remaining > 0 || _walletId != null) && customerName.isEmpty) {
      setState(() => _error = _walletId != null
          ? 'يرجى إدخال اسم العميل لحفظ الفاتورة كحوالة.'
          : 'يلزم إدخال اسم العميل لتسجيل المتبقي كدين.'); return;
    }
    if (_walletId != null && paid <= 0) {
      setState(() => _error = 'يرجى إدخال المبلغ المدفوع للحوالة.'); return;
    }

    var customerId = _customerId;
    if (customerId == null && customerName.isNotEmpty) {
      final found = widget.customers.where((c) => c.name.trim().toLowerCase() == customerName.toLowerCase());
      if (found.isNotEmpty) customerId = found.first.id;
    }
    // الاسم المكتوب وحده لا ينشئ سجلاً جديداً؛ الدين يتطلب حساب عميل فعلياً.
    if ((_remaining > 0 || _walletId != null) && customerId == null) {
      setState(() => _error = 'اختر عميلاً مسجلاً من القائمة حتى يرتبط الدين بحسابه.'); return;
    }
    final wallet = _wallets.where((w) => w['id'] == _walletId);
    Navigator.pop(context, InvoiceSettlementData(
      customerId: customerId, paidYer: paid, walletId: _walletId,
      walletName: wallet.isEmpty ? null : wallet.first['name'] as String,
      notes: _note.text.trim().isEmpty ? null : _note.text.trim(),
    ));
  }

  Future<void> _shareInvoice() async {
    final selected = widget.customers.where((c) => c.id == _customerId);
    final name = _customerName.text.trim().isNotEmpty ? _customerName.text.trim() : (selected.isEmpty ? 'عميل نقدي' : selected.first.name);
    final text = 'تفاصيل الفاتورة\nالمبلغ المطلوب: ${Money.formatYER(widget.totalYer)}\nالمبلغ المدفوع: ${Money.formatYER(_paidValue)}\nالمتبقي: ${Money.formatYER(_remaining > 0 ? _remaining : 0)}\nالعميل: $name\nشكراً لتعاملكم معنا!';
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ تفاصيل الفاتورة. يمكنك مشاركتها من أي تطبيق.')));
  }

  InputDecoration _decoration(String label, {String? hint}) => InputDecoration(
    labelText: label, hintText: hint, labelStyle: const TextStyle(color: _sub), hintStyle: const TextStyle(color: _sub),
    filled: true, fillColor: _card, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _border)),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _blue)),
  );

  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl,
    child: Scaffold(backgroundColor: _bg,
      appBar: AppBar(backgroundColor: const Color(0xFF1A2332), title: const Text('تسوية ودفع الفاتورة'),
        leading: TextButton.icon(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.chevron_right, color: Colors.white), label: const Text('رجوع', style: TextStyle(color: Colors.white))),
        actions: [TextButton.icon(onPressed: _shareInvoice, icon: const Icon(Icons.share, color: _blue), label: const Text('مشاركة', style: TextStyle(color: _blue))) ]),
      body: Column(children: [
        Container(width: double.infinity, margin: const EdgeInsets.all(16), padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(gradient: const LinearGradient(colors: [_card, Color(0xFF0F172A)]), borderRadius: BorderRadius.circular(12), border: Border.all(color: _border)),
          child: Column(children: [const Text('المبلغ المطلوب سداده', style: TextStyle(color: _sub)), const SizedBox(height: 5),
            Text(Money.formatYER(widget.totalYer), style: const TextStyle(color: Color(0xFF4ADE80), fontSize: 27, fontWeight: FontWeight.bold))])),
        Expanded(child: ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          const Text('اسم العميل', style: TextStyle(color: _sub, fontWeight: FontWeight.w600)), const SizedBox(height: 6),
          DropdownButtonFormField<int?>(value: _customerId, dropdownColor: _card, style: const TextStyle(color: Colors.white),
            hint: const Text('عميل نقدي', style: TextStyle(color: _sub)),
            decoration: _decoration('اختر العميل'),
            items: widget.customers.map((c) => DropdownMenuItem<int?>(value: c.id, child: Text(c.name))).toList(),
            onChanged: (v) => setState(() { _customerId = v; _customerName.text = v == null ? '' : widget.customers.firstWhere((c) => c.id == v).name; _error = null; })),
          const SizedBox(height: 14), const Text('المحفظة الإلكترونية', style: TextStyle(color: _sub, fontWeight: FontWeight.w600)), const SizedBox(height: 6),
          DropdownButtonFormField<int?>(value: _walletId, dropdownColor: _card, style: const TextStyle(color: Colors.white),
            hint: const Text('بدون محفظة (دفع عادي)', style: TextStyle(color: _sub)), decoration: _decoration('المحفظة الإلكترونية'),
            items: _wallets.map((w) => DropdownMenuItem<int?>(value: w['id'] as int, child: Text(w['name'] as String))).toList(),
            onChanged: _loadingWallets ? null : (v) => setState(() { _walletId = v; _error = null; })),
          if (!_loadingWallets && _wallets.isEmpty) const Padding(padding: EdgeInsets.only(top: 5), child: Text('لا توجد محافظ مسجلة. يمكنك إضافة المحافظ من إعدادات التطبيق.', style: TextStyle(color: _sub, fontSize: 11))),
          const SizedBox(height: 14), TextField(controller: _note, maxLines: 2, style: const TextStyle(color: Colors.white), decoration: _decoration('ملاحظة', hint: 'أضف ملاحظة على الفاتورة...')),
          const SizedBox(height: 14), Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('المبلغ المدفوع', style: TextStyle(color: _sub)), const SizedBox(height: 6), TextField(controller: _paid, onChanged: (_) => setState(() => _error = null), keyboardType: TextInputType.number, style: const TextStyle(color: Colors.white), decoration: _decoration('المبلغ المدفوع'))])), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('المتبقي', style: TextStyle(color: _sub)), const SizedBox(height: 6), Container(height: 48, alignment: Alignment.centerRight, padding: const EdgeInsets.symmetric(horizontal: 12), decoration: BoxDecoration(color: const Color(0xFF0F172A), border: Border.all(color: _remaining > 0 ? Colors.red.withOpacity(.5) : _border), borderRadius: BorderRadius.circular(8)), child: Text(Money.formatYER(_remaining > 0 ? _remaining : 0), style: TextStyle(color: _remaining > 0 ? Colors.redAccent : Colors.white, fontWeight: FontWeight.bold)))]))]),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600))),
          const SizedBox(height: 20),
        ])),
        Container(padding: const EdgeInsets.all(16), decoration: const BoxDecoration(color: Color(0xFF1A2332), border: Border(top: BorderSide(color: _border))),
          child: SizedBox(width: double.infinity, child: FilledButton(style: FilledButton.styleFrom(backgroundColor: _green, padding: const EdgeInsets.symmetric(vertical: 14)), onPressed: _validateAndReturn, child: const Text('حفظ الفاتورة النهائي', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)))))
      ])));
}
