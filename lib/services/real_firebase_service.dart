import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart' as real_firestore;
import 'package:cse464_common/cse464_common.dart' as common;
import 'package:firebase_auth/firebase_auth.dart' as real_auth;
import 'package:firebase_core/firebase_core.dart' as real_core;

/// Recursively converts `cloud_firestore.Timestamp` instances inside a document
/// map into `cse464_common.Timestamp` so shared UI formatters and models work
/// seamlessly across both Live Cloud Firestore and unit-test LocalStore.
Map<String, dynamic> normalizeFirestoreMap(Map<String, dynamic> raw) {
  final out = <String, dynamic>{};
  for (final entry in raw.entries) {
    out[entry.key] = _normalizeFirestoreValue(entry.value);
  }
  return out;
}

dynamic _normalizeFirestoreValue(dynamic value) {
  if (value is real_firestore.Timestamp) {
    return common.Timestamp.fromMillisecondsSinceEpoch(value.millisecondsSinceEpoch);
  }
  if (value is Map) {
    final map = <String, dynamic>{};
    value.forEach((k, v) {
      map[k.toString()] = _normalizeFirestoreValue(v);
    });
    return map;
  }
  if (value is List) {
    return value.map(_normalizeFirestoreValue).toList();
  }
  return value;
}

List<common.Record> recordsFromRealSnapshot(
  real_firestore.QuerySnapshot<Map<String, dynamic>> snap,
) {
  return snap.docs
      .map((d) => common.Record(d.id, normalizeFirestoreMap(d.data())))
      .toList();
}

String mapFirebaseAuthErrorMessage(real_auth.FirebaseAuthException e) {
  final msg = e.message ?? '';
  if (msg.contains('CONFIGURATION_NOT_FOUND')) {
    return 'Firebase Authentication is not enabled yet. Open Firebase Console -> Authentication -> Get started -> Enable Email/Password.';
  }
  switch (e.code) {
    case 'invalid-email':
      return 'Invalid email address.';
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
      return 'Invalid email or password.';
    case 'email-already-in-use':
      return 'An account already exists with this email. Please sign in.';
    case 'weak-password':
      return 'Password must be at least 6 characters.';
    case 'user-disabled':
      return 'This account has been disabled.';
    case 'too-many-requests':
      return 'Too many failed attempts. Please try again later.';
    case 'operation-not-allowed':
      return 'Email/Password sign-in is not enabled in Firebase Console.';
    case 'network-request-failed':
      return 'Network error. Check your internet connection and try again.';
    default:
      return e.message ?? 'Authentication failed (${e.code}).';
  }
}

String mapFirestoreErrorMessage(real_core.FirebaseException e) {
  switch (e.code) {
    case 'permission-denied':
      return 'Access denied by Firestore security rules. Ensure your account is authorized.';
    case 'unavailable':
      return 'Cloud Firestore is temporarily unavailable. Check your internet connection.';
    case 'failed-precondition':
      return 'A Firestore index is required for this query. Deploy firestore.indexes.json.';
    case 'not-found':
      return 'Requested record was not found in Firestore.';
    default:
      return e.message ?? e.code;
  }
}

/// Live Firebase Authentication Repository connected to Firebase Auth + Cloud Firestore.
class RealAuthRepository extends common.AuthRepository {
  final real_auth.FirebaseAuth _realAuth;
  final real_firestore.FirebaseFirestore _realDb;

  RealAuthRepository({
    real_auth.FirebaseAuth? realAuth,
    real_firestore.FirebaseFirestore? realDb,
  })  : _realAuth = realAuth ?? real_auth.FirebaseAuth.instance,
        _realDb = realDb ?? real_firestore.FirebaseFirestore.instance;

  @override
  Stream<common.User?> sessions() {
    return _realAuth.authStateChanges().map((u) {
      if (u == null) return null;
      return common.User(
        uid: u.uid,
        email: u.email ?? '',
        displayName: u.displayName,
      );
    });
  }

  @override
  Future<void> login(String email, String password) async {
    try {
      await _realAuth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on real_auth.FirebaseAuthException catch (e) {
      throw common.FirebaseAuthException(
        code: e.code,
        message: mapFirebaseAuthErrorMessage(e),
      );
    }
  }

  @override
  Future<void> register(
    String name,
    String email,
    String password, {
    Map<String, dynamic> extras = const {},
  }) async {
    try {
      final cleanName = name.trim();
      final cleanEmail = email.trim().toLowerCase();
      final cred = await _realAuth.createUserWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
      final user = cred.user;
      if (user == null) {
        throw common.FirebaseAuthException(
          code: 'internal-error',
          message: 'Registration did not return a valid user.',
        );
      }
      await user.updateDisplayName(cleanName);
      await _realDb.collection('users').doc(user.uid).set({
        'name': cleanName,
        'nameLower': cleanName.toLowerCase(),
        'email': cleanEmail,
        'createdAt': real_firestore.FieldValue.serverTimestamp(),
        ...extras,
      });
    } on real_auth.FirebaseAuthException catch (e) {
      throw common.FirebaseAuthException(
        code: e.code,
        message: mapFirebaseAuthErrorMessage(e),
      );
    } on real_core.FirebaseException catch (e) {
      throw common.FirebaseAuthException(
        code: e.code,
        message: mapFirestoreErrorMessage(e),
      );
    }
  }

  @override
  Future<void> logout() => _realAuth.signOut();
}

/// Official Firebase Authentication Service wrapper for CampusBite
/// Project ID: campusbite-f59b0 (Project #278464984329)
class RealFirebaseAuthService {
  final real_auth.FirebaseAuth _auth;

  RealFirebaseAuthService({real_auth.FirebaseAuth? auth})
      : _auth = auth ?? real_auth.FirebaseAuth.instance;

  Stream<real_auth.User?> get authStateChanges => _auth.authStateChanges();

  real_auth.User? get currentUser => _auth.currentUser;

  Future<real_auth.UserCredential> login({
    required String email,
    required String password,
  }) async {
    return await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<real_auth.UserCredential> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    if (cred.user != null) {
      await real_firestore.FirebaseFirestore.instance
          .collection('users')
          .doc(cred.user!.uid)
          .set({
        'name': name.trim(),
        'nameLower': name.trim().toLowerCase(),
        'email': email.trim().toLowerCase(),
        'createdAt': real_firestore.FieldValue.serverTimestamp(),
      });
    }
    return cred;
  }

  Future<void> logout() async {
    await _auth.signOut();
  }
}

/// Official Cloud Firestore Service for CampusBite
/// Project ID: campusbite-f59b0 (Project #278464984329)
class RealCloudFirestoreService {
  final real_firestore.FirebaseFirestore _db;

  RealCloudFirestoreService({real_firestore.FirebaseFirestore? db})
      : _db = db ?? real_firestore.FirebaseFirestore.instance;

  real_firestore.FirebaseFirestore get db => _db;

  Stream<List<common.Record>> restaurants() =>
      _db.collection('restaurants').limit(30).snapshots().map(recordsFromRealSnapshot);

  Stream<List<common.Record>> myOrders(String uid) => _db
      .collection('orders')
      .where('customerId', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map(recordsFromRealSnapshot);

  Stream<List<common.Record>> menu(String restaurantId) => _db
      .collection('restaurants')
      .doc(restaurantId)
      .collection('menuItems')
      .limit(150)
      .snapshots()
      .map((snap) {
        final list = recordsFromRealSnapshot(snap);
        list.sort((a, b) => a.text('name').toLowerCase().compareTo(b.text('name').toLowerCase()));
        return list;
      });

  Stream<List<common.Record>> kitchenOrders(String restaurantId) => _db
      .collection('orders')
      .where('restaurantId', isEqualTo: restaurantId)
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map(recordsFromRealSnapshot);

  Stream<List<common.Record>> kitchenActiveOrders(String restaurantId) => _db
      .collection('orders')
      .where('restaurantId', isEqualTo: restaurantId)
      .where('status', whereIn: ['placed', 'accepted', 'preparing', 'ready'])
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map(recordsFromRealSnapshot);

  Stream<List<common.Record>> statusHistory(String orderId) => _db
      .collection('orders')
      .doc(orderId)
      .collection('timeline')
      .orderBy('createdAt')
      .snapshots()
      .map(recordsFromRealSnapshot);

  Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    final snap = await _db.collection('users').doc(uid).get();
    if (!snap.exists || snap.data() == null) return null;
    return normalizeFirestoreMap(snap.data()!);
  }

  Stream<int> watchMyOrderCount(String uid) => _db
      .collection('orders')
      .where('customerId', isEqualTo: uid)
      .snapshots()
      .map((snap) => snap.docs.length);

  Future<void> addMenuItem(
    String restaurantId, {
    required String name,
    required String description,
    required String category,
    required int price,
    required bool isVeg,
  }) async {
    if (name.trim().isEmpty || price < 1) {
      throw StateError('Name and a positive price are required.');
    }
    await _db.collection('restaurants').doc(restaurantId).collection('menuItems').add({
      'name': name.trim(),
      'description': description.trim(),
      'category': category.trim().isEmpty ? 'General' : category.trim(),
      'price': price,
      'isVeg': isVeg,
      'available': true,
    });
  }

  Future<void> editMenuItem(
    String restaurantId,
    String itemId, {
    required String name,
    required String description,
    required String category,
    required int price,
    required bool isVeg,
  }) async {
    if (name.trim().isEmpty || price < 1) {
      throw StateError('Name and a positive price are required.');
    }
    await _db
        .collection('restaurants')
        .doc(restaurantId)
        .collection('menuItems')
        .doc(itemId)
        .update({
      'name': name.trim(),
      'description': description.trim(),
      'category': category.trim().isEmpty ? 'General' : category.trim(),
      'price': price,
      'isVeg': isVeg,
    });
  }

  Future<void> toggleAvailability(String restaurantId, String itemId, bool current) async {
    await _db
        .collection('restaurants')
        .doc(restaurantId)
        .collection('menuItems')
        .doc(itemId)
        .update({'available': !current});
  }

  /// Place order with atomic Firestore transaction and daily sequential counter per restaurant.
  Future<String> placeOrderRaw({
    required String uid,
    required String customerName,
    required common.Record restaurant,
    required List<Map<String, dynamic>> cartItems,
    required int slotMinutes,
    required Exception Function(String name) unavailableBuilder,
    required Exception Function(String name, int oldPrice, int newPrice) priceChangedBuilder,
  }) async {
    if (cartItems.isEmpty) throw StateError('Your cart is empty.');
    if (cartItems.any((i) => ((i['qty'] as num).toInt() < 1) || ((i['qty'] as num).toInt() > 20))) {
      throw StateError('Item quantity must be between 1 and 20.');
    }

    final restRef = _db.collection('restaurants').doc(restaurant.id);
    final orderRef = _db.collection('orders').doc();
    final today = DateTime.now();
    final todayKey =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';

    return _db.runTransaction((tx) async {
      final restSnap = await tx.get(restRef);
      if (!restSnap.exists || restSnap.data()?['isOpen'] != true) {
        throw StateError('This restaurant is currently closed. Ordering disabled.');
      }

      final menuSnaps = <real_firestore.DocumentSnapshot<Map<String, dynamic>>>[];
      for (final item in cartItems) {
        menuSnaps.add(await tx.get(restRef.collection('menuItems').doc(item['id'] as String)));
      }

      final orderItems = <Map<String, dynamic>>[];
      var total = 0;

      for (var idx = 0; idx < cartItems.length; idx++) {
        final doc = menuSnaps[idx];
        final item = cartItems[idx];
        final itemName = (item['name'] ?? '').toString();
        final itemPrice = (item['price'] as num).toInt();
        final itemQty = (item['qty'] as num).toInt();
        final itemNote = (item['note'] ?? '').toString();

        if (!doc.exists || doc.data()?['available'] != true) {
          throw unavailableBuilder(itemName);
        }

        final currentPrice = (doc.data()?['price'] as num).toInt();
        if (currentPrice != itemPrice) {
          throw priceChangedBuilder(itemName, itemPrice, currentPrice);
        }

        total += currentPrice * itemQty;
        orderItems.add({
          'itemId': item['id'],
          'name': doc.data()?['name'] ?? itemName,
          'price': currentPrice,
          'qty': itemQty,
          'note': itemNote,
        });
      }

      final wasToday = restSnap.data()?['counterDate'] == todayKey;
      final seq = wasToday
          ? ((restSnap.data()?['orderCounter'] as num?)?.toInt() ?? 0) + 1
          : 1;

      tx.update(restRef, {'counterDate': todayKey, 'orderCounter': seq});
      final orderNumber = seq.toString().padLeft(3, '0');

      final pickupMinutes = slotMinutes == 0 ? 10 : slotMinutes;
      final pickupTime = DateTime.now().toUtc().add(Duration(minutes: pickupMinutes));

      final historyInitial = [
        {'status': 'placed', 'at': real_firestore.Timestamp.now()}
      ];

      tx.set(orderRef, {
        'restaurantId': restaurant.id,
        'restaurantName': restaurant.text('name'),
        'customerId': uid,
        'customerName': customerName,
        'orderNumber': orderNumber,
        'items': orderItems,
        'total': total,
        'paymentMethod': 'Pay at Counter',
        'status': 'placed',
        'cancelReason': '',
        'pickupSlot': real_firestore.Timestamp.fromDate(pickupTime),
        'pickupSlotLabel': slotMinutes == 0 ? 'ASAP' : '+$slotMinutes mins',
        'createdAt': real_firestore.FieldValue.serverTimestamp(),
        'statusHistory': historyInitial,
      });

      tx.set(orderRef.collection('timeline').doc(), {
        'status': 'placed',
        'createdAt': real_firestore.FieldValue.serverTimestamp(),
        'reason': '',
      });

      return orderNumber;
    });
  }

  Future<void> advanceOrderStatus(
    common.Record order,
    String actor,
    String nextStatus, {
    String reason = '',
  }) async {
    final allowed = {
      'placed': ['accepted', 'cancelled'],
      'accepted': ['preparing', 'cancelled'],
      'preparing': ['ready'],
      'ready': ['completed'],
    };

    final ref = _db.collection('orders').doc(order.id);

    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) throw StateError('Order no longer exists.');

      final current = (snap.data()?['status'] as String? ?? '').toLowerCase();

      if (actor == 'customer') {
        if (current != 'placed') {
          throw StateError(
            'Cannot cancel: Order was already accepted by the kitchen ($current).',
          );
        }
      } else if (actor == 'kitchen') {
        if (nextStatus == 'cancelled') {
          if (reason.trim().isEmpty) {
            throw StateError('A rejection reason is required when rejecting an order.');
          }
          if (current == 'completed') {
            throw StateError('Cannot cancel completed order.');
          }
        } else {
          final validNext = allowed[current] ?? [];
          if (!validNext.contains(nextStatus)) {
            throw StateError(
              'Invalid status transition from $current to $nextStatus.',
            );
          }
        }
      }

      final history = (snap.data()?['statusHistory'] as List? ?? []).toList();
      history.add({
        'status': nextStatus,
        'at': real_firestore.Timestamp.now(),
        'reason': reason,
      });

      final updates = <String, dynamic>{
        'status': nextStatus,
        'statusHistory': history,
      };
      if (nextStatus == 'cancelled' && reason.isNotEmpty) {
        updates['cancelReason'] = reason;
      }

      tx.update(ref, updates);

      tx.set(ref.collection('timeline').doc(), {
        'status': nextStatus,
        'createdAt': real_firestore.FieldValue.serverTimestamp(),
        'reason': reason,
      });
    });
  }

  Future<void> rateOrder(String orderId, int rating, String feedback) async {
    if (rating < 1 || rating > 5) throw ArgumentError('Rating must be 1 to 5');
    await _db.collection('orders').doc(orderId).update({
      'rating': rating,
      'ratingFeedback': feedback.trim(),
      'ratedAt': real_firestore.FieldValue.serverTimestamp(),
    });
  }
}
