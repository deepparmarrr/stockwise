import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../dashboard/dashboard_screen.dart';
import '../inventory/inventory_screens.dart';
import '../products/products_screens.dart';
import '../sales/sales_screens.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    const pages = <Widget>[DashboardScreen(), ProductsScreen(), StockScreen(), SalesScreen(), MoreScreen()];
    return Scaffold(
      body: IndexedStack(index: _i, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.inventory_2_outlined), selectedIcon: Icon(Icons.inventory_2), label: 'Products'),
          NavigationDestination(icon: Icon(Icons.warehouse_outlined), selectedIcon: Icon(Icons.warehouse), label: 'Stock'),
          NavigationDestination(icon: Icon(Icons.point_of_sale_outlined), selectedIcon: Icon(Icons.point_of_sale), label: 'Sales'),
          NavigationDestination(icon: Icon(Icons.menu), label: 'More'),
        ],
      ),
    );
  }
}

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAdminProvider);
    Widget tile(IconData i, String t, String path) => Card(
          child: ListTile(leading: Icon(i), title: Text(t), trailing: const Icon(Icons.chevron_right), onTap: () => context.push(path)),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        tile(Icons.category_outlined, 'Categories', '/categories'),
        tile(Icons.local_shipping_outlined, 'Suppliers', '/suppliers'),
        if (isAdmin) tile(Icons.shopping_cart_outlined, 'Purchases', '/purchases'),
        tile(Icons.bar_chart_outlined, 'Reports', '/reports'),
        tile(Icons.notifications_outlined, 'Notifications', '/notifications'),
        tile(Icons.person_outline, 'Profile', '/profile'),
      ]),
    );
  }
}
