import 'package:flutter/material.dart';

import '../repositories/dashboard_repository.dart';
import '../repositories/store_repository.dart';

/// الشاشة الرئيسية مبنية على القائمة الرئيسية.html.
/// التنقل إلى الشاشات الفرعية يمر عبر onNavigate حتى تُربط كل شاشة عند تنفيذها.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.storeId, required this.onNavigate});

  final int storeId;
  final ValueChanged<String> onNavigate;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const Color primary = Color(0xFF2A3B50);
  static const Color accentBlue = Color(0xFF2563EB);
  static const Color bg = Color(0xFFF8FAFC);
  static const Color card = Color(0xFFFFFFFF);
  static const Color textMain = Color(0xFF1E293B);
  static const Color textSub = Color(0xFF64748B);
  static const Color danger = Color(0xFFEF4444);
  static const Color drawerBg = Color(0xFF121824);
  static const Color drawerCard = Color(0xFF1E293B);
  static const Color mint = Color(0xFF10B981);
  static const Color brightMint = Color(0xFF4ADE80);
  static const Color drawerSub = Color(0xFF94A3B8);
  static const Color border = Color(0xFF334155);

  Map<String, Object?>? _store;
  List<Map<String, Object?>> _wallets = [];
  List<Map<String, Object?>> _lowStock = [];
  bool _loading = true;
  bool _drawerOpen = false;
  bool _walletExpanded = true;
  bool _backupExpanded = true;
  bool _darkMode = true;
  bool _autoBackup = true;

  final _merchantController = TextEditingController();
  final _storeController = TextEditingController();
  final _phoneController = TextEditingController();
  final _fieldController = TextEditingController();
  final _addressController = TextEditingController();
  final _walletController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  @override
  void dispose() {
    _merchantController.dispose();
    _storeController.dispose();
    _phoneController.dispose();
    _fieldController.dispose();
    _addressController.dispose();
    _walletController.dispose();
    super.dispose();
  }

  Future<void> _loadDashboard() async {
    try {
      final results = await Future.wait([
        StoreRepository.instance.getLatestStore(),
        DashboardRepository.instance.getWallets(),
        DashboardRepository.instance.getLowStockProducts(),
        DashboardRepository.instance.getSetting('dark_mode'),
        DashboardRepository.instance.getSetting('auto_backup'),
      ]);
      if (!mounted) return;
      setState(() {
        _store = results[0] as Map<String, Object?>?;
        _wallets = results[1] as List<Map<String, Object?>>;
        _lowStock = results[2] as List<Map<String, Object?>>;
        _darkMode = (results[3] as String?) != 'false';
        _autoBackup = (results[4] as String?) != 'false';
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showMessage('تعذر تحميل بيانات الواجهة الرئيسية: $e');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  void _openDrawer() => setState(() => _drawerOpen = true);
  void _closeDrawer() => setState(() => _drawerOpen = false);

  void _openProfile() {
    _merchantController.text = '${_store?['merchant_name'] ?? ''}';
    _storeController.text = '${_store?['store_name'] ?? ''}';
    _phoneController.text = '${_store?['phone'] ?? ''}';
    _fieldController.text = '${_store?['business_type'] ?? ''}';
    _addressController.text = '${_store?['address'] ?? ''}';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _modalShell(
        title: 'بيانات العميل',
        children: [
          _modalField('اسم العميل', _merchantController),
          _modalField('اسم المتجر', _storeController),
          _modalField('رقم الهاتف', _phoneController, keyboard: TextInputType.phone),
          _modalField('المجال', _fieldController),
          _modalField('العنوان', _addressController),
          const SizedBox(height: 8),
          _submitButton('حفظ التغييرات', () async {
            if (_store == null) return;
            try {
              await StoreRepository.instance.updateStore(
                id: widget.storeId,
                merchantName: _merchantController.text,
                storeName: _storeController.text,
                phone: _phoneController.text,
                businessType: _fieldController.text,
                address: _addressController.text,
              );
              if (!mounted) return;
              Navigator.pop(context);
              await _loadDashboard();
              _showMessage('تم حفظ بيانات المتجر');
            } catch (e) {
              _showMessage('تعذر حفظ البيانات: $e');
            }
          }),
        ],
      ),
    );
  }

  void _openWalletDialog() {
    _walletController.clear();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _modalShell(
        title: 'إضافة محفظة جديدة',
        children: [
          _modalField('اسم المحفظة الإلكترونية', _walletController,
              hint: 'مثال: محفظة كاش'),
          const SizedBox(height: 8),
          _submitButton('إضافة المحفظة', () async {
            final name = _walletController.text.trim();
            if (name.isEmpty) {
              _showMessage('أدخل اسم المحفظة');
              return;
            }
            try {
              await DashboardRepository.instance.addWallet(name);
              if (!mounted) return;
              Navigator.pop(context);
              await _loadDashboard();
            } catch (e) {
              _showMessage('تعذرت إضافة المحفظة: قد يكون الاسم مستخدماً بالفعل');
            }
          }),
        ],
      ),
    );
  }

  Widget _modalShell({required String title, required List<Widget> children}) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .85),
          decoration: const BoxDecoration(
            color: drawerCard,
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            border: Border(top: BorderSide(color: border)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Expanded(child: Text(title, style: const TextStyle(color: Color(0xFFF8FAFC), fontSize: 16, fontWeight: FontWeight.w700))),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: drawerSub)),
              ]),
              ...children,
            ]),
          ),
        ),
      ),
    );
  }

  Widget _modalField(String label, TextEditingController controller,
      {String? hint, TextInputType? keyboard}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: drawerSub, fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          keyboardType: keyboard,
          textDirection: keyboard == TextInputType.phone ? TextDirection.ltr : TextDirection.rtl,
          style: const TextStyle(color: Color(0xFFF8FAFC), fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: drawerSub),
            filled: true,
            fillColor: drawerBg,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: border)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: border)),
          ),
        ),
      ]),
    );
  }

  Widget _submitButton(String label, VoidCallback onPressed) => SizedBox(
        height: 44,
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(backgroundColor: mint, foregroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
          child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      );

  void _openAbout() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _modalShell(title: 'عن تطبيق محاسبك', children: const [
        Text('محاسبك هو تطبيق محاسبي صُمم لأصحاب المحلات والمنشآت الصغيرة والمتوسطة.', style: TextStyle(color: Color(0xFFF8FAFC), height: 1.6)),
        SizedBox(height: 12),
        _AboutBox(title: 'العمل بدون إنترنت', description: 'يعمل التطبيق دون الحاجة إلى الإنترنت في معظم وظائفه.', icon: Icons.wifi_off),
        SizedBox(height: 8),
        _AboutBox(title: 'النسخ الاحتياطي', description: 'يمكن الاحتفاظ بنسخة احتياطية من بيانات المتجر واستعادتها.', icon: Icons.cloud_outlined),
        SizedBox(height: 8),
        _AboutBox(title: 'الاشتراك', description: 'تُدار الاشتراكات خارج التطبيق وفق آلية الاشتراك المعتمدة.', icon: Icons.receipt_long),
        SizedBox(height: 12),
        Divider(color: border),
        Text('شكراً لاستخدامك محاسبك وثقتك بنا. ❤️', textAlign: TextAlign.center, style: TextStyle(color: drawerSub, fontSize: 12)),
        SizedBox(height: 4),
        Text('مع تحيات مبرمج التطبيق', textAlign: TextAlign.center, style: TextStyle(color: drawerSub, fontSize: 12)),
        Text('محمد الحيدري', textAlign: TextAlign.center, style: TextStyle(color: brightMint, fontWeight: FontWeight.w700)),
      ]),
    );
  }

  Widget _menuCard({required IconData icon, required String label, required String route, bool invoice = false, bool temporary = false}) {
    return Material(
      color: invoice ? accentBlue : card,
      borderRadius: BorderRadius.circular(invoice ? 20 : 16),
      elevation: invoice ? 5 : 1,
      shadowColor: invoice ? accentBlue.withOpacity(.3) : Colors.black.withOpacity(.04),
      child: InkWell(
        borderRadius: BorderRadius.circular(invoice ? 20 : 16),
        onTap: () => widget.onNavigate(route),
        child: Container(
          constraints: BoxConstraints(minHeight: invoice ? 88 : 94),
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: invoice ? 18 : 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(invoice ? 20 : 16),
            border: Border.all(color: temporary ? const Color(0xFFF59E0B) : (invoice ? Colors.transparent : const Color(0xFFE2E8F0))),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 25, color: invoice ? Colors.white : (temporary ? const Color(0xFFF59E0B) : primary)),
            const SizedBox(height: 8),
            Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: invoice ? Colors.white : textMain)),
          ]),
        ),
      ),
    );
  }

  Widget _drawerItem({required IconData icon, required String title, VoidCallback? onTap, Widget? trailing, Widget? child}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: drawerCard, borderRadius: BorderRadius.circular(10), border: Border.all(color: border)),
      child: Column(children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(children: [Icon(icon, color: mint, size: 17), const SizedBox(width: 9), Expanded(child: Text(title, style: const TextStyle(color: Color(0xFFF8FAFC), fontSize: 12, fontWeight: FontWeight.w600))), if (trailing != null) trailing],),
          ),
        ),
        if (child != null) child,
      ]),
    );
  }

  Widget _drawerSubItem(String title, {IconData icon = Icons.chevron_left, VoidCallback? onTap, Widget? trailing}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: border, width: .6))),
        child: Row(children: [Icon(icon, color: drawerSub, size: 15), const SizedBox(width: 8), Expanded(child: Text(title, style: const TextStyle(color: Color(0xFFF8FAFC), fontSize: 11))), if (trailing != null) trailing]),
      ),
    );
  }

  Widget _buildDrawer() {
    return Stack(children: [
      if (_drawerOpen)
        Positioned.fill(child: GestureDetector(onTap: _closeDrawer, child: Container(color: Colors.black.withOpacity(.6)))),
      AnimatedPositioned(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        top: 0,
        bottom: 0,
        right: _drawerOpen ? 0 : -270,
        width: 250,
        child: Material(
          color: drawerBg,
          elevation: 16,
          child: SafeArea(
            child: Column(children: [
              InkWell(
                onTap: () { _closeDrawer(); _openProfile(); },
                child: Container(
                  color: drawerCard,
                  padding: const EdgeInsets.fromLTRB(12, 22, 12, 16),
                  child: Row(children: [
                    Container(width: 38, height: 38, decoration: BoxDecoration(color: mint.withOpacity(.15), shape: BoxShape.circle, border: Border.all(color: mint, width: 2)), child: const Icon(Icons.person, color: mint, size: 20)),
                    const SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${_store?['merchant_name'] ?? 'اسم التاجر'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFF8FAFC), fontWeight: FontWeight.w700, fontSize: 12)),
                      Text('${_store?['store_name'] ?? 'اسم المتجر'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: drawerSub, fontSize: 10)),
                    ])),
                    const Icon(Icons.edit_note, color: drawerSub, size: 18),
                  ]),
                ),
              ),
              Expanded(child: ListView(padding: const EdgeInsets.all(8), children: [
                _drawerItem(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'محفظة إلكترونية',
                  onTap: () => setState(() => _walletExpanded = !_walletExpanded),
                  trailing: Icon(_walletExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, color: drawerSub, size: 18),
                  child: _walletExpanded ? Column(children: [
                    if (_wallets.isEmpty) _drawerSubItem('لا توجد محافظ مضافة', icon: Icons.account_balance),
                    ..._wallets.map((wallet) => _drawerSubItem('${wallet['name']}', icon: Icons.account_balance)),
                    _drawerSubItem('إضافة اسم محفظة جديدة', icon: Icons.add_circle_outline, onTap: _openWalletDialog),
                  ]) : null,
                ),
                _drawerItem(
                  icon: Icons.cloud_upload_outlined,
                  title: 'النسخ الاحتياطي',
                  onTap: () => setState(() => _backupExpanded = !_backupExpanded),
                  trailing: Icon(_backupExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, color: drawerSub, size: 18),
                  child: _backupExpanded ? Column(children: [
                    _drawerSubItem('نسخ احتياطي تلقائياً', icon: Icons.sync, trailing: Switch(value: _autoBackup, activeColor: mint, onChanged: (value) async { setState(() => _autoBackup = value); await DashboardRepository.instance.setSetting('auto_backup', '$value'); })),
                    _drawerSubItem('نسخ احتياطي الآن', icon: Icons.save_outlined, onTap: () => _showMessage('خدمة النسخ الاحتياطي لم تُنفذ بعد')),
                    _drawerSubItem('استعادة نسخة', icon: Icons.history, onTap: () => _showMessage('خدمة استعادة النسخة لم تُنفذ بعد')),
                  ]) : null,
                ),
                _drawerItem(icon: Icons.share_outlined, title: 'مشاركة التطبيق بلا نت', onTap: () => _showMessage('مشاركة ملف APK ستتاح بعد تجهيز نسخة التطبيق النهائية'), trailing: const Icon(Icons.chevron_left, color: drawerSub, size: 18)),
                _drawerItem(
                  icon: Icons.dark_mode_outlined,
                  title: 'الوضع المظلم',
                  trailing: Switch(value: _darkMode, activeColor: mint, onChanged: (value) async { setState(() => _darkMode = value); await DashboardRepository.instance.setSetting('dark_mode', '$value'); _showMessage('تم حفظ تفضيل الوضع المظلم؛ تطبيق المظهر العام سيُربط في مرحلة الثيمات'); }),
                ),
                _drawerItem(icon: Icons.info_outline, title: 'عن التطبيق', onTap: _openAbout, trailing: const Icon(Icons.chevron_left, color: drawerSub, size: 18)),
              ])),
            ]),
          ),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final storeName = '${_store?['store_name'] ?? 'محاسبك'}';
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bg,
        body: SafeArea(
          child: Stack(children: [
            Column(children: [
              Container(
                color: primary,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(children: [
                  IconButton(onPressed: _openDrawer, icon: const Icon(Icons.menu, color: Colors.white, size: 24), tooltip: 'القائمة الجانبية'),
                  Expanded(child: Text(storeName, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700))),
                  IconButton(onPressed: () => _showMessage('دليل المستخدم غير متاح بعد'), icon: const Icon(Icons.help_outline, color: Colors.white, size: 23), tooltip: 'دليل المستخدم'),
                ]),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Row(children: [
                            Expanded(child: _menuCard(icon: Icons.shopping_cart_outlined, label: 'المشتريات', route: 'purchases')),
                            const SizedBox(width: 16),
                            Expanded(child: _menuCard(icon: Icons.inventory_2_outlined, label: 'المخزون', route: 'inventory')),
                            const SizedBox(width: 16),
                            Expanded(child: _menuCard(icon: Icons.account_balance_wallet_outlined, label: 'المصروفات', route: 'expenses')),
                          ]),
                          const SizedBox(height: 16),
                          _menuCard(icon: Icons.request_quote_outlined, label: 'فاتورة جديدة', route: 'sales', invoice: true),
                          const SizedBox(height: 16),
                          Row(children: [
                            Expanded(child: _menuCard(icon: Icons.handshake_outlined, label: 'الديون', route: 'debts')),
                            const SizedBox(width: 16),
                            Expanded(child: _menuCard(icon: Icons.inventory_outlined, label: 'الفواتير المحفوظة', route: 'saved_invoices')),
                            const SizedBox(width: 16),
                            Expanded(child: _menuCard(icon: Icons.groups_outlined, label: 'العملاء والموردين', route: 'contacts')),
                          ]),
                          const SizedBox(height: 16),
                          _menuCard(icon: Icons.all_inbox_outlined, label: 'صنف مؤقت', route: 'temporary_products', temporary: true),
                        ]),
                      ),
              ),
              Container(
                color: card,
                padding: const EdgeInsets.only(top: 14, bottom: 12),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFE2E8F0)))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Row(children: [Icon(Icons.warning_amber_rounded, color: danger, size: 18), SizedBox(width: 8), Text('أصناف توشك على النفاد', style: TextStyle(color: danger, fontSize: 12, fontWeight: FontWeight.w700))]),
                  ),
                  SizedBox(
                    height: 70,
                    child: _lowStock.isEmpty
                        ? const Center(child: Text('لا توجد أصناف قاربت على النفاد', style: TextStyle(color: textSub, fontSize: 11)))
                        : ListView.separated(
                            reverse: true,
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            itemCount: _lowStock.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 12),
                            itemBuilder: (context, index) {
                              final product = _lowStock[index];
                              return Container(
                                width: 130,
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(color: const Color(0xFFFEF2F2), border: Border.all(color: const Color(0xFFFCA5A5)), borderRadius: BorderRadius.circular(12)),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                                  Text('${product['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: textMain, fontSize: 11, fontWeight: FontWeight.w700)),
                                  Text('المتبقي: ${product['current_stock']} ', style: const TextStyle(color: danger, fontSize: 10, fontWeight: FontWeight.w600)),
                                ]),
                              );
                            },
                          ),
                  ),
                ]),
              ),
            ]),
            _buildDrawer(),
          ]),
        ),
      ),
    );
  }
}

class _AboutBox extends StatelessWidget {
  const _AboutBox({required this.title, required this.description, required this.icon});
  final String title;
  final String description;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: const Color(0xFF121824), borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFF334155))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: const Color(0xFF4ADE80), size: 18),
          const SizedBox(width: 8),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: Color(0xFF4ADE80), fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Text(description, style: const TextStyle(color: Color(0xFFF8FAFC), fontSize: 11, height: 1.5)),
          ])),
        ]),
      );
}
