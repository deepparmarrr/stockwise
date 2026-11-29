import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../core/widgets.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  IconData _icon(String k) {
    switch (k) {
      case 'low_stock':
        return Icons.warning_amber;
      case 'out_of_stock':
        return Icons.remove_shopping_cart;
      case 'sale':
        return Icons.point_of_sale;
      case 'purchase':
        return Icons.shopping_cart;
      default:
        return Icons.tune;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(colProvider('notifications'));
    final list = [...(async.value ?? <M>[])]..sort((a, b) => toDate(b['createdAt']).compareTo(toDate(a['createdAt'])));
    final unread = list.where((x) => x['isRead'] != true).map((x) => '${x['id']}').toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (unread.isNotEmpty)
            TextButton(
              onPressed: () async {
                try {
                  await ref.read(repoProvider)!.markRead(unread);
                } catch (e) {
                  if (context.mounted) toast(context, errText(e));
                }
              },
              child: const Text('Mark all read', style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: asyncView<List<M>>(async, (_) {
        if (list.isEmpty) return const EmptyState(icon: Icons.notifications_none, message: 'No notifications yet.');
        return ListView.builder(
          itemCount: list.length,
          itemBuilder: (_, i) {
            final x = list[i];
            final read = x['isRead'] == true;
            final kind = '${x['kind']}';
            final color = kind == 'out_of_stock' ? danger : kind == 'low_stock' ? warning : royal;
            return ListTile(
              onTap: read ? null : () => ref.read(repoProvider)!.markRead(['${x['id']}']),
              leading: CircleAvatar(backgroundColor: color.withAlpha(34), child: Icon(_icon(kind), color: color)),
              title: Text('${x['title']}', style: TextStyle(fontWeight: read ? FontWeight.w400 : FontWeight.w700)),
              subtitle: Text('${x['body']}\n${fmtDate(x['createdAt'])}'),
              isThreeLine: true,
            );
          },
        );
      }),
    );
  }
}
