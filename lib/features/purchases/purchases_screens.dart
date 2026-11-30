import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/utils.dart';
import '../../core/widgets.dart';

class PurchasesScreen extends ConsumerWidget {
  const PurchasesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAdminProvider);
    final async = ref.watch(colProvider('purchases'));
    return Scaffold(
      appBar: AppBar(title: const Text('Purchases')),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(onPressed: () => context.push('/purchases/new'), icon: const Icon(Icons.add), label: const Text('New purchase'))
          : null,
      body: !isAdmin
          ? const EmptyState(icon: Icons.lock_outline, message: 'Only admins can view purchases.')
          : asyncView<List<M>>(async, (all) {
              final list = [...all]..sort((a, b) => toDate(b['createdAt']).compareTo(toDate(a['createdAt'])));
              if (list.isEmpty) return const EmptyState(icon: Icons.shopping_cart_outlined, message: 'No purchases yet.');
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final p = list[i];
                  return Card(
                    child: ListTile(
                      onTap: () => showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => _PurchaseDetail(purchase: p)),
                      leading: const CircleAvatar(child: Icon(Icons.shopping_cart)),
                      title: Text('${p['invoiceNo']} • ${p['supplierName']}'),
                      subtitle: Text(fmtDate(p['createdAt'])),
                      trailing: Text(money(n(p['totalAmount'])), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  );
                },
              );
            }),
    );
  }
}

class _PurchaseDetail extends ConsumerWidget {
  const _PurchaseDetail({required this.purchase});
  final M purchase;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = (ref.watch(colProvider('purchase_items')).value ?? <M>[]).where((i) => i['purchaseId'] == purchase['id']).toList();
    return Padding(
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Invoice ${purchase['invoiceNo']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          Text('${purchase['supplierName']} • ${fmtDate(purchase['createdAt'])}', style: const TextStyle(color: Colors.grey)),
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
            Text(money(n(purchase['totalAmount'])), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          ]),
        ]),
      ),
    );
  }
}

class _Line {
  _Line(this.product, double price)
      : qty = TextEditingController(text: '1'),
        price = TextEditingController(text: qtyText(price));
  final M product;
  final TextEditingController qty;
  final TextEditingController price;
  void dispose() {
    qty.dispose();
    price.dispose();
  }
}

class NewPurchaseScreen extends ConsumerStatefulWidget {
  const NewPurchaseScreen({super.key});
  @override
  ConsumerState<NewPurchaseScreen> createState() => _NewPurchaseScreenState();
}

class _NewPurchaseScreenState extends ConsumerState<NewPurchaseScreen> {
  String? _supplier;
  final List<_Line> _lines = [];
  final String _key = DateTime.now().microsecondsSinceEpoch.toString();
  bool _busy = false;

  @override
  void dispose() {
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  num get _total => _lines.fold<num>(0, (a, l) => a + (double.tryParse(l.qty.text) ?? 0) * (double.tryParse(l.price.text) ?? 0));

  Future<void> _add() async {
    final products = (ref.read(colProvider('products')).value ?? <M>[]).where(isActive).toList();
    final p = await pickProduct(context, products);
    if (p == null) return;
    if (_lines.any((l) => l.product['id'] == p['id'])) {
      if (mounted) toast(context, 'Product already added');
      return;
    }
    setState(() => _lines.add(_Line(p, n(p['purchasePrice']).toDouble())));
  }

  Future<void> _save() async {
    final suppliers = ref.read(colProvider('suppliers')).value ?? <M>[];
    final sup = suppliers.where((s) => s['id'] == _supplier).toList();
    if (sup.isEmpty) {
      toast(context, 'Select a supplier');
      return;
    }
    final items = <M>[];
    for (final l in _lines) {
      final q = double.tryParse(l.qty.text.trim());
      final pr = double.tryParse(l.price.text.trim());
      if (q == null || q <= 0 || pr == null || pr < 0) {
        toast(context, 'Check quantity and price for ${l.product['name']}');
        return;
      }
      items.add(<String, dynamic>{'productId': l.product['id'], 'qty': q, 'price': pr});
    }
    if (items.isEmpty) {
      toast(context, 'Add at least one product');
      return;
    }
    setState(() => _busy = true);
    try {
      final r = await ref.read(repoProvider)!.createPurchase(key: _key, supplier: sup.first, items: items);
      if (!mounted) return;
      toast(context, 'Purchase ${r['invoiceNo']} saved • ${money(n(r['total']))}');
      context.pop();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final suppliers = (ref.watch(colProvider('suppliers')).value ?? <M>[]).where(isActive).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('New purchase')),
      body: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            DropdownButtonFormField<String>(
              initialValue: _supplier,
              decoration: dec('Supplier'),
              items: [for (final s in suppliers) DropdownMenuItem(value: '${s['id']}', child: Text('${s['supplierName']}'))],
              onChanged: (v) => setState(() => _supplier = v),
            ),
            if (suppliers.isEmpty) const Padding(padding: EdgeInsets.only(top: 4), child: Text('Add a supplier first (More → Suppliers).', style: TextStyle(color: Colors.grey, fontSize: 12))),
            const SectionTitle('Items'),
            if (_lines.isEmpty) const EmptyState(icon: Icons.add_shopping_cart, message: 'No items yet. Tap “Add product”.'),
            for (var i = 0; i < _lines.length; i++)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text('${_lines[i].product['name']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          final l = _lines.removeAt(i);
                          l.dispose();
                          setState(() {});
                        },
                      ),
                    ]),
                    Row(children: [
                      Expanded(child: TextField(controller: _lines[i].qty, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('Quantity'), onChanged: (_) => setState(() {}))),
                      const SizedBox(width: 10),
                      Expanded(child: TextField(controller: _lines[i].price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('Unit price'), onChanged: (_) => setState(() {}))),
                    ]),
                    const SizedBox(height: 6),
                    Text('Subtotal: ${money((double.tryParse(_lines[i].qty.text) ?? 0) * (double.tryParse(_lines[i].price.text) ?? 0))}', style: const TextStyle(color: Colors.grey)),
                  ]),
                ),
              ),
            OutlinedButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Add product')),
          ]),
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
                    const Text('Grand total', style: TextStyle(color: Colors.grey)),
                    Text(money(_total), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  ]),
                ),
                FilledButton.icon(onPressed: _busy ? null : _save, icon: const Icon(Icons.check), label: Text(_busy ? 'Saving…' : 'Save purchase')),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
