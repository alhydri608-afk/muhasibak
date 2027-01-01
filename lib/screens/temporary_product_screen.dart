import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../repositories/product_repository.dart';
import '../utils/money.dart';

/// شاشة إضافة صنف مؤقت، مطابقة لمنطق صنف مؤقت.html.
class TemporaryProductScreen extends StatefulWidget {
  const TemporaryProductScreen({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  State<TemporaryProductScreen> createState() => _TemporaryProductScreenState();
}

class _TemporaryProductScreenState extends State<TemporaryProductScreen> {
  static const Color primaryBg = Color(0xFF121824);
  static const Color cardBg = Color(0xFF1E293B);
  static const Color headerBg = Color(0xFF1A2332);
  static const Color green = Color(0xFF10B981);
  static const Color blue = Color(0xFF2563EB);
  static const Color amber = Color(0xFFF59E0B);
  static const Color textMain = Color(0xFFF8FAFC);
  static const Color textSub = Color(0xFF94A3B8);
  static const Color border = Color(0xFF334155);

  final _formKey = GlobalKey<FormState>();
  final ProductRepository _repository = ProductRepository();
  final ImagePicker _imagePicker = ImagePicker();
  final _nameController = TextEditingController();
  final _newCategoryController = TextEditingController();
  final _quantityController = TextEditingController();
  final _soldController = TextEditingController(text: '0');
  final _costController = TextEditingController();
  final _saleController = TextEditingController();
  final _minimumController = TextEditingController();

  List<Map<String, Object?>> _categories = [];
  int? _categoryId;
  bool _newCategory = false;
  bool _saving = false;
  String? _imagePath;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _newCategoryController.dispose();
    _quantityController.dispose();
    _soldController.dispose();
    _costController.dispose();
    _saleController.dispose();
    _minimumController.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    try {
      await _repository.ensureDefaultCategories();
      final rows = await _repository.getCategories();
      if (!mounted) return;
      setState(() {
        _categories = rows;
        _categoryId ??= rows.isEmpty ? null : rows.first['id'] as int;
      });
    } catch (error) {
      _message('تعذر تحميل الأقسام: $error');
    }
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  int? _optionalInteger(TextEditingController controller) {
    final value = controller.text.trim();
    if (value.isEmpty) return null;
    return int.tryParse(value);
  }

  double? _optionalDouble(TextEditingController controller) {
    final value = controller.text.trim();
    if (value.isEmpty) return null;
    return double.tryParse(value);
  }

  String get _stockTotal {
    final quantity = _optionalDouble(_quantityController);
    final cost = _optionalInteger(_costController);
    if (quantity == null || cost == null) return 'لم يحدد بعد';
    return Money.formatYER((quantity * cost).round());
  }

  String get _soldTotal {
    final sold = _optionalDouble(_soldController) ?? 0;
    final sale = _optionalInteger(_saleController) ?? 0;
    return Money.formatYER((sold * sale).round());
  }

  Widget _calculatedField(String label, String value) {
    return Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _label(label),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 13),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(value, style: const TextStyle(color: Color(0xFF4ADE80), fontSize: 13, fontWeight: FontWeight.bold)),
        ),
      ]),
    );
  }

  Future<void> _pickImage() async {
    try {
      final selected = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (selected == null) return;
      final appDirectory = await getApplicationDocumentsDirectory();
      final directory = Directory(p.join(appDirectory.path, 'product_images'));
      if (!await directory.exists()) await directory.create(recursive: true);
      final extension = p.extension(selected.path).isEmpty ? '.jpg' : p.extension(selected.path);
      final path = p.join(directory.path, 'temporary_${DateTime.now().microsecondsSinceEpoch}$extension');
      await File(selected.path).copy(path);
      if (mounted) setState(() => _imagePath = path);
    } catch (error) {
      _message('تعذر اختيار الصورة: $error');
    }
  }

  Future<int?> _resolveCategory() async {
    if (!_newCategory) return _categoryId;
    final name = _newCategoryController.text.trim();
    if (name.isEmpty) {
      _message('اكتب اسم القسم الجديد');
      return null;
    }
    try {
      final id = await _repository.addCategory(name);
      await _loadCategories();
      return id;
    } catch (_) {
      final existing = _categories.where(
        (row) => '${row['name']}'.trim() == name,
      );
      if (existing.isNotEmpty) return existing.first['id'] as int;
      _message('تعذرت إضافة القسم؛ ربما يوجد قسم بالاسم نفسه');
      return null;
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    final sale = int.tryParse(_saleController.text.trim());
    final quantity = _optionalDouble(_quantityController);
    final sold = _optionalDouble(_soldController) ?? 0;
    final cost = _optionalInteger(_costController);
    final minimum = _optionalDouble(_minimumController);

    if (sale == null || (quantity != null && quantity < 0) || sold < 0 ||
        (cost != null && cost < 0) || (minimum != null && minimum < 0)) {
      _message('تحقق من القيم؛ لا تقبل الأرقام السالبة');
      return;
    }

    setState(() => _saving = true);
    try {
      final categoryId = await _resolveCategory();
      if (categoryId == null) {
        setState(() => _saving = false);
        return;
      }
      await _repository.createTemporary(
        name: _nameController.text,
        categoryId: categoryId,
        salePriceYer: sale,
        currentStock: quantity,
        initialSoldQuantity: sold,
        purchasePriceYer: cost,
        minimumStock: minimum,
        imagePath: _imagePath,
      );
      if (!mounted) return;
      _message('تم حفظ الصنف المؤقت بنجاح');
      widget.onBack();
    } catch (error) {
      _message('تعذر حفظ الصنف: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  InputDecoration _decoration(String hint, {bool readOnly = false}) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
        filled: true,
        fillColor: readOnly ? const Color(0xFF0F172A) : cardBg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: blue),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      );

  Widget _field({
    required String label,
    required TextEditingController controller,
    String hint = '',
    bool required = false,
    bool readOnly = false,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
    VoidCallback? onChanged,
  }) {
    return Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: RichText(
            text: TextSpan(
              style: const TextStyle(fontSize: 12, color: textSub, fontFamily: 'Cairo'),
              children: [
                TextSpan(text: label),
                if (required) const TextSpan(text: ' *', style: TextStyle(color: amber)),
              ],
            ),
          ),
        ),
        TextFormField(
          controller: controller,
          readOnly: readOnly,
          keyboardType: keyboardType,
          style: TextStyle(
            color: readOnly ? const Color(0xFF4ADE80) : textMain,
            fontSize: 13,
            fontWeight: readOnly ? FontWeight.bold : FontWeight.normal,
          ),
          decoration: _decoration(hint, readOnly: readOnly),
          validator: validator,
          onChanged: (_) => onChanged?.call(),
        ),
      ]),
    );
  }

  Widget _row(List<Widget> children) => Padding(
        padding: const EdgeInsets.only(bottom: 13),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            children[i],
          ],
        ]),
      );

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: const TextStyle(color: textSub, fontSize: 12)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: primaryBg,
      appBar: AppBar(
        backgroundColor: headerBg,
        elevation: 0,
        centerTitle: true,
        title: const Text('إضافة صنف مؤقت', style: TextStyle(color: textMain, fontSize: 16, fontWeight: FontWeight.w700)),
        leading: IconButton(
          icon: const Icon(Icons.chevron_right, color: textMain),
          onPressed: widget.onBack,
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: border),
        ),
      ),
      body: Form(
        key: _formKey,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: amber.withOpacity(.07),
                    border: Border.all(color: amber.withOpacity(.25)),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Text(
                    'يمكن حفظ الصنف بعد تعبئة اسم الصنف والقسم وسعر البيع فقط. باقي البيانات يمكن إكمالها لاحقاً.',
                    style: TextStyle(color: Color(0xFFFBBF24), fontSize: 12, height: 1.5),
                  ),
                ),
                Center(
                  child: InkWell(
                    onTap: _pickImage,
                    borderRadius: BorderRadius.circular(60),
                    child: Container(
                      width: 92,
                      height: 92,
                      margin: const EdgeInsets.only(bottom: 22),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: cardBg,
                        border: Border.all(color: border, width: 2),
                        image: _imagePath == null
                            ? null
                            : DecorationImage(image: FileImage(File(_imagePath!)), fit: BoxFit.cover),
                      ),
                      child: _imagePath == null
                          ? const Icon(Icons.camera_alt_outlined, color: textSub, size: 32)
                          : null,
                    ),
                  ),
                ),
                _row([
                  _field(
                    label: 'اسم الصنف', controller: _nameController,
                    hint: 'اسم الصنف', required: true,
                    validator: (value) => (value == null || value.trim().isEmpty) ? 'اسم الصنف مطلوب' : null,
                  ),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _label('القسم / النوع *'),
                      DropdownButtonFormField<int?>(
                        value: _newCategory ? -1 : _categoryId,
                        dropdownColor: cardBg,
                        style: const TextStyle(color: textMain, fontSize: 13),
                        decoration: _decoration('اختر القسم'),
                        items: [
                          ..._categories.map((row) => DropdownMenuItem<int?>(
                                value: row['id'] as int,
                                child: Text('${row['name']}'),
                              )),
                          const DropdownMenuItem<int?>(value: -1, child: Text('+ قسم جديد')),
                        ],
                        onChanged: (value) => setState(() {
                          _newCategory = value == -1;
                          _categoryId = value == -1 ? null : value;
                        }),
                        validator: (_) => (!_newCategory && _categoryId == null) ? 'القسم مطلوب' : null,
                      ),
                    ]),
                  ),
                ]),
                if (_newCategory)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 13),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _label('اسم القسم الجديد *'),
                      TextFormField(
                        controller: _newCategoryController,
                        style: const TextStyle(color: textMain, fontSize: 13),
                        decoration: _decoration('اكتب اسم القسم الجديد...'),
                        validator: (value) => _newCategory && (value == null || value.trim().isEmpty)
                            ? 'اسم القسم مطلوب' : null,
                      ),
                    ]),
                  ),
                _row([
                  _field(label: 'الكمية الموجودة بالمخزن', controller: _quantityController,
                    hint: 'لم يحدد بعد', keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: () => setState(() {}),
                    validator: (v) => _validOptionalNumber(v, 'الكمية')),
                  _field(label: 'الكمية المباعة (اختياري)', controller: _soldController,
                    hint: '0', keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: () => setState(() {}),
                    validator: (v) => _validOptionalNumber(v, 'الكمية المباعة')),
                ]),
                _row([
                  _field(label: 'سعر تكلفة الوحدة', controller: _costController,
                    hint: 'لم يحدد بعد', keyboardType: TextInputType.number, onChanged: () => setState(() {}),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      final number = int.tryParse(v.trim());
                      return number == null || number < 0 ? 'أدخل سعراً صحيحاً بالأرقام الصحيحة' : null;
                    }),
                  _field(label: 'سعر بيع الوحدة', controller: _saleController,
                    hint: '0', required: true, keyboardType: TextInputType.number, onChanged: () => setState(() {}),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'سعر البيع مطلوب';
                      final n = int.tryParse(v.trim());
                      if (n == null || n < 0) return 'أدخل سعراً صحيحاً';
                      return null;
                    }),
                ]),
                _row([
                  _calculatedField('إجمالي قيمة الكمية الموجودة', _stockTotal),
                  _calculatedField('إجمالي قيمة الكمية المباعة', _soldTotal),
                ]),
                _field(
                  label: 'الحد الأدنى للكمية (اختياري)',
                  controller: _minimumController,
                  hint: 'مثال: 5',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  validator: (v) => _validOptionalNumber(v, 'الحد الأدنى'),
                ),
                const SizedBox(height: 8),
                const Text(
                  'لن يتم اعتبار الصنف مكتمل الإعداد إلا بعد إدخال البيانات المطلوبة لإكماله من شاشة الصنف.',
                  style: TextStyle(color: textSub, fontSize: 11, height: 1.5),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: const BoxDecoration(
              color: Color(0xFF151E2B),
              border: Border(top: BorderSide(color: border)),
            ),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save_outlined, size: 18),
                label: Text(_saving ? 'جارٍ الحفظ...' : 'حفظ الصنف'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: green.withOpacity(.5),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                  textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  String? _validOptionalNumber(String? value, String label) {
    if (value == null || value.trim().isEmpty) return null;
    final number = double.tryParse(value.trim());
    if (number == null || number < 0) return 'أدخل $label صحيحاً';
    return null;
  }
}
