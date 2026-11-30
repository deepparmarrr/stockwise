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
  final Map<String, num> _cart = {};
  String _key = DateTime.now().microsecondsSinceEpoch.toString();
  bool _busy = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _editQty(M p, num currentQty, num stock) async {
    final c = TextEditingController(text: qtyText(currentQty));
    final res = await showDialog<num>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Quantity: ${p['name']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('In stock: ${qtyText(stock)} ${p['unit'] ?? ''}', style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 10),
            TextField(
              controller: c,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              decoration: dec('Quantity'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(c.text.trim());
              if (v != null && v >= 0) {
                Navigator.pop(ctx, v > stock ? stock : v);
              }
            },
            child: const Text('Set'),
          ),
        ],
      ),
    );
    if (res != null) {
      setState(() {
        if (res <= 0) {
          _cart.remove('${p['id']}');
        } else {
          _cart['${p['id']}'] = res;
        }
      });
    }
  }

  void _viewCart(Map<String, M> byId, num total) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          if (_cart.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('Cart is empty.')),
            );
          }
          return Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Cart Items', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    TextButton(
                      onPressed: () {
                        setState(_cart.clear);
                        Navigator.pop(ctx);
                      },
                      child: const Text('Clear all'),
                    ),
                  ],
                ),
                const Divider(),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final e in _cart.entries)
                        if (byId[e.key] != null)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('${byId[e.key]!['name']}'),
                            subtitle: Text('${qtyText(e.value)} × ${money(n(byId[e.key]!['sellingPrice']))} = ${money(e.value * n(byId[e.key]!['sellingPrice']))}'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline),
                                  onPressed: () {
                                    setState(() {
                                      if (e.value <= 1) {
                                        _cart.remove(e.key);
                                      } else {
                                        _cart[e.key] = e.value - 1;
                                      }
                                    });
                                    setSheetState(() {});
                                  },
                                ),
                                Text(qtyText(e.value), style: const TextStyle(fontWeight: FontWeight.w700)),
                                IconButton(
                                  icon: const Icon(Icons.add_circle_outline),
                                  onPressed: e.value >= n(byId[e.key]!['currentStock'])
                                      ? null
                                      : () {
                                          setState(() => _cart[e.key] = e.value + 1);
                                          setSheetState(() {});
                                        },
                                ),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    Text(money(total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _checkout();
                    },
                    child: const Padding(padding: EdgeInsets.all(12), child: Text('Proceed to Checkout')),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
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
    num count = 0;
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
      appBar: AppBar(
        title: const Text('New sale'),
        actions: [
          if (_cart.isNotEmpty)
            IconButton(
              tooltip: 'View cart',
              icon: Badge(label: Text('${_cart.length}'), child: const Icon(Icons.shopping_cart)),
              onPressed: () => _viewCart(byId, total),
            ),
        ],
      ),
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
                                    InkWell(
                                      onTap: () => _editQty(p, qty, stock),
                                      borderRadius: BorderRadius.circular(4),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                        child: Text(qtyText(qty), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                                      ),
                                    ),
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
                  child: InkWell(
                    onTap: _cart.isEmpty ? null : () => _viewCart(byId, total),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${qtyText(count)} item(s) in cart • Tap to view', style: const TextStyle(color: royal, fontWeight: FontWeight.w500)),
                      Text(money(total), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    ]),
                  ),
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
