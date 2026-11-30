import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'repo.dart';
import 'utils.dart';

final authProvider = StreamProvider<User?>((ref) => FirebaseAuth.instance.authStateChanges());

final profileProvider = StreamProvider<M?>((ref) {
  final user = ref.watch(authProvider).value;
  if (user == null) return Stream<M?>.value(null);
  return FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots().map((s) => s.data());
});

final bidProvider = Provider<String?>((ref) => ref.watch(profileProvider).value?['businessId'] as String?);

final isAdminProvider = Provider<bool>((ref) => ref.watch(profileProvider).value?['role'] == 'admin');

final businessProvider = StreamProvider<M?>((ref) {
  final bid = ref.watch(bidProvider);
  if (bid == null) return Stream<M?>.value(null);
  return FirebaseFirestore.instance.collection('businesses').doc(bid).snapshots().map((s) => s.data());
});

final repoProvider = Provider<Repo?>((ref) {
  final p = ref.watch(profileProvider).value;
  final u = ref.watch(authProvider).value;
  if (p == null || u == null) return null;
  return Repo('${p['businessId']}', u.uid, '${p['name'] ?? ''}');
});

/// Live list of documents of a collection that belong to the signed-in user's business.
final colProvider = StreamProvider.family<List<M>, String>((ref, name) {
  final bid = ref.watch(bidProvider);
  if (bid == null) return Stream<List<M>>.value(<M>[]);
  final isAdmin = ref.watch(isAdminProvider);
  if (!isAdmin && (name == 'purchases' || name == 'purchase_items')) {
    return Stream<List<M>>.value(<M>[]);
  }
  return FirebaseFirestore.instance
      .collection(name)
      .where('businessId', isEqualTo: bid)
      .snapshots()
      .map((s) => s.docs.map((d) => <String, dynamic>{...d.data(), 'id': d.id}).toList());
});
