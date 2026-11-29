import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../core/widgets.dart';

class SalesScreen extends ConsumerStatefulWidget {
  const SalesScreen({super.key});
  @override
  ConsumerState<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends ConsumerState<SalesScreen> {
  int _days = 7; // 1 = today, 0 = all

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(colProvider('sales'));
    return Scaffold(
      appBar: AppBar(title: const Text('Sales')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/sales/new'),
        icon: const Icon(Icons.add_shopping_cart),
        label: const Text('New sale'),
      ),
      body: Column(children: [
        SizedBox(
          height: 52,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.all(8), children: [
            for (final e in const {1: 'Today', 7: '7 days', 30: '30 days', 0: 'All'}.entries)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(label: Text(e.value), selected: _days == e.key, onSelected: (_) => setState(() => _days = e.key)),
              ),
          ]),
        ),
        Expanded(
          child: asyncView<List<M>>(async, (all) {
            final from = _days == 0 ? null : dayStart(DateTime.now()).subtract(Duration(days: _days - 1));
            final list = all.where((s) => from == null || !toDate(s['createdAt']).isBefore(from)).toList()
              ..sort((a, b) => toDate(b['createdAt']).compareTo(toDate(a['createdAt'])));
            if (list.isEmpty) return const EmptyState(icon: Icons.receipt_long_outlined, message: 'No sales in this period.');
            final total = list.fold<num>(0, (a, s) => a + n(s['totalAmount']));
            return Column(children: [
              Card(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                child: ListTile(
                  leading: const Icon(Icons.payments, color: emerald),
                  title: Text(money(total), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  subtitle: Text('${list.length} invoices'),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final s = list[i];
                    return Card(
                      child: ListTile(
                        onTap: () => showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => _SaleDetail(sale: s)),
                        leading: const CircleAvatar(child: Icon(Icons.receipt_long)),
                        title: Text('${s['invoiceNo']}'),
                        subtitle: Text('${s['customerName'] == '' ? 'Walk-in' : s['customerName']} • ${s['paymentMethod']}\n${fmtDate(s['createdAt'])}'),
                        isThreeLine: true,
                        trailing: Text(money(n(s['totalAmount'])), style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    );
                  },
                ),
              ),
            ]);
          }),
        ),
      ]),
    );
  }
}

class _SaleDetail extends ConsumerWidget {
  const _SaleDetail({required this.sale});
  final M sale;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = (ref.watch(colProvider('sale_items')).value ?? <M>[]).where((i) => i['saleId'] == sale['id']).toList();
    return Padding(
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Invoice ${sale['invoiceNo']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          Text(fmtDate(sale['createdAt']), style: const TextStyle(color: Colors.grey)),
          const Divider(),
          for (final i in items)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('${i['productName']}'),
              subtitle: Text('${qtyText(n(i['quantity']))} × ${money(n(i['unitPrice']))}'),
              trailing: Text(money(n(i['subtotal']))),
            ),
          const Divider(),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Total', style: TextStyle(fontWeight: FontWeight.w700)),
            Text(money(n(sale['totalAmount'])), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          ]),
        ]),
      ),
    );
  }
}

class PosScreen extends ConsumerStatefulWidget {
  const PosScreen({super.key});
  @override
  ConsumerState<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends ConsumerState<PosScreen> {
  final _q = TextEditingController();
  final Map<String, int> _cart = {};
  String _key = DateTime.now().microsecondsSinceEpoch.toString();
  bool _busy = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _checkout() async {
    final info = await showDialog<Map<String, String>>(context: context, builder: (_) => const _CheckoutDialog());
    if (info == null) return;
    setState(() => _busy = true);
    try {
      final r = await ref.read(repoProvider)!.createSale(
            key: _key,
            customer: info['customer'] ?? '',
            payment: info['payment'] ?? 'Cash',
            items: <M>[for (final e in _cart.entries) <String, dynamic>{'productId': e.key, 'qty': e.value}],
          );
      if (!mounted) return;
      setState(() {
        _cart.clear();
        _key = DateTime.now().microsecondsSinceEpoch.toString();
      });
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: emerald, size: 48),
          title: const Text('Sale completed'),
          content: Text('Invoice ${r['invoiceNo']}\nTotal ${money(n(r['total']))}'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(colProvider('products'));
    final all = (async.value ?? <M>[]).where(isActive).toList();
    final byId = {for (final p in all) '${p['id']}': p};
    num total = 0;
    var count = 0;
    _cart.forEach((id, q) {
      final p = byId[id];
      if (p != null) {
        total += q * n(p['sellingPrice']);
        count += q;
      }
    });
    final q = _q.text.trim().toLowerCase();
    final list = all.where((p) => '${p['name']} ${p['sku']}'.toLowerCase().contains(q)).toList()
      ..sort((a, b) => '${a['name']}'.toLowerCase().compareTo('${b['name']}'.toLowerCase()));

    return Scaffold(
      appBar: AppBar(title: const Text('New sale')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(controller: _q, decoration: dec('Search products', icon: Icons.search), onChanged: (_) => setState(() {})),
        ),
        Expanded(
          child: async.isLoading && !async.hasValue
              ? const Loading()
              : list.isEmpty
                  ? const EmptyState(icon: Icons.inventory_2_outlined, message: 'No products found.')
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final p = list[i];
                        final id = '${p['id']}';
                        final stock = n(p['currentStock']);
                        final qty = _cart[id] ?? 0;
                        return ListTile(
                          title: Text('${p['name']}'),
                          subtitle: Text('${money(n(p['sellingPrice']))} • ${qtyText(stock)} ${p['unit'] ?? ''} in stock'),
                          trailing: stock <= 0
                              ? const StatusChip(StockStatus.outOfStock)
                              : Row(mainAxisSize: MainAxisSize.min, children: [
                                  if (qty > 0) ...[
                                    IconButton(
                                      icon: const Icon(Icons.remove_circle_outline),
                                      onPressed: () => setState(() {
                                        if (qty <= 1) {
                                          _cart.remove(id);
                                        } else {
                                          _cart[id] = qty - 1;
                                        }
                                      }),
                                    ),
                                    Text('$qty', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                                  ],
                                  IconButton(
                                    icon: const Icon(Icons.add_circle, color: royal),
                                    onPressed: qty >= stock ? null : () => setState(() => _cart[id] = qty + 1),
                                  ),
                                ]),
                        );
                      },
                    ),
        ),
        Material(
          elevation: 8,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('$count item(s)', style: const TextStyle(color: Colors.grey)),
                    Text(money(total), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    const Text('Final prices are verified by the server', style: TextStyle(fontSize: 11, color: Colors.grey)),
                  ]),
                ),
                if (_cart.isNotEmpty) IconButton(tooltip: 'Clear cart', onPressed: () => setState(_cart.clear), icon: const Icon(Icons.delete_outline)),
                FilledButton.icon(
                  onPressed: (count == 0 || _busy) ? null : _checkout,
                  icon: const Icon(Icons.check),
                  label: Text(_busy ? 'Processing…' : 'Checkout'),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _CheckoutDialog extends StatefulWidget {
  const _CheckoutDialog();
  @override
  State<_CheckoutDialog> createState() => _CheckoutDialogState();
}

class _CheckoutDialogState extends State<_CheckoutDialog> {
  final _name = TextEditingController();
  String _pay = 'Cash';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Complete sale'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(controller: _name, decoration: dec('Customer name (optional)')),
        const SizedBox(height: 12),
        Wrap(spacing: 8, children: [
          for (final m in const ['Cash', 'UPI', 'Card'])
            ChoiceChip(label: Text(m), selected: _pay == m, onSelected: (_) => setState(() => _pay = m)),
        ]),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, {'customer': _name.text.trim(), 'payment': _pay}), child: const Text('Confirm')),
      ],
    );
  }
}
