import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../core/widgets.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});
  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  String _period = 'week';

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(isAdminProvider);
    final now = DateTime.now();
    final today = dayStart(now);
    final from = _period == 'today'
        ? today
        : _period == 'week'
            ? today.subtract(const Duration(days: 6))
            : DateTime(now.year, now.month);
    final days = today.difference(from).inDays + 1;
    bool inRange(M r) => !toDate(r['createdAt']).isBefore(from);

    final sales = (ref.watch(colProvider('sales')).value ?? <M>[]).where(inRange).toList();
    final purchases = isAdmin ? ((ref.watch(colProvider('purchases')).value ?? <M>[]).where(inRange).toList()) : <M>[];
    final items = (ref.watch(colProvider('sale_items')).value ?? <M>[]).where(inRange).toList();
    final products = (ref.watch(colProvider('products')).value ?? <M>[]).where(isActive).toList();

    num sum(Iterable<M> l, String k) => l.fold<num>(0, (a, b) => a + n(b[k]));
    final revenue = sum(sales, 'totalAmount');
    final cost = sum(sales, 'totalCost');
    final purchaseTotal = sum(purchases, 'totalAmount');

    final topQty = <String, num>{};
    final topRev = <String, num>{};
    for (final i in items) {
      final k = '${i['productName']}';
      topQty[k] = (topQty[k] ?? 0) + n(i['quantity']);
      topRev[k] = (topRev[k] ?? 0) + n(i['subtotal']);
    }
    final top = topQty.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    final bySupplier = <String, num>{};
    for (final p in purchases) {
      final k = '${p['supplierName']}';
      bySupplier[k] = (bySupplier[k] ?? 0) + n(p['totalAmount']);
    }
    final suppliers = bySupplier.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    StockStatus st(M p) => stockStatus(n(p['currentStock']), n(p['minimumStock']));
    final low = products.where((p) => st(p) == StockStatus.lowStock).toList();
    final out = products.where((p) => st(p) == StockStatus.outOfStock).toList();
    final costValue = products.fold<num>(0, (a, p) => a + n(p['currentStock']) * n(p['purchasePrice']));
    final retailValue = products.fold<num>(0, (a, p) => a + n(p['currentStock']) * n(p['sellingPrice']));

    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'today', label: Text('Daily')),
            ButtonSegment(value: 'week', label: Text('Weekly')),
            ButtonSegment(value: 'month', label: Text('Monthly')),
          ],
          selected: {_period},
          onSelectionChanged: (s) => setState(() => _period = s.first),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.6,
          children: [
            StatCard(title: 'Revenue', value: money(revenue), icon: Icons.payments, color: emerald),
            StatCard(title: 'Invoices', value: '${sales.length}', icon: Icons.receipt_long, color: royal),
            StatCard(title: 'Gross profit', value: money(revenue - cost), icon: Icons.trending_up, color: emerald),
            StatCard(title: 'Purchases', value: isAdmin ? money(purchaseTotal) : '—', icon: Icons.shopping_bag, color: navy),
          ],
        ),
        const SectionTitle('Sales trend'),
        Card(child: Padding(padding: const EdgeInsets.all(12), child: TrendBars(values: dailyTotals(sales, days), labels: dayLabels(days), color: emerald))),
        const SectionTitle('Top selling products'),
        if (top.isEmpty)
          const Card(child: ListTile(title: Text('No sales in this period')))
        else
          Card(
            child: Column(children: [
              for (final e in top.take(8))
                ListTile(dense: true, title: Text(e.key), subtitle: Text('${qtyText(e.value)} sold'), trailing: Text(money(topRev[e.key] ?? 0), style: const TextStyle(fontWeight: FontWeight.w600))),
            ]),
          ),
        if (isAdmin) ...[
          const SectionTitle('Supplier purchase summary'),
          if (suppliers.isEmpty)
            const Card(child: ListTile(title: Text('No purchases in this period')))
          else
            Card(child: Column(children: [for (final e in suppliers) ListTile(dense: true, title: Text(e.key), trailing: Text(money(e.value), style: const TextStyle(fontWeight: FontWeight.w600)))])),
        ],
        const SectionTitle('Inventory valuation'),
        Card(
          child: Column(children: [
            ListTile(dense: true, title: const Text('Products'), trailing: Text('${products.length}')),
            ListTile(dense: true, title: const Text('Value at cost'), trailing: Text(money(costValue))),
            ListTile(dense: true, title: const Text('Value at selling price'), trailing: Text(money(retailValue))),
          ]),
        ),
        SectionTitle('Low stock (${low.length})'),
        Card(child: Column(children: [if (low.isEmpty) const ListTile(dense: true, title: Text('None')), for (final p in low) ListTile(dense: true, title: Text('${p['name']}'), trailing: Text('${qtyText(n(p['currentStock']))} / min ${qtyText(n(p['minimumStock']))}'))])),
        SectionTitle('Out of stock (${out.length})'),
        Card(child: Column(children: [if (out.isEmpty) const ListTile(dense: true, title: Text('None')), for (final p in out) ListTile(dense: true, title: Text('${p['name']}'), subtitle: Text('SKU ${p['sku']}'))])),
        const SizedBox(height: 24),
      ]),
    );
  }
}
