import 'package:flutter/material.dart';

import 'database/app_database.dart';
import 'repositories/store_repository.dart';
import 'screens/contacts_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/debts_screen.dart';
import 'screens/expenses_screen.dart';
import 'screens/inventory_screen.dart';
import 'screens/login_screen.dart';
import 'screens/purchases_screen.dart';
import 'screens/sales_screen.dart';
import 'screens/saved_invoices_screen.dart';
import 'screens/temporary_product_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MahasebakApp());
}

class MahasebakApp extends StatelessWidget {
  const MahasebakApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'محاسبك',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Cairo',
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF10B981)),
      ),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const _AppBootstrap(),
    );
  }
}

/// يفتح قاعدة البيانات أولاً ثم يستعيد آخر متجر محلي؛ لا يحتاج الإنترنت.
class _AppBootstrap extends StatefulWidget {
  const _AppBootstrap();

  @override
  State<_AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<_AppBootstrap> {
  int? _storeId;
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _restoreLocalStore();
  }

  Future<void> _restoreLocalStore() async {
    try {
      await AppDatabase.instance.database;
      final store = await StoreRepository.instance.getLatestStore();
      if (!mounted) return;
      setState(() {
        _storeId = (store?['id'] as num?)?.toInt();
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const _StartupMessage(message: 'جارٍ تجهيز قاعدة البيانات...');
    }
    if (_error != null) {
      return _StartupFailure(
        message: 'تعذر فتح قاعدة البيانات المحلية',
        details: '$_error',
        onRetry: () {
          setState(() => _loading = true);
          _restoreLocalStore();
        },
      );
    }
    if (_storeId == null) {
      return LoginScreen(onRegistered: (id) {
        setState(() => _storeId = id);
      });
    }
    return _MainNavigation(storeId: _storeId!);
  }
}

/// يربط أسماء التنقل الصادرة من القائمة الرئيسية بالشاشات المنفذة.
class _MainNavigation extends StatelessWidget {
  const _MainNavigation({required this.storeId});
  final int storeId;

  void _open(BuildContext context, String route) {
    late final Widget page;
    switch (route) {
      case 'inventory':
        page = InventoryScreen(onBack: () => Navigator.of(context).pop());
        break;
      case 'temporary_products':
        page = TemporaryProductScreen(onBack: () => Navigator.of(context).pop());
        break;
      case 'sales':
        page = SalesScreen(onBack: () => Navigator.of(context).pop());
        break;
      case 'purchases':
        page = PurchasesScreen(onBack: () => Navigator.of(context).pop());
        break;
      case 'expenses':
        page = ExpensesScreen(onBack: () => Navigator.of(context).pop());
        break;
      case 'debts':
        page = DebtsScreen(onBack: () => Navigator.of(context).pop());
        break;
      case 'contacts':
        page = ContactsScreen(onBack: () => Navigator.of(context).pop());
        break;
      case 'saved_invoices':
        page = SavedInvoicesScreen(onBack: () => Navigator.of(context).pop());
        break;
      default:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('القسم غير متاح: $route')),
        );
        return;
    }

    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        settings: RouteSettings(name: route),
        builder: (_) => page,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DashboardScreen(
      storeId: storeId,
      onNavigate: (route) => _open(context, route),
    );
  }
}

class _StartupMessage extends StatelessWidget {
  const _StartupMessage({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF0F0F0F),
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const CircularProgressIndicator(color: Color(0xFF10B981)),
            const SizedBox(height: 14),
            Text(message, style: const TextStyle(color: Colors.white)),
          ]),
        ),
      );
}

class _StartupFailure extends StatelessWidget {
  const _StartupFailure({
    required this.message,
    required this.details,
    required this.onRetry,
  });
  final String message;
  final String details;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF0F0F0F),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(message,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(details,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFF94A3B8))),
              const SizedBox(height: 16),
              FilledButton(onPressed: onRetry, child: const Text('إعادة المحاولة')),
            ]),
          ),
        ),
      );
}
