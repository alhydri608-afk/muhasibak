import 'package:flutter/material.dart';

import '../repositories/store_repository.dart';

/// شاشة التسجيل الأولى، مبنية على تسجيل الدخول.html مع حفظ محلي فعلي.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onRegistered});

  /// تستقبل رقم سجل المتجر بعد نجاح الحفظ، لتتولى نقطة الدخول فتح الرئيسية.
  final ValueChanged<int> onRegistered;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const Color bgDeep = Color(0xFF0F0F0F);
  static const Color appSurface = Color(0xFF121824);
  static const Color cardSurface = Color(0xFF1E293B);
  static const Color accentMint = Color(0xFF4ADE80);
  static const Color accentBlue = Color(0xFF2563EB);
  static const Color textMain = Color(0xFFF8FAFC);
  static const Color textSub = Color(0xFF94A3B8);
  static const Color borderColor = Color(0xFF334155);

  final _formKey = GlobalKey<FormState>();
  final _merchant = TextEditingController();
  final _store = TextEditingController();
  final _phone = TextEditingController();
  final _province = TextEditingController();
  final _district = TextEditingController();
  String? _businessType;
  bool _saving = false;

  // قائمة المحافظات والمديريات من ملف HTML الأصلي دون استبدالها ببيانات خارجية.
  static const Map<String, List<String>> yemenData = {
    'أمانة العاصمة': ['التحرير', 'الصفية', 'السبعين', 'الوحدة', 'معين', 'الثورة', 'شعوب', 'أزعل', 'صنعاء القديمة', 'بني الحارث'],
    'صنعاء': ['سنحان وبني بهلول', 'بني حشيش', 'أرحب', 'همدان', 'جحانة', 'الحيمة الخارجية', 'الحيمة الداخلية', 'مناخة', 'نهم', 'طيال'],
    'عدن': ['كريتر (صيرة)', 'المعلا', 'التواهي', 'خور مكسر', 'الشيخ عثمان', 'المنصورة', 'دار سعد', 'البريقة'],
    'تعز': ['المظفر', 'القاهرة', 'صالة', 'التعزية', 'جبل حبشي', 'مقبنة', 'مواسط', 'الشمايتين (التربة)', 'شرعب الرونة', 'شرعب السلام', 'المخاء'],
    'الحديدة': ['الحالي', 'المينا', 'الحوك', 'باجل', 'بيت الفقيه', 'الزبيد', 'الزهرة', 'الزيدية', 'الضحى', 'الخوخة'],
    'حضرموت': ['المكلا', 'سيئون', 'تريم', 'الشحر', 'القطن', 'شبام', 'دوعن', 'غَيل باوزير', 'ريدة وقصيعر'],
    'إب': ['الظهار', 'المشنة', 'جبلة', 'يريم', 'السدة', 'النادرة', 'المخادر', 'حبيش', 'العدين', 'ذي السفال'],
    'ذمار': ['مدينة ذمار', 'عنس', 'جهران (معبر)', 'ضوران آنس', 'الحداء', 'عتمة', 'وصاب العالي', 'وصاب السافل'],
    'مأرب': ['مدينة مأرب', 'مأرب الوادي', 'صرواح', 'حريب', 'الجدعان', 'بدبدة', 'العبدية'],
    'عمران': ['مدينة عمران', 'ريدة', 'خمر', 'حوث', 'حرف سفيان', 'مسور', 'ثلاء', 'عيال سريح'],
    'صعدة': ['مدينة صعدة', 'سحار', 'حيدان', 'رازح', 'كتاف والبقع', 'مجز', 'الصفراء'],
    'حجة': ['مدينة حجة', 'عبس', 'حرض', 'المحابشة', 'كحلان عفار', 'مستبأ', 'وشحة'],
    'شبوة': ['عتق', 'بيحان', 'عسيلان', 'ميفعة', 'حبان', 'الصعيد', 'الروضة'],
    'لحج': ['الحوطة', 'تبن', 'طور الباحة', 'يافع (لبعوس)', 'الملاح', 'حبيل جبر', 'المقاطرة'],
    'البيضاء': ['مدينة البيضاء', 'رداع', 'الزاهر', 'ذي ناعم', 'السوادية', 'الولد ربيع'],
    'أبين': ['زنجبار', 'خفر', 'لودر', 'مودية', 'أحور', 'المحفد', 'رصد (يافع)'],
    'المهرة': ['الغيطة', 'سيحوت', 'قشن', 'حوف', 'شحن'],
    'الضالع': ['مدينة الضالع', 'دمت', 'قعطبة', 'الأزارق', 'الشعيب'],
    'سقطرى': ['حديبو', 'قلنسية وعبد الكوري'],
    'الجوف': ['الحزم', 'خب والشعف', 'المصلوب', 'المتون'],
    'ريمة': ['الجبين', 'كسمة', 'السلفية', 'بلاد الطعام'],
  };

  static const Map<String, String> businessTypes = {
    'grocery': 'بقالة / سوبرماركت',
    'clothes': 'ملابس وأقمشة',
    'electronics': 'إلكترونيات وهواتف',
    'pharmacy': 'صيدلية / مستلزمات طبية',
    'building': 'مواد بناء وإعمار',
    'wholesales': 'تجارة جملة',
    'other': 'مجال آخر',
  };

  @override
  void dispose() {
    _merchant.dispose();
    _store.dispose();
    _phone.dispose();
    _province.dispose();
    _district.dispose();
    super.dispose();
  }

  InputDecoration _inputDecoration(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0x8094A3B8), fontSize: 14),
        filled: true,
        fillColor: cardSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: accentBlue, width: 1.4)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFEF4444))),
      );

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: const TextStyle(color: textSub, fontSize: 13, fontWeight: FontWeight.w600)),
      );

  Widget _textField({required String label, required TextEditingController controller, required String hint, TextInputType? keyboardType, TextDirection? direction, String? Function(String?)? validator}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label(label),
      TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        textDirection: direction,
        textAlign: direction == TextDirection.ltr ? TextAlign.left : TextAlign.right,
        style: const TextStyle(color: textMain, fontSize: 14),
        decoration: _inputDecoration(hint),
        validator: validator ?? (value) => value == null || value.trim().isEmpty ? 'هذا الحقل مطلوب' : null,
      ),
    ]);
  }

  Widget _provinceField() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _label('المحافظة'),
        Autocomplete<String>(
          optionsBuilder: (value) => yemenData.keys.where((name) => name.contains(value.text.trim())),
          displayStringForOption: (option) => option,
          onSelected: (value) {
            _province.text = value;
            _district.clear();
            setState(() {});
          },
          fieldViewBuilder: (context, controller, focusNode, onSubmit) {
            if (controller.text != _province.text) controller.text = _province.text;
            return TextFormField(
              controller: controller,
              focusNode: focusNode,
              style: const TextStyle(color: textMain, fontSize: 14),
              decoration: _inputDecoration('حدد المحافظة...'),
              validator: (_) => yemenData.containsKey(_province.text.trim()) ? null : 'اختر محافظة من القائمة',
              onChanged: (value) { _province.text = value; _district.clear(); },
            );
          },
        ),
      ]);

  Widget _districtField() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _label('المديرية'),
        Autocomplete<String>(
          key: ValueKey(_province.text),
          optionsBuilder: (value) {
            final list = yemenData[_province.text.trim()] ?? const <String>[];
            return list.where((name) => name.contains(value.text.trim()));
          },
          onSelected: (value) => _district.text = value,
          fieldViewBuilder: (context, controller, focusNode, onSubmit) {
            if (controller.text != _district.text) controller.text = _district.text;
            return TextFormField(
              controller: controller,
              focusNode: focusNode,
              style: const TextStyle(color: textMain, fontSize: 14),
              decoration: _inputDecoration('حدد المديرية...'),
              onChanged: (value) => _district.text = value,
              validator: (_) {
                final list = yemenData[_province.text.trim()] ?? const <String>[];
                return list.contains(_district.text.trim()) ? null : 'اختر مديرية من القائمة';
              },
            );
          },
        ),
      ]);

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    if (_businessType == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('يرجى اختيار مجال النشاط التجاري')));
      return;
    }
    setState(() => _saving = true);
    try {
      final id = await StoreRepository.instance.saveStore(
        merchantName: _merchant.text,
        storeName: _store.text,
        phone: _phone.text,
        businessType: businessTypes[_businessType!]!,
        governorate: _province.text,
        district: _district.text,
      );
      if (!mounted) return;
      widget.onRegistered(id);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حفظ بيانات المتجر: $error')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bgDeep,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 450, minHeight: 760),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                  decoration: BoxDecoration(
                    color: appSurface,
                    border: Border.all(color: borderColor),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 40, offset: Offset(0, 20))],
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 10),
                        Column(children: [
                          Container(
                            width: 60, height: 60,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [accentBlue, Color(0xFF10B981)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: const [BoxShadow(color: Color(0x4010B981), blurRadius: 20, offset: Offset(0, 8))],
                            ),
                            alignment: Alignment.center,
                            child: const Text('📊', style: TextStyle(fontSize: 29)),
                          ),
                          const SizedBox(height: 12),
                          RichText(text: const TextSpan(style: TextStyle(fontSize: 29, fontWeight: FontWeight.w800, color: textMain, letterSpacing: -0.5), children: [TextSpan(text: 'محاسبـ'), TextSpan(text: 'ك', style: TextStyle(color: accentMint))])),
                          const SizedBox(height: 4),
                          const Text('إدارة أسهل... حسابات أدق', style: TextStyle(color: textSub, fontSize: 14, fontWeight: FontWeight.w500)),
                        ]),
                        const SizedBox(height: 24),
                        _textField(label: 'اسم التاجر (المالك)', controller: _merchant, hint: 'مثال: محمد أحمد الريمي'),
                        const SizedBox(height: 16),
                        _textField(label: 'اسم المتجر / النشاط التجاري', controller: _store, hint: 'مثال: سوبرماركت البركة'),
                        const SizedBox(height: 16),
                        _textField(label: 'رقم الهاتف', controller: _phone, hint: '77XXXXXXX', keyboardType: TextInputType.phone, direction: TextDirection.ltr),
                        const SizedBox(height: 16),
                        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          _label('مجال النشاط التجاري'),
                          DropdownButtonFormField<String>(
                            value: _businessType,
                            dropdownColor: cardSurface,
                            style: const TextStyle(color: textMain, fontSize: 14),
                            decoration: _inputDecoration('اختر مجال التجارة...'),
                            items: businessTypes.entries.map((entry) => DropdownMenuItem(value: entry.key, child: Text(entry.value))).toList(),
                            onChanged: (value) => setState(() => _businessType = value),
                            validator: (value) => value == null ? 'اختر مجال النشاط التجاري' : null,
                          ),
                        ]),
                        const SizedBox(height: 16),
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(child: _provinceField()),
                          const SizedBox(width: 12),
                          Expanded(child: _districtField()),
                        ]),
                        const SizedBox(height: 24),
                        SizedBox(
                          height: 52,
                          child: ElevatedButton(
                            onPressed: _saving ? null : _register,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: accentBlue,
                              foregroundColor: textMain,
                              disabledBackgroundColor: accentBlue.withOpacity(0.5),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              elevation: 6,
                              shadowColor: accentBlue.withOpacity(0.35),
                            ),
                            child: _saving
                                ? const SizedBox(width: 21, height: 21, child: CircularProgressIndicator(strokeWidth: 2, color: textMain))
                                : const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Text('بدء استخدام النظام', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)), SizedBox(width: 8), Text('←', style: TextStyle(fontSize: 19))]),
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Padding(
                          padding: EdgeInsets.only(top: 20),
                          child: Center(child: Text('جميع الحقوق محفوظة © 2026 لتطبيق محاسبك', style: TextStyle(color: textSub, fontSize: 12))),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
