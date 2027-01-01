import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../repositories/product_repository.dart';
import '../utils/money.dart';

/// شاشة المخزون مبنية على المخزون.html مع ربط جميع البيانات بقاعدة SQLite.
class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  static const Color primaryBg = Color(0xFF121824);
  static const Color cardBg = Color(0xFF1E293B);
  static const Color headerBg = Color(0xFF1A2332);
  static const Color sectionHead = Color(0xFF1E2D42);
  static const Color green = Color(0xFF10B981);
  static const Color blue = Color(0xFF2563EB);
  static const Color red = Color(0xFFEF4444);
  static const Color amber = Color(0xFFF59E0B);
  static const Color textMain = Color(0xFFF8FAFC);
  static const Color textSub = Color(0xFF94A3B8);
  static const Color border = Color(0xFF334155);

  final ProductRepository _repository = ProductRepository();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _incompleteSearchController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _newCategoryController = TextEditingController();
  final TextEditingController _stockController = TextEditingController();
  final TextEditingController _costController = TextEditingController();
  final TextEditingController _saleController = TextEditingController();
  final TextEditingController _minimumController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  List<Map<String, Object?>> _categories = [];
  List<Map<String, Object?>> _products = [];
  bool _loading = true;
  bool _searchVisible = false;
  bool _showIncomplete = false;
  int? _selectedProductId;
  int? _selectedCategoryId;
  String? _imagePath;
  bool _newCategorySelected = false;
  final Set<int> _expandedCategories = {};

  @override
  void initState() {
    super.initState();
    _loadInventory();
    _searchController.addListener(() => setState(() {}));
    _incompleteSearchController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchController.dispose();
    _incompleteSearchController.dispose();
    _nameController.dispose();
    _newCategoryController.dispose();
    _stockController.dispose();
    _costController.dispose();
    _saleController.dispose();
    _minimumController.dispose();
    super.dispose();
  }

  Future<void> _loadInventory() async {
    setState(() => _loading = true);
    try {
      await _repository.ensureDefaultCategories();
      final results = await Future.wait([
        _repository.getCategories(),
        _repository.getInventoryRows(),
      ]);
      if (!mounted) return;
      setState(() {
        _categories = results[0] as List<Map<String, Object?>>;
        _products = results[1] as List<Map<String, Object?>>;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message('تعذر تحميل المخزون: $error');
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  String _missingFields(Map<String, Object?> product) {
    final missing = <String>[];
    if ((product['minimum_stock'] as num? ?? 0) <= 0) missing.add('الحد الأدنى');
    if ((product['purchase_price_yer'] as num? ?? 0) <= 0) missing.add('سعر التكلفة');
    if ((product['sale_price_yer'] as num? ?? 0) <= 0) missing.add('سعر البيع');
    if ((product['category_id'] as int?) == null) missing.add('القسم');
    if ('${product['name'] ?? ''}'.trim().isEmpty) missing.add('الاسم');
    return missing.join('، ');
  }

  bool _isIncomplete(Map<String, Object?> product) => _missingFields(product).isNotEmpty;

  List<Map<String, Object?>> get _visibleProducts {
    final query = (_showIncomplete ? _incompleteSearchController.text : _searchController.text)
        .trim()
        .toLowerCase();
    return _products.where((product) {
      if (_showIncomplete && !_isIncomplete(product)) return false;
      if (query.isEmpty) return true;
      final name = '${product['name'] ?? ''}'.toLowerCase();
      final category = '${product['category_name'] ?? ''}'.toLowerCase();
      return name.contains(query) || category.contains(query);
    }).toList();
  }

  Map<int?, List<Map<String, Object?>>> _groupProducts() {
    final groups = <int?, List<Map<String, Object?>>>{};
    for (final product in _visibleProducts) {
      final categoryId = product['category_id'] as int?;
      groups.putIfAbsent(categoryId, () => []).add(product);
    }
    return groups;
  }

  Future<void> _openProduct(Map<String, Object?> product) async {
    _selectedProductId = product['id'] as int;
    _selectedCategoryId = product['category_id'] as int?;
    _imagePath = product['image_path'] as String?;
    _newCategorySelected = false;
    _newCategoryController.clear();
    _nameController.text = '${product['name'] ?? ''}';
    _stockController.text = _number((product['current_stock'] as num?)?.toDouble() ?? 0);
    _costController.text = '${product['purchase_price_yer'] ?? 0}';
    _saleController.text = '${product['sale_price_yer'] ?? 0}';
    _minimumController.text = (product['minimum_stock'] as num? ?? 0) > 0
        ? _number((product['minimum_stock'] as num).toDouble())
        : '';
    setState(() {});
  }

  String _number(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();

  Future<void> _pickImage() async {
    try {
      final image = await _imagePicker.pickImage(source: ImageSource.gallery, imageQuality: 85);
      if (image != null) {
        final appDirectory = await getApplicationDocumentsDirectory();
        final imageDirectory = Directory(p.join(appDirectory.path, 'product_images'));
        if (!await imageDirectory.exists()) await imageDirectory.create(recursive: true);
        final extension = p.extension(image.path).isEmpty ? '.jpg' : p.extension(image.path);
        final savedPath = p.join(imageDirectory.path, 'product_${_selectedProductId}_${DateTime.now().microsecondsSinceEpoch}$extension');
        await File(image.path).copy(savedPath);
        if (mounted) setState(() => _imagePath = savedPath);
      }
    } catch (error) {
      _message('تعذر اختيار الصورة: $error');
    }
  }

  Future<void> _saveProduct() async {
    final name = _nameController.text.trim();
    final quantity = double.tryParse(_stockController.text.trim());
    final cost = int.tryParse(_costController.text.trim());
    final sale = int.tryParse(_saleController.text.trim());
    final minimum = double.tryParse(_minimumController.text.trim()) ?? 0;

    if (name.isEmpty || quantity == null || cost == null || sale == null || cost < 0 || sale < 0 || minimum < 0) {
      _message('يرجى إدخال الاسم والكمية والأسعار بصورة صحيحة');
      return;
    }

    int? categoryId = _selectedCategoryId;
    if (_newCategorySelected) {
      final categoryName = _newCategoryController.text.trim();
      if (categoryName.isEmpty) {
        _message('يرجى كتابة اسم القسم الجديد');
        return;
      }
      try {
        categoryId = await _repository.addCategory(categoryName);
      } catch (_) {
        final existing = _categories.where((c) => '${c['name']}'.trim() == categoryName);
        if (existing.isEmpty) {
          _message('تعذرت إضافة القسم؛ تحقق من الاسم');
          return;
        }
        categoryId = existing.first['id'] as int;
      }
    }

    if (categoryId == null) {
      _message('يرجى اختيار قسم للصنف');
      return;
    }
    final isIncomplete = minimum <= 0 || cost <= 0 || sale <= 0;

    try {
      // تُحفظ الكمية المباعة من سجل فواتير البيع، ولا نسمح بتعديلها يدوياً.
      await _repository.saveFromInventory(
        id: _selectedProductId!,
        name: name,
        categoryId: categoryId,
        currentStock: quantity,
        minimumStock: minimum,
        purchasePriceYer: cost,
        salePriceYer: sale,
        imagePath: _imagePath,
        status: isIncomplete ? 'temporary' : 'active',
      );
      if (!mounted) return;
      setState(() => _selectedProductId = null);
      await _loadInventory();
      _message('تم حفظ بيانات الصنف وتحديث المخزون');
    } catch (error) {
      _message('تعذر حفظ الصنف: $error');
    }
  }

  Future<void> _addCategoryFromEditor() async {
    final name = _newCategoryController.text.trim();
    if (name.isEmpty) {
      _message('اكتب اسم القسم الجديد أولاً');
      return;
    }
    try {
      final id = await _repository.addCategory(name);
      await _loadInventory();
      if (mounted) setState(() { _selectedCategoryId = id; _newCategorySelected = false; });
    } catch (_) {
      _message('القسم موجود مسبقاً أو تعذرت إضافته');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: primaryBg,
        appBar: _buildAppBar(),
        body: _selectedProductId == null ? _buildInventoryBody() : _buildProductEditor(),
        floatingActionButton: _selectedProductId == null ? _buildIncompleteFab() : null,
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() => AppBar(
        backgroundColor: headerBg,
        foregroundColor: textMain,
        elevation: 0,
        centerTitle: true,
        title: Text(
          _selectedProductId == null
              ? (_showIncomplete ? 'أكمل إعداد الأصناف' : 'المخزون والمنتجات')
              : 'تفاصيل وتعديل الصنف',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        leading: IconButton(
          onPressed: () {
            if (_selectedProductId != null) {
              setState(() => _selectedProductId = null);
            } else if (_showIncomplete) {
              setState(() => _showIncomplete = false);
            } else {
              widget.onBack();
            }
          },
          icon: const Icon(Icons.chevron_right),
        ),
        actions: [
          if (_selectedProductId == null && !_showIncomplete)
            IconButton(
              onPressed: () => setState(() => _searchVisible = !_searchVisible),
              icon: const Icon(Icons.search),
            ),
        ],
      );

  Widget _buildInventoryBody() {
    if (_loading) return const Center(child: CircularProgressIndicator(color: green));
    return Column(children: [
      if (_searchVisible || _showIncomplete)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: const BoxDecoration(color: Color(0xFF182232), border: Border(bottom: BorderSide(color: border))),
          child: _searchField(
            controller: _showIncomplete ? _incompleteSearchController : _searchController,
            hint: _showIncomplete ? 'بحث عن صنف غير مكتمل...' : 'بحث عن صنف أو قسم...',
          ),
        ),
      Expanded(
        child: _visibleProducts.isEmpty
            ? _emptyState(_showIncomplete
                ? (_products.where(_isIncomplete).isEmpty ? 'رائع! جميع الأصناف مكتملة البيانات' : 'لا توجد نتائج مطابقة للبحث')
                : 'لا توجد أصناف في المخزون بعد')
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                children: _buildCategorySections(),
              ),
      ),
    ]);
  }

  Widget _searchField({required TextEditingController controller, required String hint}) => TextField(
        controller: controller,
        style: const TextStyle(color: textMain, fontSize: 13),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: textSub, fontSize: 12),
          prefixIcon: const Icon(Icons.search, color: textSub, size: 18),
          filled: true,
          fillColor: cardBg,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: border)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: border)),
        ),
      );

  List<Widget> _buildCategorySections() {
    final groups = _groupProducts();
    final widgets = <Widget>[];
    final ordered = groups.keys.toList()
      ..sort((a, b) {
        final an = _categoryName(a);
        final bn = _categoryName(b);
        return an.compareTo(bn);
      });
    for (final categoryId in ordered) {
      final items = groups[categoryId]!;
      final expanded = _searchVisible || _showIncomplete || _expandedCategories.contains(categoryId);
      widgets.add(Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(color: cardBg, border: Border.all(color: border), borderRadius: BorderRadius.circular(10)),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          InkWell(
            onTap: () => setState(() {
              if (expanded) { _expandedCategories.remove(categoryId); } else { _expandedCategories.add(categoryId); }
            }),
            child: Container(
              color: sectionHead,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Row(children: [
                Icon(Icons.folder_open, color: _showIncomplete ? amber : blue, size: 18),
                const SizedBox(width: 7),
                Expanded(child: Text('${_categoryName(categoryId)} (${items.length})', style: const TextStyle(color: textMain, fontWeight: FontWeight.w700, fontSize: 13))),
                Icon(expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, color: textSub, size: 19),
              ]),
            ),
          ),
          if (expanded) ...items.map(_productRow),
        ]),
      ));
    }
    return widgets;
  }

  String _categoryName(int? id) {
    if (id == null) return 'بدون قسم';
    for (final category in _categories) {
      if (category['id'] == id) return '${category['name']}';
    }
    return 'بدون قسم';
  }

  Widget _productRow(Map<String, Object?> product) {
    final missing = _missingFields(product);
    final incomplete = missing.isNotEmpty;
    final stock = (product['current_stock'] as num?)?.toDouble() ?? 0;
    final salePrice = product['sale_price_yer'] as int? ?? 0;
    return InkWell(
      onTap: () => _openProduct(product),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0x1AFFFFFF)))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${product['name']}', style: const TextStyle(color: textMain, fontWeight: FontWeight.w700, fontSize: 13))),
            if (incomplete) _badge('ناقص', amber),
          ]),
          const SizedBox(height: 7),
          Wrap(spacing: 6, runSpacing: 6, children: [
            _badge('الموجود: ${_number(stock)}', green),
            _badge(salePrice > 0 ? Money.formatYER(salePrice) : 'غير محدد', const Color(0xFF60A5FA)),
            if (incomplete) _badge('ينقص: $missing', amber),
          ]),
        ]),
      ),
    );
  }

  Widget _badge(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: color.withOpacity(.14), borderRadius: BorderRadius.circular(6)),
        child: Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700)),
      );

  Widget _buildIncompleteFab() {
    final count = _products.where(_isIncomplete).length;
    return FloatingActionButton.extended(
      onPressed: () => setState(() {
        _showIncomplete = !_showIncomplete;
        _incompleteSearchController.clear();
      }),
      backgroundColor: count == 0 ? const Color(0xFF475569) : amber,
      foregroundColor: Colors.white,
      icon: const Icon(Icons.error_outline),
      label: Row(mainAxisSize: MainAxisSize.min, children: [
        const Text('أكمل الإعداد'),
        if (count > 0) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: const BoxDecoration(color: red, shape: BoxShape.circle),
            child: Text('$count', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
          ),
        ],
      ]),
    );
  }

  Widget _buildProductEditor() {
    final product = _products.firstWhere((p) => p['id'] == _selectedProductId);
    final sold = (product['sold_quantity'] as num?)?.toDouble() ?? 0;
    final stock = double.tryParse(_stockController.text) ?? 0;
    final cost = int.tryParse(_costController.text) ?? 0;
    final sale = int.tryParse(_saleController.text) ?? 0;
    return Column(children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: InkWell(
                onTap: _pickImage,
                borderRadius: BorderRadius.circular(70),
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(color: cardBg, shape: BoxShape.circle, border: Border.all(color: blue, width: 2, style: BorderStyle.solid)),
                  clipBehavior: Clip.antiAlias,
                  child: _imagePath == null
                      ? const Icon(Icons.camera_alt_outlined, color: textSub, size: 34)
                      : Image.file(File(_imagePath!), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image, color: textSub, size: 34)),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(flex: 13, child: _field('اسم الصنف *', _nameController)),
              const SizedBox(width: 10),
              Expanded(flex: 10, child: _categoryDropdown()),
            ]),
            if (_newCategorySelected) ...[
              const SizedBox(height: 10),
              _field('اسم القسم الجديد *', _newCategoryController),
              const SizedBox(height: 6),
              Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: _addCategoryFromEditor, icon: const Icon(Icons.add), label: const Text('إضافة القسم'))),
            ],
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _field('الكمية الموجودة بالمخزن *', _stockController, keyboard: const TextInputType.numberWithOptions(decimal: true), onChanged: (_) => setState(() {}))),
              const SizedBox(width: 10),
              Expanded(child: _readOnlyField('الكمية المباعة', _number(sold), note: 'تُحسب من فواتير البيع')),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _field('سعر تكلفة الوحدة *', _costController, keyboard: TextInputType.number, onChanged: (_) => setState(() {}))),
              const SizedBox(width: 10),
              Expanded(child: _field('سعر بيع الوحدة *', _saleController, keyboard: TextInputType.number, onChanged: (_) => setState(() {}))),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _readOnlyField('إجمالي قيمة الكمية الموجودة', Money.formatYER((stock * cost).round()))),
              const SizedBox(width: 10),
              Expanded(child: _readOnlyField('إجمالي قيمة الكمية المباعة', Money.formatYER((sold * sale).round()))),
            ]),
            const SizedBox(height: 10),
            _field('الحد الأدنى للكمية (تنبيه المخزون)', _minimumController, keyboard: const TextInputType.numberWithOptions(decimal: true)),
            const SizedBox(height: 14),
            const Text('ملاحظة: تعديل الكمية يسجل حركة مخزون يدوية، ولا ينشئ فاتورة مشتريات.', style: TextStyle(color: textSub, fontSize: 11, height: 1.5)),
          ],
        ),
      ),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(color: headerBg, border: Border(top: BorderSide(color: border))),
        child: SizedBox(
          width: double.infinity,
          height: 46,
          child: ElevatedButton(
            onPressed: _saveProduct,
            style: ElevatedButton.styleFrom(backgroundColor: green, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            child: const Text('حفظ التعديلات والتحديث', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    ]);
  }

  Widget _categoryDropdown() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('القسم / النوع *', style: TextStyle(color: textSub, fontSize: 11, fontWeight: FontWeight.w600)),
        const SizedBox(height: 5),
        DropdownButtonFormField<int?>(
          value: _newCategorySelected ? null : _selectedCategoryId,
          dropdownColor: cardBg,
          style: const TextStyle(color: textMain, fontSize: 12),
          decoration: _inputDecoration('اختر القسم'),
          items: [
            ..._categories.map((c) => DropdownMenuItem<int?>(value: c['id'] as int, child: Text('${c['name']}', overflow: TextOverflow.ellipsis))),
            const DropdownMenuItem<int?>(value: -1, child: Text('+ قسم جديد')),
          ],
          onChanged: (value) => setState(() {
            _newCategorySelected = value == -1;
            if (!_newCategorySelected) _selectedCategoryId = value;
          }),
        ),
      ]);

  Widget _field(String label, TextEditingController controller,
      {TextInputType? keyboard, ValueChanged<String>? onChanged}) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: textSub, fontSize: 11, fontWeight: FontWeight.w600)),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          keyboardType: keyboard,
          onChanged: onChanged,
          style: const TextStyle(color: textMain, fontSize: 13),
          decoration: _inputDecoration(''),
        ),
      ]);

  Widget _readOnlyField(String label, String value, {String? note}) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: textSub, fontSize: 11, fontWeight: FontWeight.w600)),
        const SizedBox(height: 5),
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 43),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(color: const Color(0xFF0F172A), border: Border.all(color: border), borderRadius: BorderRadius.circular(8)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: const TextStyle(color: Color(0xFF4ADE80), fontSize: 12, fontWeight: FontWeight.bold)),
            if (note != null) Text(note, style: const TextStyle(color: textSub, fontSize: 9)),
          ]),
        ),
      ]);

  InputDecoration _inputDecoration(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: textSub),
        filled: true,
        fillColor: cardBg,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: blue)),
      );

  Widget _emptyState(String message) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.check_circle_outline, color: green, size: 42),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: textSub, fontSize: 13)),
          ]),
        ),
      );
}
