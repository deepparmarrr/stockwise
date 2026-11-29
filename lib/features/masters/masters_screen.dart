import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/utils.dart';
import '../../core/widgets.dart';

class _F {
  const _F(this.key, this.label, {this.required = false, this.type = TextInputType.text});
  final String key;
  final String label;
  final bool required;
  final TextInputType type;
}

/// One screen for both Categories and Suppliers (same CRUD pattern).
class MasterScreen extends ConsumerStatefulWidget {
  const MasterScreen({super.key, required this.col});
  final String col; // 'categories' | 'suppliers'
  @override
  ConsumerState<MasterScreen> createState() => _MasterScreenState();
}

class _MasterScreenState extends ConsumerState<MasterScreen> {
  final _q = TextEditingController();
  bool _archived = false;

  bool get _isCat => widget.col == 'categories';
  String get _nameKey => _isCat ? 'name' : 'supplierName';
  String get _title => _isCat ? 'Categories' : 'Suppliers';
  List<_F> get _fields => _isCat
      ? const [_F('name', 'Category name', required: true), _F('description', 'Description')]
      : const [
          _F('supplierName', 'Supplier name', required: true),
          _F('contactPerson', 'Contact person'),
          _F('phone', 'Phone', type: TextInputType.phone),
          _F('email', 'Email', type: TextInputType.emailAddress),
          _F('address', 'Address'),
        ];

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _edit([M? item]) async {
    final data = await showModalBottomSheet<M>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _MasterForm(fields: _fields, initial: item, title: item == null ? 'Add' : 'Edit'),
    );
    if (data == null || !mounted) return;
    try {
      final synced = await ref.read(repoProvider)!.save(widget.col, item?['id'] as String?, data);
      if (mounted) toast(context, synced ? 'Saved' : 'Saved offline — will sync when you are online');
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> _toggle(M item) async {
    final active = isActive(item);
    if (active && _isCat) {
      final products = ref.read(colProvider('products')).value ?? <M>[];
      if (products.any((p) => p['categoryId'] == item['id'] && isActive(p))) {
        toast(context, 'This category still has active products. Move or archive them first.');
        return;
      }
    }
    try {
      await ref.read(repoProvider)!.setActive(widget.col, '${item['id']}', !active);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(isAdminProvider);
    final async = ref.watch(colProvider(widget.col));
    return Scaffold(
      appBar: AppBar(title: Text(_title)),
      floatingActionButton: isAdmin ? FloatingActionButton.extended(onPressed: _edit, icon: const Icon(Icons.add), label: const Text('Add')) : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: TextField(controller: _q, decoration: dec('Search', icon: Icons.search), onChanged: (_) => setState(() {})),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: FilterChip(label: const Text('Show archived'), selected: _archived, onSelected: (v) => setState(() => _archived = v)),
          ),
        ),
        Expanded(
          child: asyncView<List<M>>(async, (all) {
            final q = _q.text.trim().toLowerCase();
            final list = all.where((d) => isActive(d) != _archived).where((d) => q.isEmpty || _fields.any((f) => '${d[f.key]}'.toLowerCase().contains(q))).toList()
              ..sort((a, b) => '${a[_nameKey]}'.toLowerCase().compareTo('${b[_nameKey]}'.toLowerCase()));
            if (list.isEmpty) return EmptyState(icon: _isCat ? Icons.category_outlined : Icons.local_shipping_outlined, message: 'Nothing here yet.');
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final d = list[i];
                return Card(
                  child: ListTile(
                    onTap: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => _MasterDetail(item: d, isCat: _isCat, fields: _fields),
                    ),
                    leading: CircleAvatar(child: Icon(_isCat ? Icons.category : Icons.local_shipping)),
                    title: Text('${d[_nameKey]}'),
                    subtitle: Text(_isCat ? '${d['description'] ?? ''}' : '${d['contactPerson'] ?? ''} ${d['phone'] ?? ''}'.trim()),
                    trailing: isAdmin
                        ? PopupMenuButton<String>(
                            onSelected: (v) => v == 'edit' ? _edit(d) : _toggle(d),
                            itemBuilder: (_) => [
                              const PopupMenuItem(value: 'edit', child: Text('Edit')),
                              PopupMenuItem(value: 'toggle', child: Text(isActive(d) ? 'Archive' : 'Restore')),
                            ],
                          )
                        : null,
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

class _MasterForm extends StatefulWidget {
  const _MasterForm({required this.fields, required this.title, this.initial});
  final List<_F> fields;
  final String title;
  final M? initial;
  @override
  State<_MasterForm> createState() => _MasterFormState();
}

class _MasterFormState extends State<_MasterForm> {
  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _c = {
    for (final f in widget.fields) f.key: TextEditingController(text: '${widget.initial?[f.key] ?? ''}'),
  };

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            for (final f in widget.fields) ...[
              TextFormField(
                controller: _c[f.key],
                keyboardType: f.type,
                decoration: dec(f.label),
                validator: f.required ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null : null,
              ),
              const SizedBox(height: 12),
            ],
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  if (!_form.currentState!.validate()) return;
                  Navigator.pop<M>(context, {for (final e in _c.entries) e.key: e.value.text.trim()});
                },
                child: const Padding(padding: EdgeInsets.all(12), child: Text('Save')),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _MasterDetail extends ConsumerWidget {
  const _MasterDetail({required this.item, required this.isCat, required this.fields});
  final M item;
  final bool isCat;
  final List<_F> fields;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAdminProvider);
    final products = (ref.watch(colProvider('products')).value ?? <M>[]).where((p) => p['categoryId'] == item['id'] && isActive(p)).toList();
    final purchases = (ref.watch(colProvider('purchases')).value ?? <M>[]).where((p) => p['supplierId'] == item['id']).toList()
      ..sort((a, b) => toDate(b['createdAt']).compareTo(toDate(a['createdAt'])));
    return Padding(
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final f in fields) Kv(f.label, '${item[f.key] ?? ''}'),
          Kv('Created', fmtDate(item['createdAt'])),
          if (isCat) ...[
            const SectionTitle('Products in this category'),
            if (products.isEmpty) const Text('None'),
            for (final p in products) ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text('${p['name']}'), trailing: Text('${qtyText(n(p['currentStock']))} in stock')),
          ] else if (isAdmin) ...[
            const SectionTitle('Purchase history'),
            if (purchases.isEmpty) const Text('No purchases from this supplier yet.'),
            for (final p in purchases)
              ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text('${p['invoiceNo']}'), subtitle: Text(fmtDate(p['createdAt'])), trailing: Text(money(n(p['totalAmount'])))),
          ],
        ]),
      ),
    );
  }
}
