import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../core/widgets.dart';

class StockScreen extends ConsumerStatefulWidget {
  const StockScreen({super.key});
  @override
  ConsumerState<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends ConsumerState<StockScreen> {
  final _q = TextEditingController();
  StockStatus? _filter;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(isAdminProvider);
    final async = ref.watch(colProvider('products'));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventory'),
        actions: [IconButton(tooltip: 'Stock history', icon: const Icon(Icons.history), onPressed: () => context.push('/stock/history'))],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(controller: _q, decoration: dec('Search product or SKU', icon: Icons.search), onChanged: (_) => setState(() {})),
        ),
        SizedBox(
          height: 48,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
            Padding(padding: const EdgeInsets.all(4), child: ChoiceChip(label: const Text('All'), selected: _filter == null, onSelected: (_) => setState(() => _filter = null))),
            for (final s in StockStatus.values)
              Padding(padding: const EdgeInsets.all(4), child: ChoiceChip(label: Text(stockLabel(s)), selected: _filter == s, onSelected: (_) => setState(() => _filter = s))),
          ]),
        ),
        Expanded(
          child: asyncView<List<M>>(async, (all) {
            final q = _q.text.trim().toLowerCase();
            final list = all.where(isActive).where((p) {
              if (q.isNotEmpty && !'${p['name']} ${p['sku']}'.toLowerCase().contains(q)) return false;
              if (_filter != null && stockStatus(n(p['currentStock']), n(p['minimumStock'])) != _filter) return false;
              return true;
            }).toList()
              ..sort((a, b) => '${a['name']}'.toLowerCase().compareTo('${b['name']}'.toLowerCase()));
            if (list.isEmpty) return const EmptyState(icon: Icons.warehouse_outlined, message: 'No products to show.');
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final p = list[i];
                final s = stockStatus(n(p['currentStock']), n(p['minimumStock']));
                return Card(
                  child: ListTile(
                    onTap: isAdmin ? () => showAdjustSheet(context, p) : null,
                    title: Text('${p['name']}'),
                    subtitle: Text('SKU ${p['sku']} • min ${qtyText(n(p['minimumStock']))}'),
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

void showAdjustSheet(BuildContext context, M product) {
  showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => AdjustSheet(product: product));
}

class AdjustSheet extends ConsumerStatefulWidget {
  const AdjustSheet({super.key, required this.product});
  final M product;
  @override
  ConsumerState<AdjustSheet> createState() => _AdjustSheetState();
}

class _AdjustSheetState extends ConsumerState<AdjustSheet> {
  String _type = 'in';
  final _qty = TextEditingController();
  final _reason = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _qty.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final q = double.tryParse(_qty.text.trim());
    if (q == null) {
      toast(context, 'Enter a valid quantity');
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(repoProvider)!.adjustStock(productId: '${widget.product['id']}', type: _type, qty: q, reason: _reason.text);
      if (!mounted) return;
      Navigator.pop(context);
      toast(context, 'Stock updated');
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${p['name']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          Text('Current stock: ${qtyText(n(p['currentStock']))} ${p['unit'] ?? ''}', style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 14),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'in', label: Text('Stock in')),
              ButtonSegment(value: 'out', label: Text('Stock out')),
              ButtonSegment(value: 'set', label: Text('Set count')),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() => _type = s.first),
          ),
          const SizedBox(height: 12),
          TextField(controller: _qty, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec(_type == 'set' ? 'New counted quantity' : 'Quantity')),
          const SizedBox(height: 12),
          TextField(controller: _reason, decoration: dec('Reason (required)', hint: 'e.g. damaged, recount, returned')),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: _busy ? null : _apply, child: Padding(padding: const EdgeInsets.all(12), child: Text(_busy ? 'Saving…' : 'Apply'))),
          ),
        ]),
      ),
    );
  }
}

const _typeLabels = {
  'opening': 'Opening stock',
  'purchase': 'Purchase',
  'sale': 'Sale',
  'stock_in': 'Stock in',
  'stock_out': 'Stock out',
  'adjustment': 'Adjustment',
};

class StockHistoryScreen extends ConsumerStatefulWidget {
  const StockHistoryScreen({super.key});
  @override
  ConsumerState<StockHistoryScreen> createState() => _StockHistoryScreenState();
}

class _StockHistoryScreenState extends ConsumerState<StockHistoryScreen> {
  DateTimeRange? _range;
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final now = DateTime.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 1),
      initialDateRange: _range,
    );
    if (r != null) setState(() => _range = r);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(colProvider('stock_movements'));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Stock history'),
        actions: [
          IconButton(icon: const Icon(Icons.date_range), onPressed: _pick),
          if (_range != null) IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => _range = null)),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(controller: _q, decoration: dec('Filter by product', icon: Icons.search), onChanged: (_) => setState(() {})),
        ),
        Expanded(
          child: asyncView<List<M>>(async, (all) {
            final q = _q.text.trim().toLowerCase();
            final list = all.where((m) {
              if (q.isNotEmpty && !'${m['productName']}'.toLowerCase().contains(q)) return false;
              if (_range != null) {
                final d = toDate(m['createdAt']);
                if (d.isBefore(dayStart(_range!.start)) || !d.isBefore(dayStart(_range!.end).add(const Duration(days: 1)))) return false;
              }
              return true;
            }).toList()
              ..sort((a, b) => toDate(b['createdAt']).compareTo(toDate(a['createdAt'])));
            if (list.isEmpty) return const EmptyState(icon: Icons.history, message: 'No stock movements found.');
            return ListView.builder(
              itemCount: list.length,
              itemBuilder: (_, i) {
                final m = list[i];
                final up = n(m['stockAfter']) >= n(m['stockBefore']);
                return ListTile(
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text('${m['productName']}'),
                      content: Column(mainAxisSize: MainAxisSize.min, children: [
                        Kv('Type', _typeLabels['${m['type']}'] ?? '${m['type']}'),
                        Kv('Quantity', qtyText(n(m['quantity']))),
                        Kv('Before → After', '${qtyText(n(m['stockBefore']))} → ${qtyText(n(m['stockAfter']))}'),
                        Kv('Reason', '${m['reason']}'),
                        Kv('By', '${m['userName']}'),
                        Kv('When', fmtDate(m['createdAt'])),
                      ]),
                      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
                    ),
                  ),
                  leading: CircleAvatar(
                    backgroundColor: (up ? emerald : danger).withAlpha(34),
                    child: Icon(up ? Icons.arrow_upward : Icons.arrow_downward, color: up ? emerald : danger),
                  ),
                  title: Text('${m['productName']}'),
                  subtitle: Text('${_typeLabels['${m['type']}'] ?? m['type']} • ${m['reason']}\n${fmtDate(m['createdAt'])}'),
                  isThreeLine: true,
                  trailing: Text('${up ? '+' : '-'}${qtyText(n(m['quantity']))}', style: TextStyle(fontWeight: FontWeight.w700, color: up ? emerald : danger)),
                );
              },
            );
          }),
        ),
      ]),
    );
  }
}
