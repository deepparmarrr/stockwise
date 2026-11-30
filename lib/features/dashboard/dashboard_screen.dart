import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../core/widgets.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAdminProvider);
    final name = '${ref.watch(profileProvider).value?['name'] ?? ''}';
    final bizName = '${ref.watch(businessProvider).value?['name'] ?? ''}';
    final prodA = ref.watch(colProvider('products'));
    final products = (prodA.value ?? <M>[]).where(isActive).toList();
    final cats = (ref.watch(colProvider('categories')).value ?? <M>[]).where(isActive).length;
    final sups = (ref.watch(colProvider('suppliers')).value ?? <M>[]).where(isActive).length;
    final sales = ref.watch(colProvider('sales')).value ?? <M>[];
    final purchases = isAdmin ? (ref.watch(colProvider('purchases')).value ?? <M>[]) : <M>[];
    final items = ref.watch(colProvider('sale_items')).value ?? <M>[];
    final unread = (ref.watch(colProvider('notifications')).value ?? <M>[]).where((x) => x['isRead'] != true).length;

    final now = DateTime.now();
    final today = dayStart(now);
    final monthStart = DateTime(now.year, now.month);
    num sum(Iterable<M> l, String k) => l.fold<num>(0, (a, b) => a + n(b[k]));

    final todayRev = sum(sales.where((s) => !toDate(s['createdAt']).isBefore(today)), 'totalAmount');
    final monthRev = sum(sales.where((s) => !toDate(s['createdAt']).isBefore(monthStart)), 'totalAmount');
    final totalPurchases = sum(purchases, 'totalAmount');
    final totalQty = sum(products, 'currentStock');
    final valuation = products.fold<num>(0, (a, p) => a + n(p['currentStock']) * n(p['purchasePrice']));
    StockStatus st(M p) => stockStatus(n(p['currentStock']), n(p['minimumStock']));
    final low = products.where((p) => st(p) == StockStatus.lowStock).toList();
    final out = products.where((p) => st(p) == StockStatus.outOfStock).toList();

    final cutoff = today.subtract(const Duration(days: 30));
    final agg = <String, num>{};
    for (final i in items) {
      if (toDate(i['createdAt']).isBefore(cutoff)) continue;
      final k = '${i['productName']}';
      agg[k] = (agg[k] ?? 0) + n(i['quantity']);
    }
    final top = agg.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    final recent = <M>[
      for (final s in sales) <String, dynamic>{...s, 'kind': 'sale'},
      if (isAdmin)
        for (final p in purchases) <String, dynamic>{...p, 'kind': 'purchase'},
    ]..sort((a, b) => toDate(b['createdAt']).compareTo(toDate(a['createdAt'])));

    Widget quick(IconData icon, String label, VoidCallback onTap) => Expanded(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(children: [
                CircleAvatar(radius: 24, backgroundColor: royal.withAlpha(30), child: Icon(icon, color: royal)),
                const SizedBox(height: 6),
                Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
              ]),
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('StockWise'),
        actions: [
          IconButton(
            onPressed: () => context.push('/notifications'),
            icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications_outlined)),
          ),
        ],
      ),
      body: prodA.isLoading && !prodA.hasValue
          ? const Loading()
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text('Hello${name.isEmpty ? '' : ', $name'} 👋', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              Text(bizName.isNotEmpty ? bizName : 'Here is your business at a glance.', style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 10),
              Card(
                child: Row(children: [
                  if (isAdmin) quick(Icons.add_box_outlined, 'Add Product', () => context.push('/products/edit')),
                  quick(Icons.point_of_sale, 'New Sale', () => context.push('/sales/new')),
                  if (isAdmin) quick(Icons.shopping_cart_checkout, 'New Purchase', () => context.push('/purchases/new')),
                  quick(Icons.warehouse_outlined, 'Manage Stock', () => context.push('/stock')),
                ]),
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.5,
                children: [
                  StatCard(title: 'Total Products', value: '${products.length}', icon: Icons.inventory_2, color: royal),
                  StatCard(title: 'Categories', value: '$cats', icon: Icons.category, color: navy),
                  StatCard(title: 'Suppliers', value: '$sups', icon: Icons.local_shipping, color: navy),
                  StatCard(title: 'Total Stock Qty', value: qtyText(totalQty), icon: Icons.layers, color: royal),
                  StatCard(title: 'Inventory Value', value: money(valuation), icon: Icons.account_balance_wallet, color: emerald),
                  StatCard(title: "Today's Revenue", value: money(todayRev), icon: Icons.today, color: emerald),
                  StatCard(title: 'Monthly Revenue', value: money(monthRev), icon: Icons.trending_up, color: emerald),
                  StatCard(title: 'Total Purchases', value: isAdmin ? money(totalPurchases) : '—', icon: Icons.shopping_bag, color: royal),
                  StatCard(title: 'Low Stock', value: '${low.length}', icon: Icons.warning_amber, color: warning),
                  StatCard(title: 'Out of Stock', value: '${out.length}', icon: Icons.remove_shopping_cart, color: danger),
                ],
              ),
              const SectionTitle('Sales – last 7 days'),
              Card(child: Padding(padding: const EdgeInsets.all(12), child: TrendBars(values: dailyTotals(sales, 7), labels: dayLabels(7), color: emerald))),
              if (isAdmin) ...[
                const SectionTitle('Purchases – last 7 days'),
                Card(child: Padding(padding: const EdgeInsets.all(12), child: TrendBars(values: dailyTotals(purchases, 7), labels: dayLabels(7)))),
              ],
              const SectionTitle('Low-stock alerts'),
              if (low.isEmpty && out.isEmpty)
                const Card(child: ListTile(leading: Icon(Icons.check_circle, color: emerald), title: Text('All products are sufficiently stocked')))
              else
                Card(
                  child: Column(children: [
                    for (final p in [...out, ...low].take(6))
                      ListTile(
                        dense: true,
                        title: Text('${p['name']}'),
                        subtitle: Text('${qtyText(n(p['currentStock']))} left • minimum ${qtyText(n(p['minimumStock']))}'),
                        trailing: StatusChip(st(p)),
                      ),
                  ]),
                ),
              const SectionTitle('Top-selling products (30 days)'),
              if (top.isEmpty)
                const Card(child: ListTile(title: Text('No sales yet')))
              else
                Card(
                  child: Column(children: [
                    for (final e in top.take(5)) ListTile(dense: true, title: Text(e.key), trailing: Text('${qtyText(e.value)} sold', style: const TextStyle(fontWeight: FontWeight.w600))),
                  ]),
                ),
              const SectionTitle('Recent transactions'),
              if (recent.isEmpty)
                const Card(child: ListTile(title: Text('No transactions yet')))
              else
                Card(
                  child: Column(children: [
                    for (final t in recent.take(6))
                      ListTile(
                        dense: true,
                        leading: Icon(t['kind'] == 'sale' ? Icons.arrow_circle_up : Icons.arrow_circle_down, color: t['kind'] == 'sale' ? emerald : royal),
                        title: Text('${t['invoiceNo']}'),
                        subtitle: Text(fmtDate(t['createdAt'])),
                        trailing: Text(money(n(t['totalAmount'])), style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                  ]),
                ),
              const SizedBox(height: 24),
            ]),
    );
  }
}
