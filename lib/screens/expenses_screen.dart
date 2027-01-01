import 'package:flutter/material.dart';

import '../repositories/expense_repository.dart';
import '../utils/money.dart';

/// شاشة سجل المصروفات وإضافة المصروفات والأقسام.
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key, this.onBack});
  final VoidCallback? onBack;

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  static const bg = Color(0xFF121824);
  static const card = Color(0xFF1E293B);
  static const border = Color(0xFF334155);
  static const red = Color(0xFFEF4444);
  static const blue = Color(0xFF2563EB);
  static const sub = Color(0xFF94A3B8);

  final _repo = ExpenseRepository();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _newCategory = TextEditingController();
  List<Map<String, Object?>> _categories = [];
  List<Map<String, Object?>> _expenses = [];
  int? _categoryId;
  DateTime _date = DateTime.now();
  String _period = 'monthly';
  bool _adding = false;
  bool _newCategoryMode = false;
  bool _loading = true;
  bool _saving = false;
  final Set<int> _closedSections = {};

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _amount.dispose(); _note.dispose(); _newCategory.dispose(); super.dispose(); }

  void _message(String value) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value))); }

  Future<void> _load() async {
    try {
      await _repo.ensureDefaultCategories();
      final data = await Future.wait([_repo.getCategories(), _repo.getExpenses()]);
      if (!mounted) return;
      setState(() {
        _categories = data[0] as List<Map<String, Object?>>;
        _expenses = data[1] as List<Map<String, Object?>>;
        _categoryId ??= _categories.isEmpty ? null : _categories.first['id'] as int;
        _loading = false;
      });
    } catch (e) { if (mounted) setState(() => _loading = false); _message('تعذر تحميل المصروفات: $e'); }
  }

  List<Map<String, Object?>> get _filtered {
    final now = DateTime.now();
    return _expenses.where((row) {
      final date = DateTime.tryParse(row['expense_date']?.toString() ?? '');
      if (date == null || _period == 'all') return true;
      if (_period == 'weekly') { final today = DateTime(now.year, now.month, now.day); final d = DateTime(date.year, date.month, date.day); return !d.isAfter(today) && !d.isBefore(today.subtract(const Duration(days: 7))); }
      if (_period == 'monthly') return date.year == now.year && date.month == now.month;
      return date.year == now.year;
    }).toList();
  }

  Map<int, List<Map<String, Object?>>> get _grouped {
    final result = <int, List<Map<String, Object?>>>{};
    for (final row in _filtered) {
      final id = (row['category_id'] as num?)?.toInt() ?? -1;
      (result[id] ??= []).add(row);
    }
    return result;
  }

  int get _grandTotal => _filtered.fold<int>(0, (sum, row) => sum + (row['amount_yer'] as num).toInt());

  void _openAdd() {
    _amount.clear(); _note.clear(); _newCategory.clear();
    _date = DateTime.now(); _newCategoryMode = false;
    _categoryId = _categories.isEmpty ? null : _categories.first['id'] as int;
    setState(() => _adding = true);
  }

  Future<void> _save() async {
    final amount = int.tryParse(_amount.text.trim());
    if (amount == null || amount <= 0) { _message('يرجى إدخال مبلغ صحيح بالريال اليمني.'); return; }
    if (_newCategoryMode && _newCategory.text.trim().isEmpty) { _message('يرجى إدخال اسم القسم الجديد.'); return; }
    setState(() => _saving = true);
    try {
      var categoryId = _categoryId;
      if (_newCategoryMode) categoryId = await _repo.addCategory(_newCategory.text.trim());
      if (categoryId == null) throw StateError('اختر قسماً للمصروف.');
      await _repo.addExpense(categoryId: categoryId, amountYer: amount, date: _date, note: _note.text);
      if (!mounted) return;
      setState(() { _saving = false; _adding = false; });
      await _load();
      _message('تم حفظ المصروف بنجاح.');
    } catch (e) { if (mounted) setState(() => _saving = false); _message('تعذر حفظ المصروف: $e'); }
  }

  Future<void> _delete(Map<String, Object?> row) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: card, title: const Text('حذف المصروف', style: TextStyle(color: Colors.white)),
      content: const Text('هل أنت متأكد من حذف عملية المصروف هذه؟', style: TextStyle(color: sub)),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف', style: TextStyle(color: red)))],
    ));
    if (ok != true) return;
    try { await _repo.deleteExpense((row['id'] as num).toInt()); await _load(); }
    catch (e) { _message('تعذر حذف المصروف: $e'); }
  }

  String _dateText(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  InputDecoration _dec(String label, [IconData? icon]) => InputDecoration(labelText: label, labelStyle: const TextStyle(color: sub, fontSize: 13), prefixIcon: icon == null ? null : Icon(icon, color: sub), filled: true, fillColor: const Color(0xFF0F172A), border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: border)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: border)));

  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    backgroundColor: bg,
    appBar: AppBar(backgroundColor: const Color(0xFF1A2332), title: Text(_adding ? 'إضافة مصروف جديد' : 'سجل المصروفات', style: const TextStyle(fontSize: 17)), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () { if (_adding) setState(() => _adding = false); else if (widget.onBack != null) widget.onBack!(); else Navigator.maybePop(context); })),
    body: _loading ? const Center(child: CircularProgressIndicator()) : _adding ? _form() : _list(),
    floatingActionButton: !_loading && !_adding ? FloatingActionButton(backgroundColor: red, onPressed: _openAdd, child: const Icon(Icons.add, color: Colors.white)) : null,
    bottomNavigationBar: !_loading && !_adding ? Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14), decoration: const BoxDecoration(color: Color(0xFF1A2332), border: Border(top: BorderSide(color: border))), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('إجمالي المصروفات:', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)), Text(Money.formatYER(_grandTotal), style: const TextStyle(color: red, fontWeight: FontWeight.bold, fontSize: 17))])) : null,
  ));

  Widget _list() {
    final groups = _grouped;
    return Column(children: [
      Container(color: const Color(0xFF182232), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), child: Row(children: [const Expanded(child: Text('الترتيب والتصفية:', style: TextStyle(color: sub, fontSize: 13))), DropdownButton<String>(value: _period, dropdownColor: card, underline: const SizedBox(), style: const TextStyle(color: Colors.white), items: const [DropdownMenuItem(value: 'all', child: Text('كل الفترات')), DropdownMenuItem(value: 'weekly', child: Text('أسبوعي')), DropdownMenuItem(value: 'monthly', child: Text('شهري')), DropdownMenuItem(value: 'yearly', child: Text('سنوي'))], onChanged: (v) => setState(() => _period = v ?? 'monthly'))])),
      Expanded(child: _filtered.isEmpty ? const Center(child: Text('لا توجد مصروفات مسجلة لهذه الفترة', style: TextStyle(color: sub))) : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 82), children: [
        for (final category in _categories) if ((groups[category['id'] as int] ?? []).isNotEmpty) _categorySection(category, groups[category['id'] as int]!),
        if ((groups[-1] ?? []).isNotEmpty) _categorySection({'id': -1, 'name': 'بدون قسم'}, groups[-1]!),
      ])),
    ]);
  }

  Widget _categorySection(Map<String, Object?> category, List<Map<String, Object?>> rows) {
    final id = category['id'] as int; final total = rows.fold<int>(0, (s, r) => s + (r['amount_yer'] as num).toInt()); final closed = _closedSections.contains(id);
    return Container(margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: card, border: Border.all(color: border), borderRadius: BorderRadius.circular(10)), child: Column(children: [
      InkWell(onTap: () => setState(() { if (closed) _closedSections.remove(id); else _closedSections.add(id); }), child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13), decoration: const BoxDecoration(color: Color(0xFF1E2D42), borderRadius: BorderRadius.vertical(top: Radius.circular(9))), child: Row(children: [const Icon(Icons.folder_open, color: red, size: 18), const SizedBox(width: 7), Expanded(child: Text('${category['name']} (${rows.length})', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))), Text(Money.formatYER(total), style: const TextStyle(color: red, fontWeight: FontWeight.bold, fontSize: 12)), Icon(closed ? Icons.chevron_left : Icons.expand_more, color: sub)])),
      if (!closed) ...rows.asMap().entries.map((entry) { final row = entry.value; return Container(margin: const EdgeInsets.fromLTRB(9, 7, 9, 0), padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: card, border: Border.all(color: border), borderRadius: BorderRadius.circular(8)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Row(children: [Expanded(child: Text('عملية #${entry.key + 1} • ${row['expense_date']}', style: const TextStyle(color: sub, fontSize: 12))), Text(Money.formatYER((row['amount_yer'] as num).toInt()), style: const TextStyle(color: red, fontWeight: FontWeight.bold))]), if ((row['description'] ?? '').toString().trim().isNotEmpty) Container(margin: const EdgeInsets.only(top: 7), padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.white.withOpacity(.04), borderRadius: BorderRadius.circular(6)), child: Text(row['description'].toString(), style: const TextStyle(color: Color(0xFFE2E8F0), fontSize: 12))), Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => _delete(row), icon: const Icon(Icons.delete_outline, color: red, size: 16), label: const Text('حذف', style: TextStyle(color: red, fontSize: 12))))])); }),
      if (!closed) const SizedBox(height: 8),
    ]));
  }

  Widget _form() => ListView(padding: const EdgeInsets.all(16), children: [
    DropdownButtonFormField<int>(value: _newCategoryMode ? -1 : _categoryId, isExpanded: true, dropdownColor: card, style: const TextStyle(color: Colors.white), decoration: _dec('النوع / القسم *'), items: [..._categories.map((c) => DropdownMenuItem(value: c['id'] as int, child: Text(c['name'].toString()))), const DropdownMenuItem(value: -1, child: Text('+ قسم / نوع جديد', style: TextStyle(color: Color(0xFF60A5FA))))], onChanged: (v) => setState(() { _newCategoryMode = v == -1; if (!_newCategoryMode) _categoryId = v; })),
    if (_newCategoryMode) ...[const SizedBox(height: 14), TextField(controller: _newCategory, style: const TextStyle(color: Colors.white), decoration: _dec('اسم القسم الجديد *'))],
    const SizedBox(height: 16), TextField(controller: _amount, keyboardType: TextInputType.number, style: const TextStyle(color: Colors.white), decoration: _dec('المبلغ بالريال اليمني *')),
    const SizedBox(height: 16), const Text('التاريخ *', style: TextStyle(color: sub, fontSize: 13)), OutlinedButton.icon(onPressed: () async { final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime(2100), builder: (c, child) => Theme(data: ThemeData.dark(), child: child!)); if (d != null) setState(() => _date = d); }, icon: const Icon(Icons.calendar_month), label: Text(_dateText(_date)), style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: border))),
    const SizedBox(height: 16), TextField(controller: _note, maxLines: 3, style: const TextStyle(color: Colors.white), decoration: _dec('ملاحظة (اختياري)')),
    const SizedBox(height: 22), FilledButton(onPressed: _saving ? null : _save, style: FilledButton.styleFrom(backgroundColor: red, padding: const EdgeInsets.all(14)), child: _saving ? const CircularProgressIndicator() : const Text('حفظ عملية الدفع')),
  ]);
}
