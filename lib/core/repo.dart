import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'utils.dart';

/// All database writes. Stock-changing operations use Firestore transactions
/// (atomic, all-or-nothing) and idempotency keys (document id derived from key).
class Repo {
  Repo(this.bid, this.uid, this.userName);
  final String bid;
  final String uid;
  final String userName;

  static FirebaseFirestore get db => FirebaseFirestore.instance;

  // ---------------------------------------------------------------- auth
  /// True while sign-up is writing the profile, so the router does not show the setup screen.
  static final registering = ValueNotifier<bool>(false);

  static Future<void> register({
    required String name,
    required String email,
    required String password,
    required String businessName,
    String? joinCode,
  }) async {
    registering.value = true;
    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email, password: password);
      try {
        await createProfile(cred.user!, name: name, businessName: businessName, joinCode: joinCode);
      } catch (e) {
        await cred.user?.delete();
        if (e is FirebaseException && e.code == 'permission-denied' && joinCode != null) {
          throw AppException('Business code "$joinCode" is invalid or does not exist.');
        }
        rethrow;
      }
    } finally {
      registering.value = false;
    }
  }

  /// Creates the Firestore profile (and business) for an already signed-in Auth user.
  static Future<void> createProfile(User user, {required String name, required String businessName, String? joinCode}) async {
    final now = Timestamp.now();
    String bid;
    String role;
    if (joinCode != null && joinCode.trim().isNotEmpty) {
      bid = joinCode.trim();
      role = 'staff';
    } else {
      final b = db.collection('businesses').doc();
      await b.set({'name': businessName, 'ownerUid': user.uid, 'createdAt': now});
      bid = b.id;
      role = 'admin';
    }
    try {
      await db.collection('users').doc(user.uid).set({
        'name': name.trim(),
        'email': user.email ?? '',
        'role': role,
        'businessId': bid,
        'isActive': true,
        'createdAt': now,
        'updatedAt': now,
      });
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied' && role == 'staff') {
        throw AppException('Business code "$bid" does not exist. Please check with your business admin.');
      }
      rethrow;
    }
    await user.updateDisplayName(name.trim());
  }

  Future<bool> _confirm(Future<void> f) async {
    try {
      await f.timeout(const Duration(seconds: 6));
      return true;
    } on TimeoutException {
      return false; // queued locally, will sync when online
    }
  }

  // ------------------------------------------------------- master data
  /// Returns true when confirmed by the server, false when only queued offline.
  Future<bool> save(String col, String? id, M data) {
    final ref = db.collection(col).doc(id);
    final now = Timestamp.now();
    if (id == null) {
      return _confirm(ref.set({...data, 'businessId': bid, 'isActive': true, 'createdAt': now, 'updatedAt': now}));
    }
    return _confirm(ref.update({...data, 'updatedAt': now}));
  }

  Future<bool> setActive(String col, String id, bool active) =>
      _confirm(db.collection(col).doc(id).update({'isActive': active, 'updatedAt': Timestamp.now()}));

  Future<bool> saveProduct(String? id, M data) async {
    try {
      final q = await db
          .collection('products')
          .where('businessId', isEqualTo: bid)
          .where('sku', isEqualTo: data['sku'])
          .get()
          .timeout(const Duration(seconds: 5));
      if (q.docs.any((d) => d.id != id)) throw AppException('SKU "${data['sku']}" already exists in your business.');
    } on AppException {
      rethrow;
    } catch (_) {
      // If offline or network check timed out, proceed to commit batch locally
    }
    final batch = db.batch();
    final ref = db.collection('products').doc(id);
    final now = Timestamp.now();
    if (id == null) {
      batch.set(ref, {...data, 'businessId': bid, 'isActive': true, 'createdAt': now, 'updatedAt': now});
      final opening = n(data['currentStock']);
      if (opening > 0) {
        batch.set(
          db.collection('stock_movements').doc(),
          _movement(
            productId: ref.id,
            productName: '${data['name']}',
            type: 'opening',
            qty: opening,
            before: 0,
            after: opening,
            reason: 'Opening stock',
          ),
        );
      }
    } else {
      batch.update(ref, {...data, 'updatedAt': now});
    }
    return _confirm(batch.commit());
  }

  // ------------------------------------------------------------ helpers
  M _movement({
    required String productId,
    required String productName,
    required String type,
    required num qty,
    required num before,
    required num after,
    required String reason,
    String? refType,
    String? refId,
  }) =>
      {
        'businessId': bid,
        'productId': productId,
        'productName': productName,
        'type': type,
        'quantity': qty,
        'stockBefore': before,
        'stockAfter': after,
        'reason': reason,
        'refType': refType,
        'refId': refId,
        'userId': uid,
        'userName': userName,
        'createdAt': Timestamp.now(),
      };

  M _notif(String title, String body, String kind) => {
        'businessId': bid,
        'title': title,
        'body': body,
        'kind': kind,
        'isRead': false,
        'createdAt': Timestamp.now(),
      };

  void _stockAlert(Transaction tx, String name, num after, num min) {
    if (after <= 0) {
      tx.set(db.collection('notifications').doc(), _notif('Out of stock', '$name is out of stock.', 'out_of_stock'));
    } else if (after <= min) {
      tx.set(db.collection('notifications').doc(),
          _notif('Low stock', '$name is low (${qtyText(after)} left, minimum ${qtyText(min)}).', 'low_stock'));
    }
  }

  // ------------------------------------------------------------ purchase
  /// items: [{productId, qty, price}]
  Future<M> createPurchase({required String key, required M supplier, required List<M> items}) async {
    if (items.isEmpty) throw AppException('Add at least one product.');
    final pid = '${bid}_P$key';
    final pRef = db.collection('purchases').doc(pid);
    final invoice = 'PUR-${key.length >= 8 ? key.substring(key.length - 8) : key}';
    M result = {};
    await db.runTransaction<void>((tx) async {
      final existing = await tx.get(pRef);
      if (existing.exists) {
        final d = existing.data()!;
        result = {'invoiceNo': d['invoiceNo'], 'total': d['totalAmount'], 'duplicate': true};
        return;
      }
      final refs = [for (final i in items) db.collection('products').doc(i['productId'] as String)];
      final snaps = <DocumentSnapshot<M>>[];
      for (final r in refs) {
        snaps.add(await tx.get(r));
      }
      num total = 0;
      for (var i = 0; i < items.length; i++) {
        final s = snaps[i];
        if (!s.exists || s.data()!['businessId'] != bid) throw AppException('A selected product no longer exists.');
        final qty = n(items[i]['qty']);
        final price = n(items[i]['price']);
        if (qty <= 0 || price < 0) throw AppException('Invalid quantity or price for ${s.data()!['name']}.');
        total += qty * price;
      }
      final now = Timestamp.now();
      tx.set(pRef, {
        'businessId': bid,
        'invoiceNo': invoice,
        'supplierId': supplier['id'],
        'supplierName': supplier['supplierName'],
        'totalAmount': total,
        'itemCount': items.length,
        'createdBy': uid,
        'idempotencyKey': key,
        'createdAt': now,
      });
      for (var i = 0; i < items.length; i++) {
        final p = snaps[i].data()!;
        final qty = n(items[i]['qty']);
        final price = n(items[i]['price']);
        final before = n(p['currentStock']);
        final after = before + qty;
        tx.set(db.collection('purchase_items').doc('${pid}_$i'), {
          'businessId': bid,
          'purchaseId': pid,
          'productId': refs[i].id,
          'productName': p['name'],
          'quantity': qty,
          'unitPrice': price,
          'subtotal': qty * price,
          'createdAt': now,
        });
        tx.update(refs[i], {'currentStock': after, 'purchasePrice': price, 'updatedAt': now});
        tx.set(
          db.collection('stock_movements').doc('${pid}_$i'),
          _movement(
            productId: refs[i].id,
            productName: '${p['name']}',
            type: 'purchase',
            qty: qty,
            before: before,
            after: after,
            reason: 'Purchase $invoice',
            refType: 'purchase',
            refId: pid,
          ),
        );
      }
      tx.set(db.collection('notifications').doc(),
          _notif('Purchase recorded', '$invoice from ${supplier['supplierName']} • ${money(total)}', 'purchase'));
      result = {'invoiceNo': invoice, 'total': total};
    });
    return result;
  }

  // ---------------------------------------------------------------- sale
  /// items: [{productId, qty}] — prices are read from the database, never from the client.
  Future<M> createSale({
    required String key,
    required String customer,
    required String payment,
    required List<M> items,
  }) async {
    if (items.isEmpty) throw AppException('Cart is empty.');
    final sid = '${bid}_S$key';
    final sRef = db.collection('sales').doc(sid);
    final invoice = 'INV-${key.length >= 8 ? key.substring(key.length - 8) : key}';
    M result = {};
    await db.runTransaction<void>((tx) async {
      final existing = await tx.get(sRef);
      if (existing.exists) {
        final d = existing.data()!;
        result = {'invoiceNo': d['invoiceNo'], 'total': d['totalAmount'], 'duplicate': true};
        return;
      }
      final refs = [for (final i in items) db.collection('products').doc(i['productId'] as String)];
      final snaps = <DocumentSnapshot<M>>[];
      for (final r in refs) {
        snaps.add(await tx.get(r));
      }
      num total = 0;
      num cost = 0;
      for (var i = 0; i < items.length; i++) {
        final s = snaps[i];
        if (!s.exists || s.data()!['businessId'] != bid) throw AppException('A selected product no longer exists.');
        final p = s.data()!;
        if (p['isActive'] == false) throw AppException('${p['name']} is archived.');
        final qty = n(items[i]['qty']);
        if (qty <= 0) throw AppException('Invalid quantity for ${p['name']}.');
        final stock = n(p['currentStock']);
        if (qty > stock) {
          throw AppException('Insufficient stock for ${p['name']}: only ${qtyText(stock)} available.');
        }
        total += qty * n(p['sellingPrice']);
        cost += qty * n(p['purchasePrice']);
      }
      final now = Timestamp.now();
      tx.set(sRef, {
        'businessId': bid,
        'invoiceNo': invoice,
        'customerName': customer,
        'paymentMethod': payment,
        'totalAmount': total,
        'totalCost': cost,
        'itemCount': items.length,
        'createdBy': uid,
        'idempotencyKey': key,
        'createdAt': now,
      });
      for (var i = 0; i < items.length; i++) {
        final p = snaps[i].data()!;
        final qty = n(items[i]['qty']);
        final price = n(p['sellingPrice']);
        final before = n(p['currentStock']);
        final after = before - qty;
        tx.set(db.collection('sale_items').doc('${sid}_$i'), {
          'businessId': bid,
          'saleId': sid,
          'productId': refs[i].id,
          'productName': p['name'],
          'sku': p['sku'],
          'quantity': qty,
          'unitPrice': price,
          'subtotal': qty * price,
          'createdAt': now,
        });
        tx.update(refs[i], {'currentStock': after, 'updatedAt': now});
        tx.set(
          db.collection('stock_movements').doc('${sid}_$i'),
          _movement(
            productId: refs[i].id,
            productName: '${p['name']}',
            type: 'sale',
            qty: qty,
            before: before,
            after: after,
            reason: 'Sale $invoice',
            refType: 'sale',
            refId: sid,
          ),
        );
        _stockAlert(tx, '${p['name']}', after, n(p['minimumStock']));
      }
      tx.set(db.collection('notifications').doc(), _notif('Sale completed', '$invoice • ${money(total)}', 'sale'));
      result = {'invoiceNo': invoice, 'total': total};
    });
    return result;
  }

  // ------------------------------------------------------ stock adjust
  /// type: 'in' | 'out' | 'set'
  Future<void> adjustStock({
    required String productId,
    required String type,
    required num qty,
    required String reason,
  }) async {
    if (qty < 0 || (type != 'set' && qty == 0)) throw AppException('Enter a valid quantity.');
    if (reason.trim().isEmpty) throw AppException('Please enter a reason.');
    final ref = db.collection('products').doc(productId);
    await db.runTransaction<void>((tx) async {
      final s = await tx.get(ref);
      if (!s.exists || s.data()!['businessId'] != bid) throw AppException('Product not found.');
      final p = s.data()!;
      final before = n(p['currentStock']);
      num after;
      String mtype;
      num moved;
      if (type == 'in') {
        after = before + qty;
        mtype = 'stock_in';
        moved = qty;
      } else if (type == 'out') {
        if (qty > before) throw AppException('Cannot remove ${qtyText(qty)}: only ${qtyText(before)} in stock.');
        after = before - qty;
        mtype = 'stock_out';
        moved = qty;
      } else {
        after = qty;
        mtype = 'adjustment';
        moved = (qty - before).abs();
      }
      tx.update(ref, {'currentStock': after, 'updatedAt': Timestamp.now()});
      tx.set(
        db.collection('stock_movements').doc(),
        _movement(
          productId: productId,
          productName: '${p['name']}',
          type: mtype,
          qty: moved,
          before: before,
          after: after,
          reason: reason.trim(),
        ),
      );
      tx.set(db.collection('notifications').doc(),
          _notif('Stock adjusted', '${p['name']}: ${qtyText(before)} → ${qtyText(after)} (${reason.trim()})', 'adjustment'));
      _stockAlert(tx, '${p['name']}', after, n(p['minimumStock']));
    });
  }

  // ------------------------------------------------------ notifications
  Future<void> markRead(List<String> ids) async {
    final batch = db.batch();
    for (final id in ids) {
      batch.update(db.collection('notifications').doc(id), {'isRead': true});
    }
    await batch.commit();
  }
}
