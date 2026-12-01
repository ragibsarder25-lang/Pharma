import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';
import 'screens/advisor_screen.dart';
import 'screens/expenses_screen.dart';
import 'screens/home_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/sell_screen.dart';
import 'screens/stock_screen.dart';
import 'screens/suppliers_screen.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState()..init(),
      child: const PharmaApp(),
    ),
  );
}

class PharmaApp extends StatelessWidget {
  const PharmaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PharmaPOS',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      themeMode: ThemeMode.dark,
      home: const Shell(),
    );
  }
}

class Shell extends StatelessWidget {
  const Shell({super.key});

  static const _titles = ['Dashboard', 'Sell', 'Stock', 'Profit Advisor', 'Reports'];

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (!s.ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final Widget body = switch (s.tab) {
      0 => const HomeScreen(),
      1 => const SellScreen(),
      2 => const StockScreen(),
      3 => const AdvisorScreen(),
      _ => const ReportsScreen(),
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[s.tab], style: const TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'Suppliers',
            icon: const Icon(Icons.local_shipping_outlined),
            onPressed: () => push<void>(context, const SuppliersScreen()),
          ),
          IconButton(
            tooltip: 'Expenses & rent',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => push<void>(context, const ExpensesScreen()),
          ),
        ],
      ),
      body: SafeArea(top: false, child: body),
      bottomNavigationBar: NavigationBar(
        selectedIndex: s.tab,
        onDestinationSelected: s.goTo,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: s.cartCount > 0,
              label: Text('${s.cartCount}'),
              child: const Icon(Icons.point_of_sale_outlined),
            ),
            selectedIcon: const Icon(Icons.point_of_sale),
            label: 'Sell',
          ),
          const NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Stock',
          ),
          const NavigationDestination(
            icon: Icon(Icons.lightbulb_outline),
            selectedIcon: Icon(Icons.lightbulb),
            label: 'Advisor',
          ),
          const NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Reports',
          ),
        ],
      ),
    );
  }
}
