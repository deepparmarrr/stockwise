import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/utils.dart';
import '../../core/widgets.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(profileProvider).value ?? <String, dynamic>{};
    final biz = ref.watch(businessProvider).value;
    final bizName = '${biz?['name'] ?? ''}';
    final isAdmin = p['role'] == 'admin';
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Center(child: CircleAvatar(radius: 40, child: Icon(Icons.person, size: 40))),
        const SizedBox(height: 12),
        Center(child: Text('${p['name'] ?? ''}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700))),
        Center(child: Text('${p['email'] ?? ''}', style: const TextStyle(color: Colors.grey))),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(children: [
              if (bizName.isNotEmpty) Kv('Business', bizName),
              Kv('Role', isAdmin ? 'Admin' : 'Staff'),
              Kv('Member since', fmtDate(p['createdAt'])),
            ]),
          ),
        ),
        if (isAdmin)
          Card(
            child: ListTile(
              leading: const Icon(Icons.vpn_key_outlined),
              title: const Text('Business code'),
              subtitle: Text('${p['businessId'] ?? ''}\nShare with staff so they can join as Staff.'),
              isThreeLine: true,
              trailing: IconButton(
                icon: const Icon(Icons.copy),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: '${p['businessId']}'));
                  toast(context, 'Business code copied');
                },
              ),
            ),
          ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => FirebaseAuth.instance.signOut(),
          icon: const Icon(Icons.logout),
          label: const Padding(padding: EdgeInsets.all(12), child: Text('Sign out')),
        ),
      ]),
    );
  }
}
