import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart' as real_auth;
import 'package:cloud_firestore/cloud_firestore.dart' as real_firestore;

/// Official Firebase Authentication Service for CampusBite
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

  /// Live Firestore Stream 1: Restaurants
  Stream<real_firestore.QuerySnapshot<Map<String, dynamic>>> streamRestaurants() {
    return _db.collection('restaurants').limit(30).snapshots();
  }

  /// Live Firestore Stream 2: Customer Live Orders
  Stream<real_firestore.QuerySnapshot<Map<String, dynamic>>> streamMyOrders(String uid) {
    return _db
        .collection('orders')
        .where('customerId', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots();
  }

  /// Live Firestore Stream 3: Kitchen Incoming Queue
  Stream<real_firestore.QuerySnapshot<Map<String, dynamic>>> streamKitchenOrders(String restaurantId) {
    return _db
        .collection('orders')
        .where('restaurantId', isEqualTo: restaurantId)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots();
  }

  /// Live Firestore Stream 4: Canteen Menu Items
  Stream<real_firestore.QuerySnapshot<Map<String, dynamic>>> streamMenu(String restaurantId) {
    return _db
        .collection('restaurants')
        .doc(restaurantId)
        .collection('menuItems')
        .orderBy('category')
        .limit(150)
        .snapshots();
  }

  /// Place order with atomic transaction and sequential counter
  Future<String> placeOrder({
    required String uid,
    required String customerName,
    required String restaurantId,
    required String restaurantName,
    required List<Map<String, dynamic>> items,
    required int total,
    required int slotMinutes,
  }) async {
    return await _db.runTransaction((tx) async {
      final restRef = _db.collection('restaurants').doc(restaurantId);
      final restSnap = await tx.get(restRef);

      final todayKey = DateTime.now().toIso8601String().substring(0, 10);
      final wasToday = restSnap.data()?['counterDate'] == todayKey;
      final seq = wasToday
          ? ((restSnap.data()?['orderCounter'] as num?)?.toInt() ?? 0) + 1
          : 1;

      tx.update(restRef, {'counterDate': todayKey, 'orderCounter': seq});
      final orderNumber = seq.toString().padLeft(3, '0');

      final orderRef = _db.collection('orders').doc();
      final pickupTime = DateTime.now().toUtc().add(Duration(minutes: slotMinutes));

      tx.set(orderRef, {
        'restaurantId': restaurantId,
        'restaurantName': restaurantName,
        'customerId': uid,
        'customerName': customerName,
        'orderNumber': orderNumber,
        'items': items,
        'total': total,
        'paymentMethod': 'Pay at Counter',
        'status': 'placed',
        'cancelReason': '',
        'pickupSlot': real_firestore.Timestamp.fromDate(pickupTime),
        'pickupSlotLabel': slotMinutes == 0 ? 'ASAP' : '$slotMinutes mins',
        'createdAt': real_firestore.FieldValue.serverTimestamp(),
      });

      return orderNumber;
    });
  }
}
