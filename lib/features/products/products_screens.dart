import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/utils.dart';
import '../../core/widgets.dart';

class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});
  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  final _q = TextEditingController();
  String? _cat;
  String _sort = 'name';
  bool _archived = false;
  int _limit = 20;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _details(M p, Map<String, String> catName, bool isAdmin) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${p['name']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Kv('SKU', '${p['sku']}'),
            Kv('Category', catName['${p['categoryId']}'] ?? ''),
            Kv('Description', '${p['description'] ?? ''}'),
            Kv('Purchase price', money(n(p['purchasePrice']))),
            Kv('Selling price', money(n(p['sellingPrice']))),
            Kv('Current stock', '${qtyText(n(p['currentStock']))} ${p['unit'] ?? ''}'),
            Kv('Minimum stock', qtyText(n(p['minimumStock']))),
            Kv('Status', stockLabel(stockStatus(n(p['currentStock']), n(p['minimumStock'])))),
            Kv('Created', fmtDate(p['createdAt'])),
            if (isAdmin) ...[
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.edit),
                    label: const Text('Edit'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      context.push('/products/edit', extra: p);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    icon: Icon(isActive(p) ? Icons.archive : Icons.unarchive),
                    label: Text(isActive(p) ? 'Archive' : 'Restore'),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      try {
                        await ref.read(repoProvider)!.setActive('products', '${p['id']}', !isActive(p));
                      } catch (e) {
                        if (mounted) toast(context, errText(e));
                      }
                    },
                  ),
                ),
              ]),
            ],
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(isAdminProvider);
    final cats = (ref.watch(colProvider('categories')).value ?? <M>[]).where(isActive).toList();
    final catName = {for (final c in ref.watch(colProvider('categories')).value ?? <M>[]) '${c['id']}': '${c['name']}'};
    final async = ref.watch(colProvider('products'));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Products'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort),
            onSelected: (v) => setState(() => _sort = v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'name', child: Text('Name (A–Z)')),
              PopupMenuItem(value: 'stock', child: Text('Stock (low first)')),
              PopupMenuItem(value: 'price', child: Text('Price (high first)')),
            ],
          ),
        ],
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(onPressed: () => context.push('/products/edit'), icon: const Icon(Icons.add), label: const Text('Add'))
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(controller: _q, decoration: dec('Search name or SKU', icon: Icons.search), onChanged: (_) => setState(() => _limit = 20)),
        ),
        SizedBox(
          height: 48,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
            Padding(padding: const EdgeInsets.all(4), child: ChoiceChip(label: const Text('All'), selected: _cat == null, onSelected: (_) => setState(() => _cat = null))),
            for (final c in cats)
              Padding(
                padding: const EdgeInsets.all(4),
                child: ChoiceChip(label: Text('${c['name']}'), selected: _cat == c['id'], onSelected: (_) => setState(() => _cat = '${c['id']}')),
              ),
            Padding(padding: const EdgeInsets.all(4), child: FilterChip(label: const Text('Archived'), selected: _archived, onSelected: (v) => setState(() => _archived = v))),
          ]),
        ),
        Expanded(
          child: asyncView<List<M>>(async, (all) {
            var list = all.where((p) => isActive(p) != _archived).toList();
            if (_cat != null) list = list.where((p) => p['categoryId'] == _cat).toList();
            final q = _q.text.trim().toLowerCase();
            if (q.isNotEmpty) list = list.where((p) => '${p['name']} ${p['sku']}'.toLowerCase().contains(q)).toList();
            list.sort((a, b) {
              if (_sort == 'stock') return n(a['currentStock']).compareTo(n(b['currentStock']));
              if (_sort == 'price') return n(b['sellingPrice']).compareTo(n(a['sellingPrice']));
              return '${a['name']}'.toLowerCase().compareTo('${b['name']}'.toLowerCase());
            });
            if (list.isEmpty) {
              return EmptyState(icon: Icons.inventory_2_outlined, message: all.isEmpty ? 'No products yet.${isAdmin ? '\nTap Add to create your first product.' : ''}' : 'No products match your filters.');
            }
            final shown = list.take(_limit).toList();
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
              itemCount: shown.length + (list.length > _limit ? 1 : 0),
              itemBuilder: (_, i) {
                if (i == shown.length) {
                  return TextButton(onPressed: () => setState(() => _limit += 20), child: Text('Load more (${list.length - _limit} remaining)'));
                }
                final p = shown[i];
                final s = stockStatus(n(p['currentStock']), n(p['minimumStock']));
                return Card(
                  child: ListTile(
                    onTap: () => _details(p, catName, isAdmin),
                    leading: const CircleAvatar(child: Icon(Icons.inventory_2)),
                    title: Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${p['sku']} • ${money(n(p['sellingPrice']))}'),
                    trailing: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('${qtyText(n(p['currentStock']))} ${p['unit'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      StatusChip(s),
                    ]),
                  ),
                );
              },
            );
          }),
        ),
      ]),
    );
  }
}

class ProductFormScreen extends ConsumerStatefulWidget {
  const ProductFormScreen({super.key, this.product});
  final M? product;
  @override
  ConsumerState<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends ConsumerState<ProductFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _sku = TextEditingController();
  final _desc = TextEditingController();
  final _buy = TextEditingController();
  final _sell = TextEditingController();
  final _stock = TextEditingController(text: '0');
  final _min = TextEditingController(text: '5');
  final _img = TextEditingController();
  String? _cat;
  String _unit = 'pcs';
  bool _busy = false;
  static const _units = ['pcs', 'kg', 'g', 'l', 'ml', 'box', 'pack', 'dozen'];

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    if (p != null) {
      _name.text = '${p['name']}';
      _sku.text = '${p['sku']}';
      _desc.text = '${p['description'] ?? ''}';
      _buy.text = qtyText(n(p['purchasePrice']));
      _sell.text = qtyText(n(p['sellingPrice']));
      _stock.text = qtyText(n(p['currentStock']));
      _min.text = qtyText(n(p['minimumStock']));
      _img.text = '${p['imageUrl'] ?? ''}';
      _cat = p['categoryId'] as String?;
      _unit = _units.contains(p['unit']) ? '${p['unit']}' : 'pcs';
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _sku, _desc, _buy, _sell, _stock, _min, _img]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _num(String? v) {
    final x = double.tryParse((v ?? '').trim());
    if (x == null) return 'Enter a number';
    if (x < 0) return 'Cannot be negative';
    return null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final data = <String, dynamic>{
        'name': _name.text.trim(),
        'sku': _sku.text.trim().toUpperCase(),
        'description': _desc.text.trim(),
        'categoryId': _cat,
        'purchasePrice': double.parse(_buy.text.trim()),
        'sellingPrice': double.parse(_sell.text.trim()),
        'minimumStock': double.parse(_min.text.trim()),
        'unit': _unit,
        'imageUrl': _img.text.trim(),
      };
      if (widget.product == null) data['currentStock'] = double.parse(_stock.text.trim());
      final synced = await ref.read(repoProvider)!.saveProduct(widget.product?['id'] as String?, data);
      if (!mounted) return;
      toast(context, synced ? 'Product saved' : 'Saved offline — will sync when you are online');
      context.pop();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = (ref.watch(colProvider('categories')).value ?? <M>[]).where(isActive).toList();
    if (_cat != null && !cats.any((c) => c['id'] == _cat)) _cat = null;
    final edit = widget.product != null;
    Widget gap() => const SizedBox(height: 12);
    return Scaffold(
      appBar: AppBar(title: Text(edit ? 'Edit product' : 'New product')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(controller: _name, decoration: dec('Product name'), validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null),
          gap(),
          TextFormField(controller: _sku, decoration: dec('SKU (unique)'), textCapitalization: TextCapitalization.characters, validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null),
          gap(),
          DropdownButtonFormField<String?>(
            initialValue: _cat,
            decoration: dec('Category'),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('None (uncategorized)')),
              for (final c in cats) DropdownMenuItem<String?>(value: '${c['id']}', child: Text('${c['name']}')),
            ],
            onChanged: (v) => setState(() => _cat = v),
          ),
          if (cats.isEmpty) const Padding(padding: EdgeInsets.only(top: 4), child: Text('Tip: add categories from More → Categories.', style: TextStyle(color: Colors.grey, fontSize: 12))),
          gap(),
          TextFormField(controller: _desc, decoration: dec('Description'), maxLines: 2),
          gap(),
          Row(children: [
            Expanded(child: TextFormField(controller: _buy, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('Purchase price'), validator: _num)),
            const SizedBox(width: 12),
            Expanded(child: TextFormField(controller: _sell, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('Selling price'), validator: _num)),
          ]),
          gap(),
          Row(children: [
            Expanded(
              child: TextFormField(
                controller: _stock,
                enabled: !edit,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: dec(edit ? 'Stock (use Stock tab)' : 'Opening stock'),
                validator: _num,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: TextFormField(controller: _min, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('Minimum stock'), validator: _num)),
          ]),
          gap(),
          DropdownButtonFormField<String>(
            initialValue: _unit,
            decoration: dec('Unit'),
            items: [for (final u in _units) DropdownMenuItem(value: u, child: Text(u))],
            onChanged: (v) => setState(() => _unit = v ?? 'pcs'),
          ),
          gap(),
          TextFormField(controller: _img, decoration: dec('Image URL (optional)'), keyboardType: TextInputType.url),
          const SizedBox(height: 20),
          FilledButton(onPressed: _busy ? null : _save, child: Padding(padding: const EdgeInsets.all(12), child: Text(_busy ? 'Saving…' : 'Save product'))),
        ]),
      ),
    );
  }
}
