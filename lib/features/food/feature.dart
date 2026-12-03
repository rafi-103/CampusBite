import 'dart:async';
import 'dart:convert';
import 'package:firebase_core/firebase_core.dart' as real_core;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cse464_common/cse464_common.dart';
import '../../services/real_firebase_service.dart';

// ============================================================================
// MODELS
// ============================================================================

class CartItem {
  final String id;
  final String name;
  final int price;
  final int qty;
  final String note;
  final bool isUnavailable;

  CartItem(
    this.id,
    this.name,
    this.price,
    this.qty, {
    this.note = '',
    this.isUnavailable = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'price': price,
        'qty': qty,
        'note': note,
      };

  factory CartItem.fromJson(Map<String, dynamic> j) => CartItem(
        j['id'] as String,
        j['name'] as String,
        (j['price'] as num).toInt(),
        (j['qty'] as num).toInt(),
        note: (j['note'] ?? '').toString(),
      );

  CartItem copyWith({
    String? id,
    String? name,
    int? price,
    int? qty,
    String? note,
    bool? isUnavailable,
  }) =>
      CartItem(
        id ?? this.id,
        name ?? this.name,
        price ?? this.price,
        qty ?? this.qty,
        note: note ?? this.note,
        isUnavailable: isUnavailable ?? this.isUnavailable,
      );
}

class PriceChangedException implements Exception {
  final String itemName;
  final int oldPrice;
  final int newPrice;
  PriceChangedException(this.itemName, this.oldPrice, this.newPrice);
  @override
  String toString() =>
      'Price changed for $itemName from ${formatBdt(oldPrice)} to ${formatBdt(newPrice)}.';
}

class UnavailableItemException implements Exception {
  final String itemName;
  UnavailableItemException(this.itemName);
  @override
  String toString() => '$itemName is sold out or no longer available.';
}

/// Formatter for Bangladeshi Taka (৳) matching the mockup (e.g. ৳180, ৳250)
String formatBdt(int minor) {
  final taka = (minor / 100).toInt();
  if (minor % 100 == 0) {
    return '৳$taka';
  } else {
    return '৳${(minor / 100).toStringAsFixed(2)}';
  }
}

// ============================================================================
// CURATED FOOD PHOTO ASSETS — 1 DEDICATED IMAGE PER FOOD ITEM
// ============================================================================
String getFoodImageUrl(String name, String category) {
  final lower = name.toLowerCase().trim();

  // --------------------------------------------------------------------------
  // CANTEEN 1: IUB GREEN CANTEEN (rest_1)
  // --------------------------------------------------------------------------
  // 1. Chicken Khichuri Platter
  if (lower.contains('khichuri')) {
    return 'https://images.unsplash.com/photo-1563379091339-03b21ab4a4f8?w=500&auto=format&fit=crop&q=80';
  }
  // 2. Crispy Chicken Burger
  if (lower.contains('crispy chicken burger')) {
    return 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?w=500&auto=format&fit=crop&q=80';
  }
  // 3. Egg Fried Rice Bowl
  if (lower.contains('egg fried rice')) {
    return 'https://images.unsplash.com/photo-1603133872878-684f208fb84b?w=500&auto=format&fit=crop&q=80';
  }
  // 4. Chilled Lemon Mint Tea
  if (lower.contains('lemon mint tea')) {
    return 'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcRaqP70KV0G3PmGahL7zWnkNMPkYsfFwqc915DAdRNung&s=10';
  }
  // 5. Singara & Somosa Combo
  if (lower.contains('singara') || lower.contains('somosa')) {
    return 'https://images.unsplash.com/photo-1601050690597-df0568f70950?w=500&auto=format&fit=crop&q=80';
  }
  // 6. Honey Glazed Donut
  if (lower.contains('donut')) {
    return 'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcR_PfMQpLg5lWINRy2JfSfpbBySfnpAF_Q1eZNNIlmbhw&s=10';
  }

  // --------------------------------------------------------------------------
  // CANTEEN 2: CAMPUS CHILL & GRILL (rest_2)
  // --------------------------------------------------------------------------
  // 7. Cheesy Beef Shawarma
  if (lower.contains('shawarma')) {
    return 'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcRJGlTIAe2Km1FxOLKUF4tz9MmxQiF5zeU0sGcj9p-6BQ&s=10';
  }
  // 8. Cold Coffee with Ice Cream
  if (lower.contains('cold coffee')) {
    return 'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcQ5alU4qexXKu9gjLFYMc74wMwSHYWbj_EsE8EzSeVj2g&s=10';
  }
  // 9. BBQ Smokey Chicken Burger
  if (lower.contains('bbq') || lower.contains('smokey chicken burger')) {
    return 'https://images.unsplash.com/photo-1550547660-d9450f859349?w=500&auto=format&fit=crop&q=80';
  }
  // 10. Peri Peri Loaded Fries
  if (lower.contains('fries')) {
    return 'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcScSmhISwI8oS65YDBNP21R0WEaZgv83xX9T9hTWRjGvg&s=10';
  }
  // 11. Chocolate Fudge Brownie
  if (lower.contains('brownie')) {
    return 'https://images.unsplash.com/photo-1606313564200-e75d5e30476c?w=500&auto=format&fit=crop&q=80';
  }
  // 12. Grilled Chicken Rice Bowl
  if (lower.contains('grilled chicken rice')) {
    return 'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?w=500&auto=format&fit=crop&q=80';
  }

  // --------------------------------------------------------------------------
  // CANTEEN 3: NORTH TOWER DELI (rest_3)
  // --------------------------------------------------------------------------
  // 13. Grilled Chicken Panini
  if (lower.contains('panini')) {
    return 'https://images.unsplash.com/photo-1528735602780-2552fd46c7af?w=500&auto=format&fit=crop&q=80';
  }
  // 14. Penne Alfredo Mushroom
  if (lower.contains('penne') || lower.contains('alfredo') || lower.contains('pasta')) {
    return 'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcSx_HicLZ6mCWLGJiLT0Kan4hyJzpDXWuT03P7t80TWow&s=10';
  }
  // 15. Hazelnut Latte
  if (lower.contains('latte') || lower.contains('hazelnut')) {
    return 'https://images.unsplash.com/photo-1534778101976-62847782c213?w=500&auto=format&fit=crop&q=80';
  }
  // 16. Club Sandwich Deluxe
  if (lower.contains('club sandwich') || lower.contains('sandwich')) {
    return 'https://images.unsplash.com/photo-1553909489-cd47e0907980?w=500&auto=format&fit=crop&q=80';
  }
  // 17. Blueberry Cream Muffin
  if (lower.contains('muffin')) {
    return 'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcTX-QHmBHtHMwuGtBzK26Grshhh6PC6JXZRWuN91Rvdqg&s=10';
  }
  // 18. Peach Iced Tea
  if (lower.contains('peach')) {
    return 'https://images.unsplash.com/photo-1499638673689-79a0b5115d87?w=500&auto=format&fit=crop&q=80';
  }
  // Extra Veg/Non-Veg dish photography
  if (lower.contains('pulao')) {
    return 'https://images.unsplash.com/photo-1596797038530-2c107229654b?w=500&auto=format&fit=crop&q=80';
  }
  if (lower.contains('paneer tikka rice')) {
    return 'https://images.unsplash.com/photo-1585937421612-70a008356fbe?w=500&auto=format&fit=crop&q=80';
  }
  if (lower.contains('veggie') || lower.contains('veg supreme') || lower.contains('avocado')) {
    return 'https://images.unsplash.com/photo-1520072959219-c595dc870360?w=500&auto=format&fit=crop&q=80';
  }
  if (lower.contains('wings')) {
    return 'https://images.unsplash.com/photo-1567620832903-9fc6debc209f?w=500&auto=format&fit=crop&q=80';
  }
  if (lower.contains('chicken roll')) {
    return 'https://images.unsplash.com/photo-1626700051175-6818013e1d4f?w=500&auto=format&fit=crop&q=80';
  }
  if (lower.contains('pesto pasta')) {
    return 'https://images.unsplash.com/photo-1473093295043-cdd812d0e601?w=500&auto=format&fit=crop&q=80';
  }

  // --------------------------------------------------------------------------
  // CANTEEN 4: DOSA & CHAI CORNER (rest_4)
  // --------------------------------------------------------------------------
  // 19. Masala Dosa with Chutney
  if (lower.contains('masala dosa')) {
    return 'https://images.unsplash.com/photo-1668236543090-82eba5ee5976?w=500&auto=format&fit=crop&q=80';
  }
  // 20. Karak Masala Chai
  if (lower.contains('karak') || lower.contains('chai')) {
    return 'https://images.unsplash.com/photo-1576092768241-dec231879fc3?w=500&auto=format&fit=crop&q=80';
  }
  // 21. Butter Paneer Dosa
  if (lower.contains('paneer dosa') || lower.contains('butter paneer')) {
    return 'https://images.unsplash.com/photo-1589301760014-d929f3979dbc?w=500&auto=format&fit=crop&q=80';
  }
  // 22. Aloo Tikki Burger
  if (lower.contains('aloo tikki')) {
    return 'https://images.unsplash.com/photo-1586190848861-99aa4a171e90?w=500&auto=format&fit=crop&q=80';
  }
  // 23. Sweet Gulab Jamun (2 pcs)
  if (lower.contains('gulab jamun') || lower.contains('jamun')) {
    return 'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcQViNNNh-oElQuJLp3tWWjkIF7E72joIZQHWYEzmiuTVg&s=10';
  }
  // 24. Mango Lassi Shake
  if (lower.contains('mango lassi') || lower.contains('lassi')) {
    return 'https://images.unsplash.com/photo-1546173159-315724a31696?w=500&auto=format&fit=crop&q=80';
  }

  // Fallback generic food image
  return 'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?w=500&auto=format&fit=crop&q=80';
}

// ============================================================================
// REPOSITORY: FOOD REPOSITORY
// ============================================================================

class FoodRepository {
  final FirebaseFirestore db;
  final bool useLiveFirebase;
  late final RealCloudFirestoreService? _live;

  FoodRepository({FirebaseFirestore? db, bool? useLiveFirebase})
      : db = db ?? FirebaseFirestore.instance,
        useLiveFirebase = useLiveFirebase ?? (db == null && real_core.Firebase.apps.isNotEmpty) {
    _live = this.useLiveFirebase ? RealCloudFirestoreService() : null;
  }

  Stream<List<Record>> restaurants() => _live != null
      ? _live.restaurants()
      : db.collection('restaurants').limit(30).snapshots().map(records);

  Stream<List<Record>> myOrders(String uid) => _live != null
      ? _live.myOrders(uid)
      : db
          .collection('orders')
          .where('customerId', isEqualTo: uid)
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots()
          .map(records);

  Stream<List<Record>> menu(String restaurantId) => _live != null
      ? _live.menu(restaurantId)
      : db
          .collection('restaurants')
          .doc(restaurantId)
          .collection('menuItems')
          .limit(150)
          .snapshots()
          .map((snap) {
            final list = records(snap);
            list.sort((a, b) => a.text('name').toLowerCase().compareTo(b.text('name').toLowerCase()));
            return list;
          });

  Stream<List<Record>> kitchenOrders(String restaurantId) => _live != null
      ? _live.kitchenOrders(restaurantId)
      : db
          .collection('orders')
          .where('restaurantId', isEqualTo: restaurantId)
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots()
          .map(records);

  /// Active incoming orders for the kitchen operations board (DOCX requirement: placed, accepted, preparing, ready)
  Stream<List<Record>> kitchenActiveOrders(String restaurantId) => _live != null
      ? _live.kitchenActiveOrders(restaurantId)
      : db
          .collection('orders')
          .where('restaurantId', isEqualTo: restaurantId)
          .where('status', whereIn: ['placed', 'accepted', 'preparing', 'ready'])
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots()
          .map(records);

  Stream<List<Record>> statusHistory(String orderId) => _live != null
      ? _live.statusHistory(orderId)
      : db
          .collection('orders')
          .doc(orderId)
          .collection('timeline')
          .orderBy('createdAt')
          .snapshots()
          .map(records);

  Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    if (_live != null) return _live.getUserProfile(uid);
    final doc = await db.collection('users').doc(uid).get();
    return doc.exists ? doc.data() : null;
  }

  Stream<int> watchMyOrderCount(String uid) {
    if (_live != null) return _live.watchMyOrderCount(uid);
    return db
        .collection('orders')
        .where('customerId', isEqualTo: uid)
        .snapshots()
        .map((snap) => snap.docs.length);
  }

  Future<void> addMenuItem(
    String restaurantId, {
    required String name,
    required String description,
    required String category,
    required int price,
    required bool isVeg,
  }) async {
    if (_live != null) {
      return _live.addMenuItem(
        restaurantId,
        name: name,
        description: description,
        category: category,
        price: price,
        isVeg: isVeg,
      );
    }
    if (name.trim().isEmpty || price < 1) {
      throw StateError('Name and a positive price are required.');
    }
    await db.collection('restaurants').doc(restaurantId).collection('menuItems').add({
      'name': name.trim(),
      'description': description.trim(),
      'category': category.trim().isEmpty ? 'General' : category.trim(),
      'price': price,
      'isVeg': isVeg,
      'available': true,
    });
  }

  Future<void> createMenuItem(
    String restaurantId, {
    required String name,
    required String description,
    required String category,
    required int price,
    required bool isVeg,
  }) =>
      addMenuItem(
        restaurantId,
        name: name,
        description: description,
        category: category,
        price: price,
        isVeg: isVeg,
      );

  Future<void> editMenuItem(
    String restaurantId,
    String itemId, {
    required String name,
    required String description,
    required String category,
    required int price,
    required bool isVeg,
  }) async {
    if (_live != null) {
      return _live.editMenuItem(
        restaurantId,
        itemId,
        name: name,
        description: description,
        category: category,
        price: price,
        isVeg: isVeg,
      );
    }
    if (name.trim().isEmpty || price < 1) {
      throw StateError('Name and a positive price are required.');
    }
    await db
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
    if (_live != null) {
      return _live.toggleAvailability(restaurantId, itemId, current);
    }
    await db
        .collection('restaurants')
        .doc(restaurantId)
        .collection('menuItems')
        .doc(itemId)
        .update({'available': !current});
  }

  Future<String> placeOrder(
    String uid,
    String userName,
    Record restaurant,
    List<CartItem> items,
    int slotMinutes,
  ) async {
    if (_live != null) {
      return _live.placeOrderRaw(
        uid: uid,
        customerName: userName,
        restaurant: restaurant,
        cartItems: items.map((e) => e.toJson()).toList(),
        slotMinutes: slotMinutes,
        unavailableBuilder: UnavailableItemException.new,
        priceChangedBuilder: PriceChangedException.new,
      );
    }
    if (items.isEmpty) throw StateError('Your cart is empty.');
    if (items.any((i) => i.qty < 1 || i.qty > 20)) {
      throw StateError('Item quantity must be between 1 and 20.');
    }

    final restRef = db.collection('restaurants').doc(restaurant.id);
    final orderRef = db.collection('orders').doc();
    final today = DateTime.now();
    final todayKey =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';

    return db.runTransaction((tx) async {
      final restSnap = await tx.get(restRef);
      if (!restSnap.exists || restSnap.data()?['isOpen'] != true) {
        throw StateError('This restaurant is currently closed. Ordering disabled.');
      }

      final menuRefs = [
        for (final item in items) restRef.collection('menuItems').doc(item.id)
      ];
      final menuSnaps = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final ref in menuRefs) {
        menuSnaps.add(await tx.get(ref));
      }

      final orderItems = <Map<String, dynamic>>[];
      var total = 0;

      for (var idx = 0; idx < items.length; idx++) {
        final doc = menuSnaps[idx];
        final item = items[idx];

        if (!doc.exists || doc.data()?['available'] != true) {
          throw UnavailableItemException(item.name);
        }

        final currentPrice = (doc.data()?['price'] as num).toInt();
        if (currentPrice != item.price) {
          throw PriceChangedException(item.name, item.price, currentPrice);
        }

        total += currentPrice * item.qty;
        orderItems.add({
          'itemId': item.id,
          'name': doc.data()?['name'] ?? item.name,
          'price': currentPrice,
          'qty': item.qty,
          'note': item.note,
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
        {'status': 'placed', 'at': Timestamp.now()}
      ];

      tx.set(orderRef, {
        'restaurantId': restaurant.id,
        'restaurantName': restaurant.text('name'),
        'customerId': uid,
        'customerName': userName,
        'orderNumber': orderNumber,
        'items': orderItems,
        'total': total,
        'paymentMethod': 'Pay at Counter',
        'status': 'placed',
        'cancelReason': '',
        'pickupSlot': Timestamp.fromDate(pickupTime),
        'pickupSlotLabel': slotMinutes == 0 ? 'ASAP' : '+$slotMinutes mins',
        'createdAt': FieldValue.serverTimestamp(),
        'statusHistory': historyInitial,
      });

      tx.set(orderRef.collection('timeline').doc(), {
        'status': 'placed',
        'createdAt': FieldValue.serverTimestamp(),
        'reason': '',
      });

      return orderNumber;
    });
  }

  Future<void> advanceOrderStatus(
    Record order,
    String actor,
    String nextStatus, {
    String reason = '',
  }) async {
    if (_live != null) {
      return _live.advanceOrderStatus(order, actor, nextStatus, reason: reason);
    }
    final allowed = {
      'placed': ['accepted', 'cancelled'],
      'accepted': ['preparing', 'cancelled'],
      'preparing': ['ready'],
      'ready': ['completed'],
    };

    final ref = db.collection('orders').doc(order.id);

    await db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) throw StateError('Order no longer exists.');

      final current = (snap.data()?['status'] as String? ?? '').toLowerCase();

      if (actor == 'customer') {
        if (current != 'placed') {
          throw StateError(
              'Cannot cancel: Order was already accepted by the kitchen ($current).');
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
                'Invalid status transition from $current to $nextStatus.');
          }
        }
      }

      final history = (snap.data()?['statusHistory'] as List? ?? []).toList();
      history.add({'status': nextStatus, 'at': Timestamp.now(), 'reason': reason});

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
        'createdAt': FieldValue.serverTimestamp(),
        'reason': reason,
      });
    });
  }

  Future<void> rateOrder(String orderId, int rating, String feedback) async {
    if (_live != null) {
      return _live.rateOrder(orderId, rating, feedback);
    }
    if (rating < 1 || rating > 5) throw ArgumentError('Rating must be 1 to 5');
    await db.collection('orders').doc(orderId).update({
      'rating': rating,
      'ratingFeedback': feedback.trim(),
      'ratedAt': FieldValue.serverTimestamp(),
    });
  }
}

// ============================================================================
// PROVIDERS (ALL 5 REQUIRED PROVIDERS)
// ============================================================================

class CampusAuthProvider extends AuthProvider {
  final String uid;
  final FoodRepository _foodRepo;

  StreamSubscription? _restaurantsSub;
  StreamSubscription? _ordersSub;

  List<Record> staffRestaurants = [];
  Record? selectedStaffRestaurant;
  int userOrderCount = 0;
  String userName = 'Student';
  String userEmail = '';

  CampusAuthProvider(super.repository, this.uid, {FoodRepository? foodRepo})
      : _foodRepo = foodRepo ?? FoodRepository(db: repository.db, useLiveFirebase: false) {
    _init();
  }

  bool get isKitchenStaff => staffRestaurants.isNotEmpty;

  void _init() async {
    try {
      final profile = await _foodRepo.getUserProfile(uid);
      if (profile != null) {
        userName = (profile['name'] ?? 'Student').toString();
        userEmail = (profile['email'] ?? '').toString();
        notifyListeners();
      } else if (user != null) {
        userName = (user!.displayName?.trim().isNotEmpty == true)
            ? user!.displayName!
            : (user!.email?.split('@').first ?? 'Student');
        userEmail = user!.email ?? '';
        notifyListeners();
      }
    } catch (_) {}

    _restaurantsSub = _foodRepo.restaurants().listen((all) {
      staffRestaurants = all.where((r) {
        final staffList = (r['staffIds'] as List? ?? []).map((e) => e.toString()).toList();
        return staffList.contains(uid);
      }).toList();

      if (staffRestaurants.isNotEmpty &&
          (selectedStaffRestaurant == null ||
              !staffRestaurants.any((r) => r.id == selectedStaffRestaurant!.id))) {
        selectedStaffRestaurant = staffRestaurants.first;
      }
      notifyListeners();
    }, onError: (_) {});

    _ordersSub = _foodRepo.watchMyOrderCount(uid).listen((count) {
      userOrderCount = count;
      notifyListeners();
    }, onError: (_) {});
  }

  void selectStaffRestaurant(Record r) {
    selectedStaffRestaurant = r;
    notifyListeners();
  }

  @override
  void dispose() {
    _restaurantsSub?.cancel();
    _ordersSub?.cancel();
    super.dispose();
  }
}

class MenuProvider extends ChangeNotifier {
  final FoodRepository repo;

  List<Record> restaurants = [];
  bool loading = true;
  String? error;
  String searchQuery = '';
  String selectedCategory = 'All';
  String vegFilter = 'all'; // 'all', 'veg', 'nonveg'
  bool get isVegOnly => vegFilter == 'veg';
  Record? activeRestaurant;

  StreamSubscription? _sub;

  MenuProvider(this.repo) {
    _sub = repo.restaurants().listen((data) {
      restaurants = data;
      if (activeRestaurant == null && restaurants.isNotEmpty) {
        activeRestaurant = restaurants.first;
      }
      loading = false;
      error = null;
      notifyListeners();
    }, onError: (e) {
      error = e.toString();
      loading = false;
      notifyListeners();
    });
  }

  void setActiveRestaurant(Record r) {
    activeRestaurant = r;
    selectedCategory = 'All';
    searchQuery = '';
    vegFilter = 'all';
    notifyListeners();
  }

  void setSearch(String q) {
    searchQuery = q.trim();
    notifyListeners();
  }

  void setSelectedCategory(String cat) {
    selectedCategory = cat;
    notifyListeners();
  }

  void setVegOnly(bool v) {
    vegFilter = v ? 'veg' : 'all';
    notifyListeners();
  }

  void setVegFilter(String filter) {
    vegFilter = filter;
    notifyListeners();
  }

  List<Record> filterItems(List<Record> items) {
    return items.where((it) {
      if (vegFilter == 'veg' && !it.flag('isVeg')) return false;
      if (vegFilter == 'nonveg' && it.flag('isVeg')) return false;
      if (selectedCategory != 'All' &&
          !matchesCategory(it.text('category'), selectedCategory)) {
        return false;
      }
      if (searchQuery.isNotEmpty) {
        final q = searchQuery.toLowerCase();
        final name = it.text('name').toLowerCase();
        final desc = it.text('description').toLowerCase();
        if (!name.contains(q) && !desc.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  bool matchesCategory(String itemCat, String selected) {
    if (selected == 'All') return true;
    final it = itemCat.toLowerCase().trim();
    final sel = selected.toLowerCase().trim();
    if (it == sel) return true;
    if (it.contains(sel) || sel.contains(it)) return true;
    if (sel == 'burgers' && (it.contains('wrap') || it.contains('sandwich'))) return true;
    if (sel == 'main meals' && (it.contains('pasta') || it.contains('rice') || it.contains('dosa') || it.contains('platter') || it.contains('shawarma') || it.contains('curry') || it.contains('breakfast'))) return true;
    if (sel == 'snacks' && (it.contains('fries') || it.contains('panini') || it.contains('chaat') || it.contains('samosa') || it.contains('singara'))) return true;
    if (sel == 'bakery' && (it.contains('cake') || it.contains('brownie') || it.contains('muffin') || it.contains('donut') || it.contains('sweet') || it.contains('dessert'))) return true;
    return false;
  }

  List<String> getAvailableCategories(List<Record> items) {
    final set = <String>{'All'};
    for (final it in items) {
      final c = it.text('category').trim();
      if (c.isNotEmpty) set.add(c);
    }
    return set.toList();
  }

  Map<String, List<Record>> groupByCategory(List<Record> items) {
    final filtered = filterItems(items);
    final map = <String, List<Record>>{};
    for (final it in filtered) {
      final c = it.text('category').trim().isEmpty ? 'General' : it.text('category').trim();
      map.putIfAbsent(c, () => []).add(it);
    }
    return map;
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

class CartProvider extends ChangeNotifier {
  static const String _storageKey = 'campusbite_cart_v2';

  String? restaurantId;
  String? restaurantName;
  final List<CartItem> items = [];

  CartProvider() {
    _loadFromStorage();
  }

  int get count => items.fold(0, (acc, i) => acc + i.qty);
  int get total => items.fold(0, (acc, i) => acc + (i.price * i.qty));
  bool get hasUnavailable => items.any((i) => i.isUnavailable);
  bool get hasUnavailableItems => hasUnavailable;

  Future<void> _loadFromStorage() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(_storageKey);
      if (raw != null) {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        restaurantId = data['restaurantId'] as String?;
        restaurantName = data['restaurantName'] as String?;
        final rawItems = data['items'] as List? ?? [];
        items.clear();
        for (final it in rawItems) {
          items.add(CartItem.fromJson(Map<String, dynamic>.from(it)));
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _persist() async {
    try {
      final sp = await SharedPreferences.getInstance();
      if (items.isEmpty) {
        await sp.remove(_storageKey);
      } else {
        final data = {
          'restaurantId': restaurantId,
          'restaurantName': restaurantName,
          'items': items.map((i) => i.toJson()).toList(),
        };
        await sp.setString(_storageKey, jsonEncode(data));
      }
    } catch (_) {}
  }

  bool add(String targetRestaurantId, String targetRestaurantName, Record item) {
    if (restaurantId != null && restaurantId != targetRestaurantId && items.isNotEmpty) {
      return false;
    }

    restaurantId = targetRestaurantId;
    restaurantName = targetRestaurantName;

    final existingIdx = items.indexWhere((i) => i.id == item.id);
    if (existingIdx >= 0) {
      final cur = items[existingIdx];
      if (cur.qty < 20) {
        items[existingIdx] = cur.copyWith(qty: cur.qty + 1);
      }
    } else {
      items.add(CartItem(item.id, item.text('name'), item.number('price'), 1));
    }
    notifyListeners();
    _persist();
    return true;
  }

  void forceSwitchAndAdd(String targetRestaurantId, String targetRestaurantName, Record item) {
    items.clear();
    restaurantId = targetRestaurantId;
    restaurantName = targetRestaurantName;
    items.add(CartItem(item.id, item.text('name'), item.number('price'), 1));
    notifyListeners();
    _persist();
  }

  void setQuantity(String itemId, int qty) {
    final idx = items.indexWhere((i) => i.id == itemId);
    if (idx >= 0) {
      if (qty <= 0) {
        items.removeAt(idx);
        if (items.isEmpty) {
          restaurantId = null;
          restaurantName = null;
        }
      } else {
        items[idx] = items[idx].copyWith(qty: qty.clamp(1, 20));
      }
      notifyListeners();
      _persist();
    }
  }

  void setNote(String itemId, String note) {
    final idx = items.indexWhere((i) => i.id == itemId);
    if (idx >= 0) {
      final trimmed = note.trim();
      final safeNote = trimmed.length > 120 ? trimmed.substring(0, 120) : trimmed;
      items[idx] = items[idx].copyWith(note: safeNote);
      notifyListeners();
      _persist();
    }
  }

  void clear() {
    items.clear();
    restaurantId = null;
    restaurantName = null;
    notifyListeners();
    _persist();
  }

  void flagUnavailableItems(Set<String> availableItemIds) {
    var changed = false;
    for (var i = 0; i < items.length; i++) {
      final isAvailable = availableItemIds.contains(items[i].id);
      if (items[i].isUnavailable != !isAvailable) {
        items[i] = items[i].copyWith(isUnavailable: !isAvailable);
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  void removeUnavailable() {
    items.removeWhere((i) => i.isUnavailable);
    if (items.isEmpty) {
      restaurantId = null;
      restaurantName = null;
    }
    notifyListeners();
    _persist();
  }

  void updateItemPrice(String itemId, int newPrice) {
    final idx = items.indexWhere((i) => i.id == itemId);
    if (idx >= 0) {
      items[idx] = items[idx].copyWith(price: newPrice);
      notifyListeners();
      _persist();
    }
  }

  void reorderFromPast(String targetRestaurantId, String targetRestaurantName, List pastItems) {
    restaurantId = targetRestaurantId;
    restaurantName = targetRestaurantName;

    for (final it in pastItems) {
      final id = (it['itemId'] ?? '').toString();
      final name = (it['name'] ?? '').toString();
      final price = (it['price'] as num?)?.toInt() ?? 0;
      final qty = (it['qty'] as num?)?.toInt() ?? 1;
      final note = (it['note'] ?? '').toString();

      if (id.isEmpty || price <= 0) continue;

      final existingIdx = items.indexWhere((i) => i.id == id);
      if (existingIdx >= 0) {
        final curQty = items[existingIdx].qty;
        items[existingIdx] = items[existingIdx].copyWith(qty: (curQty + qty).clamp(1, 20));
      } else {
        items.add(CartItem(id, name, price, qty.clamp(1, 20), note: note));
      }
    }
    notifyListeners();
    _persist();
  }
}

class OrderProvider extends ChangeNotifier {
  final FoodRepository repo;
  final String uid;

  List<Record> orders = [];
  bool loading = true;
  bool busy = false;
  String? error;
  int historyPageLimit = 5;

  StreamSubscription? _sub;

  OrderProvider(this.repo, this.uid) {
    _sub = repo.myOrders(uid).listen((data) {
      orders = data;
      loading = false;
      error = null;
      notifyListeners();
    }, onError: (e) {
      error = e.toString();
      loading = false;
      notifyListeners();
    });
  }

  Record? get activeOrder {
    const activeStates = {'placed', 'accepted', 'preparing', 'ready'};
    return orders.where((o) => activeStates.contains(o.text('status').toLowerCase())).firstOrNull;
  }

  List<Record> get pastOrders {
    const pastStates = {'completed', 'cancelled'};
    return orders.where((o) => pastStates.contains(o.text('status').toLowerCase())).toList();
  }

  List<Record> get pagedPastOrders => pastOrders.take(historyPageLimit).toList();
  bool get hasMoreHistory => pastOrders.length > historyPageLimit;

  void loadMoreHistory() {
    historyPageLimit += 5;
    notifyListeners();
  }

  int estimateWaitMinutes(Record order) {
    final status = order.text('status').toLowerCase();
    final itemsCount = (order['items'] as List? ?? []).fold<int>(
      0,
      (sum, item) => sum + ((item['qty'] as num?)?.toInt() ?? 1),
    );
    if (status == 'ready') return 0;
    if (status == 'preparing') return (itemsCount * 3 + 5).clamp(5, 30);
    if (status == 'accepted') return (itemsCount * 3 + 12).clamp(10, 45);
    return (itemsCount * 4 + 15).clamp(15, 60);
  }

  Future<String?> placeOrder({
    required String customerName,
    required Record restaurant,
    required CartProvider cart,
    required int slotMinutes,
    required BuildContext context,
  }) async {
    if (cart.items.isEmpty) {
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Cart is Empty'),
            content: const Text('Cannot proceed to checkout: Your cart is empty. Please add items to your cart.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
      return null;
    }
    if (busy) return null;
    busy = true;
    notifyListeners();

    try {
      final orderNumber = await repo.placeOrder(
        uid,
        customerName,
        restaurant,
        cart.items,
        slotMinutes,
      );
      cart.clear();
      busy = false;
      notifyListeners();
      return orderNumber;
    } on PriceChangedException catch (e) {
      busy = false;
      notifyListeners();
      cart.updateItemPrice(cart.items.firstWhere((i) => i.name == e.itemName).id, e.newPrice);
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Menu Price Changed'),
            content: Text(e.toString()),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Review Updated Cart'),
              ),
            ],
          ),
        );
      }
      return null;
    } on UnavailableItemException catch (e) {
      busy = false;
      notifyListeners();
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Item Unavailable'),
            content: Text(e.toString()),
            actions: [
              TextButton(
                onPressed: () {
                  cart.removeUnavailable();
                  Navigator.pop(ctx);
                },
                child: const Text('Remove Sold Out Items'),
              ),
            ],
          ),
        );
      }
      return null;
    } catch (e) {
      busy = false;
      notifyListeners();
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Cannot Place Order'),
            content: Text(e.toString().replaceAll('Exception: ', '').replaceAll('StateError: ', '')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
            ],
          ),
        );
      }
      return null;
    }
  }

  Future<void> cancelOrder(Record order, BuildContext context) async {
    if (busy) return;
    busy = true;
    notifyListeners();

    try {
      await repo.advanceOrderStatus(order, 'customer', 'cancelled', reason: 'Cancelled by student');
      if (context.mounted) toast(context, 'Order #${order.text('orderNumber')} cancelled.');
    } catch (e) {
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Cannot Cancel'),
            content: Text(e.toString().replaceAll('StateError: ', '')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
            ],
          ),
        );
      }
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> submitRating(String orderId, int stars, String feedback, BuildContext context) async {
    try {
      await repo.rateOrder(orderId, stars, feedback);
      if (context.mounted) toast(context, 'Thank you for your rating!');
    } catch (e) {
      if (context.mounted) toast(context, 'Rating failed: $e');
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

class KitchenProvider extends ChangeNotifier {
  final FoodRepository repo;
  final String uid;

  List<Record> orders = [];
  bool loading = true;
  bool busy = false;
  String? error;
  String? activeRestaurantId;

  StreamSubscription? _sub;

  KitchenProvider(this.repo, this.uid);

  void listenToRestaurant(String restaurantId) {
    if (activeRestaurantId == restaurantId) return;
    activeRestaurantId = restaurantId;
    loading = true;
    _sub?.cancel();

    _sub = repo.kitchenOrders(restaurantId).listen((data) {
      orders = data;
      loading = false;
      error = null;
      notifyListeners();
    }, onError: (e) {
      error = e.toString();
      loading = false;
      notifyListeners();
    });
  }

  List<Record> get newOrders =>
      orders.where((o) => o.text('status').toLowerCase() == 'placed').toList();
  List<Record> get prepOrders =>
      orders.where((o) => {'accepted', 'preparing'}.contains(o.text('status').toLowerCase())).toList();
  List<Record> get readyOrders =>
      orders.where((o) => o.text('status').toLowerCase() == 'ready').toList();
  List<Record> get historyOrders =>
      orders.where((o) => {'completed', 'cancelled'}.contains(o.text('status').toLowerCase())).toList();
  List<Record> get completedOrders =>
      orders.where((o) => o.text('status').toLowerCase() == 'completed').toList();
  List<Record> get cancelledOrders =>
      orders.where((o) => o.text('status').toLowerCase() == 'cancelled').toList();

  /// Total Daily Revenue in BDT cents from completed orders (DOCX Stretch Goal: Daily sales summary)
  int get todayCompletedRevenue =>
      completedOrders.fold<int>(0, (sum, o) => sum + ((o['total'] as num?)?.toInt() ?? 0));

  /// Total Gross Revenue including active non-cancelled orders
  int get todayTotalRevenue => orders
      .where((o) => o.text('status').toLowerCase() != 'cancelled')
      .fold<int>(0, (sum, o) => sum + ((o['total'] as num?)?.toInt() ?? 0));

  /// Top selling items aggregated today
  Map<String, int> get todayItemQuantities {
    final map = <String, int>{};
    for (final o in orders) {
      if (o.text('status').toLowerCase() == 'cancelled') continue;
      final items = o['items'] as List? ?? [];
      for (final it in items) {
        final name = (it['name'] ?? 'Item').toString();
        final qty = (it['qty'] as num?)?.toInt() ?? 1;
        map[name] = (map[name] ?? 0) + qty;
      }
    }
    return map;
  }

  Future<void> advance(Record order, String nextStatus, {String reason = '', BuildContext? context}) async {
    if (busy) return;
    busy = true;
    notifyListeners();

    try {
      await repo.advanceOrderStatus(order, 'kitchen', nextStatus, reason: reason);
      if (context != null && context.mounted) {
        toast(context, 'Order #${order.text('orderNumber')} updated to $nextStatus');
      }
    } catch (e) {
      if (context != null && context.mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Update Conflict'),
            content: Text(e.toString().replaceAll('StateError: ', '')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
            ],
          ),
        );
      }
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

// ============================================================================
// MAIN APP NAVIGATION SHELL (DEEP NAVY THEME)
// ============================================================================

const Color kNavyPrimary = Color(0xFF0D3B66);
const Color kNavyDark = Color(0xFF082542);
const Color kGreenAccent = Color(0xFF00C853);
const Color kGreenDark = Color(0xFF10B981);
const Color kMintLight = Color(0xFFE8F5E9);
const Color kPeachLight = Color(0xFFFFF3E0);
const Color kPeachBadge = Color(0xFFFFE0B2);
const Color kPeachText = Color(0xFFE65100);

class FeatureRoot extends StatelessWidget {
  final String uid;
  const FeatureRoot({super.key, required this.uid});

  @override
  Widget build(BuildContext context) {
    final repo = FoodRepository();
    AuthRepository authRepo;
    try {
      authRepo = context.read<AuthProvider>().repository;
    } catch (_) {
      authRepo = real_core.Firebase.apps.isNotEmpty ? RealAuthRepository() : AuthRepository();
    }
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => CampusAuthProvider(authRepo, uid, foodRepo: repo),
        ),
        ChangeNotifierProvider(create: (_) => MenuProvider(repo)),
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => OrderProvider(repo, uid)),
        ChangeNotifierProvider(create: (_) => KitchenProvider(repo, uid)),
      ],
      child: const MainNavigationShell(),
    );
  }
}

class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({super.key});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final orders = context.watch<OrderProvider>();
    final hasActiveOrder = orders.activeOrder != null;

    final tabs = [
      const MenuTab(),
      CartTab(onBrowseMenu: () => setState(() => _currentIndex = 0)),
      const OrdersTab(),
      const UserProfileTab(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: tabs,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        backgroundColor: Colors.white,
        indicatorColor: kNavyPrimary.withValues(alpha: 0.12),
        elevation: 8,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.restaurant_menu_rounded),
            selectedIcon: Icon(Icons.restaurant_menu_rounded, color: kNavyPrimary),
            label: 'Campus Menu',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: cart.count > 0,
              label: Text('${cart.count}'),
              backgroundColor: kGreenAccent,
              child: const Icon(Icons.shopping_bag_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: cart.count > 0,
              label: Text('${cart.count}'),
              backgroundColor: kGreenAccent,
              child: const Icon(Icons.shopping_bag_rounded, color: kNavyPrimary),
            ),
            label: 'My Cart',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: hasActiveOrder,
              backgroundColor: kGreenAccent,
              child: const Icon(Icons.receipt_long_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: hasActiveOrder,
              backgroundColor: kGreenAccent,
              child: const Icon(Icons.receipt_long_rounded, color: kNavyPrimary),
            ),
            label: 'Orders',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded, color: kNavyPrimary),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB 1: CUSTOMER MENU TAB (Left Mockup Screen)
// ============================================================================

class MenuTab extends StatelessWidget {
  const MenuTab({super.key});

  @override
  Widget build(BuildContext context) {
    final menuProv = context.watch<MenuProvider>();
    final cart = context.watch<CartProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: kNavyPrimary,
        leading: IconButton(
          icon: const Icon(Icons.menu_rounded, color: Colors.white),
          tooltip: 'Menu',
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('CampusBite • IUB Campus Food System'),
                duration: Duration(seconds: 2),
              ),
            );
          },
        ),
        title: Row(
          children: [
            RichText(
              text: const TextSpan(
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: -0.5),
                children: [
                  TextSpan(text: 'Campus', style: TextStyle(color: Colors.white)),
                  TextSpan(text: 'Bite', style: TextStyle(color: kGreenAccent)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.eco_rounded, color: kGreenAccent, size: 16),
          ],
        ),
        actions: [
          IconButton(
            icon: Badge(
              smallSize: 8,
              backgroundColor: Colors.redAccent,
              child: const Icon(Icons.notifications_none_rounded, color: Colors.white),
            ),
            tooltip: 'Notifications',
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('No new campus dining alerts.')),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Stack(
        children: [
          FeedbackView(
            loading: menuProv.loading,
            error: menuProv.error,
            empty: menuProv.restaurants.isEmpty,
            emptyText: 'No campus stalls or cafeterias found.',
            child: Consumer<MenuProvider>(
              builder: (ctx, prov, _) {
                final restaurant = prov.activeRestaurant ?? (prov.restaurants.isNotEmpty ? prov.restaurants.first : null);
                if (restaurant == null) {
                  return const Center(child: Text('No active canteen.'));
                }
                return ChangeNotifierProvider(
                  key: ValueKey(restaurant.id),
                  create: (_) => DetailStore(prov.repo.menu(restaurant.id)),
                  child: Consumer<DetailStore>(
                    builder: (dCtx, store, _) {
                      final categories = [
                        'All',
                        'Main Meals',
                        'Burgers',
                        'Beverages',
                        'Snacks',
                        'Bakery',
                      ];

                      final allItems = store.items;
                      final filtered = prov.filterItems(allItems);
                      final isOpen = restaurant.flag('isOpen');

                      return CustomScrollView(
                        slivers: [
                          // 1. Campus Banner Header Card (Matches Mockup Left Screen)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                              child: _buildCampusHeaderCard(context, prov, restaurant),
                            ),
                          ),

                          // 2. Horizontal Category Pills (Matches Mockup Left Screen)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                child: Row(
                                  children: [
                                    for (final cat in categories) ...[
                                      _buildCategoryPill(prov, cat),
                                      const SizedBox(width: 8),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),

                          // 3. Search & Quick Veg Filter
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Container(
                                      height: 42,
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: Colors.grey.shade300),
                                      ),
                                      child: TextField(
                                        onChanged: (v) => prov.setSearch(v),
                                        decoration: const InputDecoration(
                                          hintText: 'Search food or beverage...',
                                          hintStyle: TextStyle(fontSize: 13, color: Colors.grey),
                                          prefixIcon: Icon(Icons.search_rounded, size: 20, color: kNavyPrimary),
                                          border: InputBorder.none,
                                          contentPadding: EdgeInsets.symmetric(vertical: 10),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  FilterChip(
                                    selected: prov.vegFilter == 'veg',
                                    avatar: Icon(
                                      Icons.eco,
                                      size: 15,
                                      color: prov.vegFilter == 'veg' ? Colors.white : kGreenDark,
                                    ),
                                    label: const Text('Veg'),
                                    selectedColor: kGreenDark,
                                    backgroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      side: BorderSide(color: prov.vegFilter == 'veg' ? kGreenDark : Colors.grey.shade300),
                                    ),
                                    labelStyle: TextStyle(
                                      fontSize: 12,
                                      color: prov.vegFilter == 'veg' ? Colors.white : Colors.black87,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    onSelected: (val) => prov.setVegFilter(val ? 'veg' : 'all'),
                                  ),
                                  const SizedBox(width: 6),
                                  FilterChip(
                                    selected: prov.vegFilter == 'nonveg',
                                    avatar: Icon(
                                      Icons.set_meal_rounded,
                                      size: 15,
                                      color: prov.vegFilter == 'nonveg' ? Colors.white : const Color(0xFFDC2626),
                                    ),
                                    label: const Text('Non-Veg'),
                                    selectedColor: const Color(0xFFDC2626),
                                    backgroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      side: BorderSide(color: prov.vegFilter == 'nonveg' ? const Color(0xFFDC2626) : Colors.grey.shade300),
                                    ),
                                    labelStyle: TextStyle(
                                      fontSize: 12,
                                      color: prov.vegFilter == 'nonveg' ? Colors.white : Colors.black87,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    onSelected: (val) => prov.setVegFilter(val ? 'nonveg' : 'all'),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // 4. Closed Stall Warning if not open
                          if (!isOpen)
                            SliverToBoxAdapter(
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEE2E2),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: const Color(0xFFFCA5A5)),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.lock_clock, color: Color(0xFFDC2626), size: 20),
                                    SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'This cafeteria is currently CLOSED. Ordering is disabled.',
                                        style: TextStyle(color: Color(0xFFB91C1C), fontWeight: FontWeight.bold, fontSize: 13),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                          // 5. 2-COLUMN FOOD GRID (Matches Mockup Left Screen)
                          if (filtered.isEmpty)
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.search_off_rounded, size: 42, color: Colors.grey),
                                      const SizedBox(height: 10),
                                      const Text(
                                        'No food items found matching your filter.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(color: Colors.grey, fontSize: 14),
                                      ),
                                      const SizedBox(height: 12),
                                      OutlinedButton.icon(
                                        icon: const Icon(Icons.refresh_rounded, size: 18),
                                        label: const Text('Reset Filters'),
                                        onPressed: () {
                                          prov.setSelectedCategory('All');
                                          prov.setVegFilter('all');
                                          prov.setSearch('');
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          else
                            SliverPadding(
                              padding: EdgeInsets.fromLTRB(16, 4, 16, cart.count > 0 ? 94 : 24),
                              sliver: SliverGrid(
                                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  childAspectRatio: 0.67,
                                  crossAxisSpacing: 14,
                                  mainAxisSpacing: 14,
                                ),
                                delegate: SliverChildBuilderDelegate(
                                  (context, idx) {
                                    final item = filtered[idx];
                                    return _buildGridFoodCard(context, item, restaurant, cart, isOpen);
                                  },
                                  childCount: filtered.length,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                );
              },
            ),
          ),

          // Floating Bottom Cart Bar (Slide up when items in cart)
          if (cart.count > 0)
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
              child: _buildFloatingCartBar(context, cart),
            ),
        ],
      ),
    );
  }

  Widget _buildCampusHeaderCard(BuildContext context, MenuProvider prov, Record currentRestaurant) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          // University Building / Crest Logo
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: const Icon(Icons.school_rounded, color: kNavyPrimary, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'IUB - Independent University, Bangladesh',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Color(0xFF0F172A),
                    letterSpacing: -0.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                // Stall Selector Dropdown Pill
                InkWell(
                  onTap: () => _showStallSelector(context, prov),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: kNavyPrimary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          currentRestaurant.text('name', 'IUB Green Canteen'),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: kNavyPrimary,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_drop_down_rounded, size: 18, color: kNavyPrimary),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Rating / Status Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: currentRestaurant.flag('isOpen') ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              currentRestaurant.flag('isOpen') ? '★ 4.8' : 'Closed',
              style: TextStyle(
                color: currentRestaurant.flag('isOpen') ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showStallSelector(BuildContext context, MenuProvider prov) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Select Campus Canteen / Stall',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: kNavyPrimary),
            ),
            const SizedBox(height: 12),
            for (final r in prov.restaurants)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: r.flag('isOpen') ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.storefront_rounded,
                    color: r.flag('isOpen') ? const Color(0xFF16A34A) : Colors.grey,
                  ),
                ),
                title: Text(r.text('name'), style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(r.flag('isOpen') ? 'Open • Normal Queue' : 'Closed'),
                trailing: prov.activeRestaurant?.id == r.id
                    ? const Icon(Icons.check_circle_rounded, color: kGreenAccent)
                    : null,
                onTap: () {
                  prov.setActiveRestaurant(r);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryPill(MenuProvider prov, String cat) {
    final isSelected = prov.selectedCategory.toLowerCase() == cat.toLowerCase();

    return GestureDetector(
      onTap: () => prov.setSelectedCategory(cat),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? kNavyPrimary : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? kNavyPrimary : Colors.grey.shade300,
            width: 1.2,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: kNavyPrimary.withValues(alpha: 0.25),
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  )
                ]
              : null,
        ),
        child: Text(
          cat,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
            color: isSelected ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  Widget _buildGridFoodCard(
    BuildContext context,
    Record item,
    Record restaurant,
    CartProvider cart,
    bool restaurantOpen,
  ) {
    final available = item.flag('available');
    final canOrder = available && restaurantOpen;
    final isVeg = item.flag('isVeg');
    final customUrl = item.text('imageUrl').trim();
    final imageUrl = customUrl.isNotEmpty ? customUrl : getFoodImageUrl(item.text('name'), item.text('category'));
    final priceStr = formatBdt(item.number('price'));

    return Opacity(
      opacity: available ? 1.0 : 0.65,
      child: Container(
        decoration: BoxDecoration(
          color: available ? Colors.white : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: available ? Colors.grey.shade200 : Colors.grey.shade300),
          boxShadow: available
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Image Container with Overlay Price Tag
              Expanded(
                flex: 5,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    available
                        ? Image.network(
                            imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              color: const Color(0xFFE2E8F0),
                              child: const Center(
                                child: Icon(Icons.fastfood_rounded, color: Colors.blueGrey, size: 40),
                              ),
                            ),
                          )
                        : ColorFiltered(
                            colorFilter: const ColorFilter.matrix(<double>[
                              0.2126, 0.7152, 0.0722, 0, 0,
                              0.2126, 0.7152, 0.0722, 0, 0,
                              0.2126, 0.7152, 0.0722, 0, 0,
                              0, 0, 0, 1, 0,
                            ]),
                            child: Image.network(
                              imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                color: const Color(0xFFE2E8F0),
                                child: const Center(
                                  child: Icon(Icons.fastfood_rounded, color: Colors.blueGrey, size: 40),
                                ),
                              ),
                            ),
                          ),
                    // Dark Price Badge on top-right (Matches Mockup)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A).withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          priceStr,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                    if (!available)
                      Container(
                        color: Colors.black.withValues(alpha: 0.5),
                        alignment: Alignment.center,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.redAccent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'SOLD OUT',
                            style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

            // Card Bottom Details
            Expanded(
              flex: 6,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Price & Veg Dot Badge Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          priceStr,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        // Veg / Non-Veg Indicator Icon (Square with dot)
                        Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: isVeg ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          alignment: Alignment.center,
                          child: Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: isVeg ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),

                    // Food Title
                    Text(
                      item.text('name'),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: Color(0xFF0F172A),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),

                    // Short Description
                    Expanded(
                      child: Text(
                        item.text('description'),
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 10.5,
                          height: 1.15,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),

                    // Bright Green `+ ADD` Button (Matches Mockup)
                    SizedBox(
                      width: double.infinity,
                      height: 32,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: canOrder ? kGreenAccent : Colors.grey.shade300,
                          foregroundColor: canOrder ? Colors.white : Colors.grey.shade600,
                          padding: EdgeInsets.zero,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: !canOrder
                            ? null
                            : () async {
                                final ok = cart.add(restaurant.id, restaurant.text('name'), item);
                                if (!ok) {
                                  final shouldSwitch = await confirm(
                                    context,
                                    'Switch Restaurant?',
                                    'Your cart has items from "${cart.restaurantName ?? 'another stall'}". Switching will clear your current cart.',
                                  );
                                  if (shouldSwitch) {
                                    cart.forceSwitchAndAdd(restaurant.id, restaurant.text('name'), item);
                                    if (context.mounted) {
                                      toast(context, 'Cart switched to ${item.text('name')}');
                                    }
                                  }
                                } else {
                                  toast(context, 'Added ${item.text('name')} to cart');
                                }
                              },
                        child: Text(
                          !restaurantOpen ? 'CLOSED' : (!available ? 'SOLD OUT' : '+ ADD'),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  }

  Widget _buildFloatingCartBar(BuildContext context, CartProvider cart) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: kNavyPrimary,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: kGreenAccent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.shopping_bag_rounded, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${cart.count} items in cart',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                ),
                Text(
                  formatBdt(cart.total),
                  style: const TextStyle(color: Color(0xFF86EFAC), fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: kGreenAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              elevation: 0,
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MultiProvider(
                    providers: [
                      ChangeNotifierProvider.value(value: context.read<MenuProvider>()),
                      ChangeNotifierProvider.value(value: cart),
                      ChangeNotifierProvider.value(value: context.read<OrderProvider>()),
                      ChangeNotifierProvider.value(value: context.read<CampusAuthProvider>()),
                    ],
                    child: const CartTab(),
                  ),
                ),
              );
            },
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('View Cart', style: TextStyle(fontWeight: FontWeight.bold)),
                SizedBox(width: 4),
                Icon(Icons.arrow_forward_rounded, size: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB 2: CUSTOMER CART & CHECKOUT TAB
// ============================================================================

class CartTab extends StatefulWidget {
  final VoidCallback? onBrowseMenu;
  const CartTab({super.key, this.onBrowseMenu});

  @override
  State<CartTab> createState() => _CartTabState();
}

class _CartTabState extends State<CartTab> {
  int _selectedSlot = 0;

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final menuProv = context.watch<MenuProvider>();
    final orderProv = context.watch<OrderProvider>();
    final authProv = context.watch<CampusAuthProvider>();

    final restaurant =
        menuProv.restaurants.where((r) => r.id == cart.restaurantId).firstOrNull;

    if (cart.items.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          elevation: 0,
          backgroundColor: kNavyPrimary,
          title: const Text('My Cart', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(26),
                  decoration: const BoxDecoration(
                    color: Color(0xFFEFF6FF),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.remove_shopping_cart_outlined, size: 64, color: kNavyPrimary),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Your Cart is Empty',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 10),
                Text(
                  'You cannot place an order with 0 items. Please browse the canteen menu and add at least one delicious item to proceed.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 14, height: 1.4),
                ),
                const SizedBox(height: 20),
                // Edge Case Validation Notice Card (DOCX Requirement)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.info_outline_rounded, color: Color(0xFFDC2626), size: 20),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Checkout blocked: Cart must contain between 1 and 20 items to place an order.',
                          style: TextStyle(color: Color(0xFF991B1B), fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.restaurant_menu_rounded),
                    label: const Text('Browse Campus Menu', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kNavyPrimary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 2,
                    ),
                    onPressed: () {
                      if (widget.onBrowseMenu != null) {
                        widget.onBrowseMenu!();
                      } else if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final subtotal = cart.total;
    final campusFee = 1000;
    final grandTotal = subtotal + campusFee;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: kNavyPrimary,
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                onPressed: () => Navigator.pop(context),
              )
            : null,
        title: const Text('My Cart & Checkout', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        actions: [
          TextButton(
            onPressed: () => cart.clear(),
            child: const Text('Clear All', style: TextStyle(color: Colors.white70)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Restaurant Info Header
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.restaurant, color: kNavyPrimary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cart.restaurantName ?? 'Campus Canteen',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      Text(
                        'Pickup at Counter • Fast Lane',
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Sold out banner if any item unavailable
          if (cart.hasUnavailable)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626)),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Some items are sold out. Remove them to proceed.',
                      style: TextStyle(color: Color(0xFFB91C1C), fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                  TextButton(
                    onPressed: () => cart.removeUnavailable(),
                    child: const Text('Remove', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFDC2626))),
                  ),
                ],
              ),
            ),

          // Items list with Quantity steppers and Custom Cooking Notes
          for (final item in cart.items)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: item.isUnavailable ? const Color(0xFFFEF2F2) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: item.isUnavailable ? const Color(0xFFFCA5A5) : Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${formatBdt(item.price)} each',
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      // Stepper: - QTY +
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove, size: 16),
                              onPressed: () => cart.setQuantity(item.id, item.qty - 1),
                            ),
                            Text('${item.qty}', style: const TextStyle(fontWeight: FontWeight.bold)),
                            IconButton(
                              icon: const Icon(Icons.add, size: 16),
                              onPressed: item.qty >= 20 ? null : () => cart.setQuantity(item.id, item.qty + 1),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 18),
                  // Preparation Note
                  TextField(
                    controller: TextEditingController(text: item.note),
                    maxLength: 120,
                    onChanged: (v) => cart.setNote(item.id, v),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Special cooking note (e.g. less spicy, no onions)',
                      hintStyle: TextStyle(fontSize: 12, color: Colors.grey.shade400),
                      prefixIcon: const Icon(Icons.edit_note, size: 18, color: Colors.blueGrey),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: Colors.grey.shade200),
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 16),
          // Pickup Time Slot Selection
          const Text('Choose Counter Pickup Slot', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final slot in [0, 15, 30, 45])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(slot == 0 ? 'ASAP' : '+$slot mins'),
                      selected: _selectedSlot == slot,
                      selectedColor: kNavyPrimary,
                      backgroundColor: Colors.white,
                      labelStyle: TextStyle(
                        color: _selectedSlot == slot ? Colors.white : Colors.black87,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                      onSelected: (_) => setState(() => _selectedSlot = slot),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          // Payment Method Selection (DOCX Requirement)
          const Text('Select Payment Method', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: kNavyPrimary.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: kNavyPrimary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.point_of_sale_rounded, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('Pay at Counter', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: kNavyPrimary)),
                          SizedBox(width: 6),
                          Icon(Icons.check_circle_rounded, color: kGreenAccent, size: 16),
                        ],
                      ),
                      Text('Cash or Student ID Card upon pickup', style: TextStyle(color: Colors.blueGrey, fontSize: 12)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: const Text('Default', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: kNavyPrimary)),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          // Price Summary Box
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Subtotal:', style: TextStyle(color: Colors.blueGrey)),
                    Text(formatBdt(subtotal), style: const TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Campus Service Fee:', style: TextStyle(color: Colors.blueGrey)),
                    Text(formatBdt(campusFee), style: const TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total (Pay at Counter):', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    Text(
                      formatBdt(grandTotal),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: kNavyPrimary),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Double-Tap Protected Place Order Button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: kGreenAccent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              onPressed: (cart.hasUnavailable || orderProv.busy || restaurant == null || cart.items.isEmpty)
                  ? null
                  : () async {
                      final orderNum = await orderProv.placeOrder(
                        customerName: authProv.userName,
                        restaurant: restaurant,
                        cart: cart,
                        slotMinutes: _selectedSlot,
                        context: context,
                      );
                      if (orderNum != null && context.mounted) {
                        toast(context, 'Order #$orderNum placed successfully!');
                        if (Navigator.canPop(context)) Navigator.pop(context);
                      }
                    },
              child: Text(
                orderProv.busy ? 'Placing Order...' : 'Place Order • Pay at Counter',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB 3: LIVE ORDER TRACKING & STATUS STEPPER (Center Mockup Screen)
// ============================================================================

class OrdersTab extends StatelessWidget {
  const OrdersTab({super.key});

  @override
  Widget build(BuildContext context) {
    final orderProv = context.watch<OrderProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: kNavyPrimary,
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                onPressed: () => Navigator.pop(context),
              )
            : null,
        title: const Text('Live Order', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
      ),
      body: FeedbackView(
        loading: orderProv.loading,
        error: orderProv.error,
        empty: orderProv.orders.isEmpty,
        emptyText: 'You have not placed any orders yet.',
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (orderProv.activeOrder != null) ...[
              ActiveOrderCard(order: orderProv.activeOrder!),
              const SizedBox(height: 24),
            ],
            if (orderProv.pastOrders.isNotEmpty) ...[
              const Text(
                'Past Order History',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 10),
              for (final past in orderProv.pagedPastOrders)
                PastOrderCard(order: past),
              if (orderProv.hasMoreHistory)
                Center(
                  child: TextButton.icon(
                    icon: const Icon(Icons.expand_more_rounded),
                    label: const Text('Load More Orders'),
                    onPressed: () => orderProv.loadMoreHistory(),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class ActiveOrderCard extends StatelessWidget {
  final Record order;
  const ActiveOrderCard({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final orderProv = context.watch<OrderProvider>();
    final status = order.text('status').toLowerCase();
    final waitMinutes = orderProv.estimateWaitMinutes(order);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Mint Green Order Header Banner (Matches Mockup Center Screen)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: kMintLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFC8E6C9)),
            ),
            child: Text(
              'Order #${order.text('orderNumber', '---')} - ${order.text('restaurantName', 'IUB Green Canteen')}',
              style: const TextStyle(
                color: Color(0xFF1B5E20),
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(height: 18),

          // VERTICAL CONNECTED STEPPER (Matches Mockup Center Screen)
          VerticalLiveOrderStepper(order: order),

          const SizedBox(height: 18),
          const Divider(height: 1),
          const SizedBox(height: 14),

          // Bottom Info Pills (Wait Time + Pay at Counter)
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.timer_outlined, size: 16, color: kNavyPrimary),
                      const SizedBox(width: 6),
                      Text(
                        '~$waitMinutes mins remaining',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: kNavyPrimary),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.payment_rounded, size: 16, color: Colors.blueGrey),
                      SizedBox(width: 6),
                      Text(
                        'Pay at Counter',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.blueGrey),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          if (status == 'placed') ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.cancel_outlined, color: Colors.redAccent, size: 18),
                label: const Text('Cancel Order', style: TextStyle(color: Colors.redAccent)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.redAccent),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: orderProv.busy ? null : () => orderProv.cancelOrder(order, context),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================================
// VERTICAL LIVE ORDER STEPPER (Matches Mockup Center Screen)
// ============================================================================

class VerticalLiveOrderStepper extends StatelessWidget {
  final Record order;
  const VerticalLiveOrderStepper({super.key, required this.order});

  static const stages = [
    {'key': 'placed', 'title': 'Placed', 'sub': 'Placed order received', 'counter': 'Counter 2'},
    {'key': 'accepted', 'title': 'Accepted', 'sub': 'Accepted by kitchen staff', 'counter': 'Counter 2'},
    {'key': 'preparing', 'title': 'Preparing', 'sub': 'Live food being prepared', 'counter': null},
    {'key': 'ready', 'title': 'Ready for Pickup', 'sub': 'Awaiting pickup at counter', 'counter': null},
    {'key': 'completed', 'title': 'Completed', 'sub': 'Order completed', 'counter': null},
  ];

  @override
  Widget build(BuildContext context) {
    final currentStatus = order.text('status').toLowerCase();
    final currentIndex = stages.indexWhere((s) => s['key'] == currentStatus);

    return Column(
      children: [
        for (var i = 0; i < stages.length; i++) ...[
          _buildStepRow(
            stage: stages[i],
            isDone: i < currentIndex,
            isActive: i == currentIndex,
            isLast: i == stages.length - 1,
          ),
        ],
      ],
    );
  }

  Widget _buildStepRow({
    required Map<String, String?> stage,
    required bool isDone,
    required bool isActive,
    required bool isLast,
  }) {
    Color circleColor;
    Widget icon;

    if (isDone) {
      circleColor = kNavyPrimary;
      icon = const Icon(Icons.check, size: 14, color: Colors.white);
    } else if (isActive) {
      circleColor = kGreenAccent;
      icon = Container(
        width: 10,
        height: 10,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
      );
    } else {
      circleColor = Colors.grey.shade300;
      icon = const SizedBox();
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Step Dot and Connecting Vertical Line
          Column(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: circleColor,
                  shape: BoxShape.circle,
                  border: isActive
                      ? Border.all(color: kGreenAccent.withValues(alpha: 0.35), width: 4)
                      : null,
                ),
                alignment: Alignment.center,
                child: icon,
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: isDone ? kNavyPrimary : Colors.grey.shade300,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),

          // Step Title, Subtitle, and Optional Counter Chip
          Expanded(
            child: Container(
              padding: const EdgeInsets.only(bottom: 18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stage['title']!,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: (isDone || isActive) ? FontWeight.bold : FontWeight.w500,
                            color: isActive ? kGreenDark : ((isDone) ? const Color(0xFF0F172A) : Colors.grey.shade600),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          stage['sub']!,
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                        ),
                      ],
                    ),
                  ),
                  if (stage['counter'] != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isDone ? const Color(0xFFEFF6FF) : const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        stage['counter']!,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isDone ? kNavyPrimary : const Color(0xFF16A34A),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PastOrderCard extends StatelessWidget {
  final Record order;
  const PastOrderCard({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final status = order.text('status').toLowerCase();
    final isDone = status == 'completed';
    final isCancelled = status == 'cancelled';
    final cancelReason = order.text('cancelReason');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Order #${order.text('orderNumber')}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isDone ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isDone ? 'COMPLETED' : 'CANCELLED',
                  style: TextStyle(
                    color: isDone ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                    fontWeight: FontWeight.bold,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            order.text('restaurantName'),
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
          // Show cancellation reason if present
          if (isCancelled && cancelReason.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Text(
                'Reason: $cancelReason',
                style: const TextStyle(fontSize: 12, color: Color(0xFFB91C1C)),
              ),
            ),
          ],
          const Divider(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total: ${formatBdt(order.number('total'))}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Reorder button for completed orders
                  if (isDone)
                    TextButton.icon(
                      icon: const Icon(Icons.replay_rounded, size: 16),
                      label: const Text('Reorder', style: TextStyle(fontWeight: FontWeight.bold)),
                      style: TextButton.styleFrom(foregroundColor: kGreenDark),
                      onPressed: () => _reorder(context, order),
                    ),
                  if (isDone && order['rating'] == null)
                    TextButton(
                      onPressed: () => _showRatingDialog(context, order),
                      child: const Text('Rate ★', style: TextStyle(fontWeight: FontWeight.bold, color: kNavyPrimary)),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _reorder(BuildContext context, Record order) async {
    final cart = context.read<CartProvider>();
    final items = order['items'] as List? ?? [];
    if (items.isEmpty) {
      toast(context, 'No items to reorder.');
      return;
    }

    final restaurantId = order.text('restaurantId');
    final restaurantName = order.text('restaurantName', 'Campus Canteen');

    // If cart has items from a different restaurant, ask to switch
    if (cart.items.isNotEmpty && cart.restaurantId != null && cart.restaurantId != restaurantId) {
      final shouldSwitch = await confirm(
        context,
        'Switch Restaurant?',
        'Your cart has items from "${cart.restaurantName ?? 'another stall'}". Reordering will clear your current cart.',
      );
      if (!context.mounted) return;
      if (shouldSwitch) {
        cart.clear();
        _addReorderItems(context, cart, restaurantId, restaurantName, items);
      }
    } else {
      _addReorderItems(context, cart, restaurantId, restaurantName, items);
    }
  }

  void _addReorderItems(BuildContext context, CartProvider cart, String restaurantId, String restaurantName, List items) {
    cart.reorderFromPast(restaurantId, restaurantName, items);
    toast(context, 'Items added to cart from previous order.');
  }

  void _showRatingDialog(BuildContext context, Record order) {
    int rating = 5;
    final feedbackCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Rate Your Food & Service'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 1; i <= 5; i++)
                    IconButton(
                      icon: Icon(
                        i <= rating ? Icons.star_rounded : Icons.star_border_rounded,
                        color: Colors.amber,
                        size: 32,
                      ),
                      onPressed: () => setState(() => rating = i),
                    ),
                ],
              ),
              TextField(
                controller: feedbackCtrl,
                decoration: const InputDecoration(
                  hintText: 'Any comments for the kitchen...',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kNavyPrimary),
              onPressed: () {
                context.read<OrderProvider>().submitRating(order.id, rating, feedbackCtrl.text, context);
                Navigator.pop(ctx);
              },
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// TAB 4: PROFILE & ROLE-GUARDED KITCHEN DASHBOARD
// ============================================================================

class UserProfileTab extends StatelessWidget {
  const UserProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final authProv = context.watch<CampusAuthProvider>();
    final orderProv = context.watch<OrderProvider>();
    final isStaff = authProv.isKitchenStaff;

    final totalOrderCount = orderProv.orders.isNotEmpty ? orderProv.orders.length : authProv.userOrderCount;
    final activeOrdersCount = orderProv.orders.where((o) {
      final s = (o['status'] ?? '').toString().toLowerCase();
      return s == 'placed' || s == 'accepted' || s == 'preparing' || s == 'ready';
    }).length;
    final completedOrdersCount = orderProv.orders.where((o) => (o['status'] ?? '').toString().toLowerCase() == 'completed').length;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: kNavyPrimary,
        title: const Text('My Profile', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.white70),
            tooltip: 'Sign out',
            onPressed: () => _handleLogout(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Profile Header Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: kNavyPrimary.withValues(alpha: 0.1),
                  child: const Icon(Icons.person, color: kNavyPrimary, size: 36),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(authProv.userName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                      Text(authProv.userEmail.isEmpty ? 'Student Account' : authProv.userEmail,
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: isStaff ? const Color(0xFFDCFCE7) : const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isStaff ? 'Kitchen Staff' : 'Student Customer',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: isStaff ? const Color(0xFF16A34A) : kNavyPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Order Statistics Row (DOCX Requirement: Customer Order Count)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatItem('Total Orders', '$totalOrderCount', Icons.receipt_long_rounded, kNavyPrimary),
                Container(height: 36, width: 1, color: Colors.grey.shade200),
                _buildStatItem('Active', '$activeOrdersCount', Icons.pending_actions_rounded, const Color(0xFFD97706)),
                Container(height: 36, width: 1, color: Colors.grey.shade200),
                _buildStatItem('Completed', '$completedOrdersCount', Icons.check_circle_outline_rounded, const Color(0xFF16A34A)),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Account Summary details list (User name, Email, Order Count, Role)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Account Summary', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 12),
                _buildInfoRow(Icons.person_outline_rounded, 'User Name', authProv.userName),
                const Divider(height: 20),
                _buildInfoRow(Icons.email_outlined, 'Email', authProv.userEmail.isEmpty ? 'student@iub.edu.bd' : authProv.userEmail),
                const Divider(height: 20),
                _buildInfoRow(Icons.receipt_long_rounded, 'Customer Order Count', '$totalOrderCount total orders placed'),
                const Divider(height: 20),
                _buildInfoRow(Icons.badge_outlined, 'Active Role', isStaff ? 'Kitchen Staff' : 'Student Customer'),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Kitchen Mode launcher
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Kitchen Operations Mode', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 6),
                Text(
                  isStaff
                      ? 'You are assigned as staff to ${authProv.staffRestaurants.length} canteen(s).'
                      : 'Staff accounts are linked to a restaurant by ID in Firestore.',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: Icon(isStaff ? Icons.dashboard_rounded : Icons.lock_outline_rounded),
                    label: Text(isStaff ? 'Open Kitchen Board' : 'Open Kitchen (Role Check)'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isStaff ? kNavyPrimary : Colors.blueGrey,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () {
                      final kitchenProv = context.read<KitchenProvider>();
                      final menuProv = context.read<MenuProvider>();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => MultiProvider(
                            providers: [
                              ChangeNotifierProvider.value(value: authProv),
                              ChangeNotifierProvider.value(value: kitchenProv),
                              ChangeNotifierProvider.value(value: menuProv),
                            ],
                            child: const KitchenDashboardScreen(),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          // Sign Out Button
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
              label: const Text('Sign Out', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.redAccent),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: () => _handleLogout(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 4),
            Text(
              value,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Colors.grey.shade600),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade500, fontWeight: FontWeight.w500)),
            Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
          ],
        ),
      ],
    );
  }

  void _handleLogout(BuildContext context) async {
    final shouldLogout = await confirm(context, 'Sign Out?', 'Your cart will be cleared and you will be signed out.');
    if (!shouldLogout || !context.mounted) return;

    // Clear all provider state on logout
    context.read<CartProvider>().clear();
    context.read<AuthProvider>().logout();
  }
}

// ============================================================================
// KITCHEN BOARD (Right Mockup Screen)
// ============================================================================

class KitchenDashboardScreen extends StatelessWidget {
  const KitchenDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProv = context.watch<CampusAuthProvider>();
    final kitchenProv = context.watch<KitchenProvider>();

    if (!authProv.isKitchenStaff) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          elevation: 0,
          backgroundColor: kNavyPrimary,
          title: const Text('Kitchen Board', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: const BoxDecoration(color: Color(0xFFFEE2E2), shape: BoxShape.circle),
                  child: const Icon(Icons.lock_person_rounded, size: 56, color: Color(0xFFDC2626)),
                ),
                const SizedBox(height: 20),
                const Text('Access Denied', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF991B1B))),
                const SizedBox(height: 8),
                Text(
                  'Your account is not assigned to any kitchen staff role for this campus.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final restaurant = authProv.selectedStaffRestaurant ??
        (authProv.staffRestaurants.isNotEmpty ? authProv.staffRestaurants.first : null);
    if (restaurant == null) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          elevation: 0,
          backgroundColor: kNavyPrimary,
          title: const Text('Kitchen Board', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        ),
        body: const Center(
          child: Text('No restaurant assigned to this staff account.'),
        ),
      );
    }
    kitchenProv.listenToRestaurant(restaurant.id);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          elevation: 0,
          backgroundColor: kNavyPrimary,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text('Kitchen Board', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
          actions: [
            IconButton(
              icon: const Icon(Icons.analytics_outlined, color: Colors.white),
              tooltip: 'Daily Sales Summary',
              onPressed: () => _showDailySalesSummary(context, kitchenProv, restaurant),
            ),
            IconButton(
              icon: const Icon(Icons.edit_note, color: Colors.white),
              tooltip: 'Menu Manager',
              onPressed: () {
                final repo = kitchenProv.repo;
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => MenuManagerScreen(
                      restaurant: restaurant,
                      repo: repo,
                    ),
                  ),
                );
              },
            ),
          ],
          bottom: TabBar(
            indicatorColor: kGreenAccent,
            indicatorWeight: 3,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            tabs: [
              Tab(text: 'New (${kitchenProv.newOrders.length})'),
              Tab(text: 'Prep (${kitchenProv.prepOrders.length})'),
              Tab(text: 'Ready (${kitchenProv.readyOrders.length})'),
            ],
          ),
        ),
        body: Column(
          children: [
            // Daily Sales Summary Banner (DOCX Stretch Goal: Daily sales summary for kitchen staff)
            InkWell(
              onTap: () => _showDailySalesSummary(context, kitchenProv, restaurant),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  border: Border(bottom: BorderSide(color: Colors.green.shade200)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.point_of_sale_rounded, size: 20, color: Color(0xFF16A34A)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Today: ${formatBdt(kitchenProv.todayCompletedRevenue)} (${kitchenProv.completedOrders.length} completed, ${kitchenProv.orders.length} total)',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF15803D),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.green.shade300),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Sales Report', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF16A34A))),
                          SizedBox(width: 2),
                          Icon(Icons.chevron_right_rounded, size: 14, color: Color(0xFF16A34A)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildOrderList(kitchenProv.newOrders, kitchenProv, 'No new incoming orders.'),
                  _buildOrderList(kitchenProv.prepOrders, kitchenProv, 'No orders currently in preparation.'),
                  _buildOrderList(kitchenProv.readyOrders, kitchenProv, 'No orders awaiting counter pickup.'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDailySalesSummary(BuildContext context, KitchenProvider prov, Record restaurant) {
    final topItems = prov.todayItemQuantities.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.75,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Daily Sales Summary',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                    Text(
                      '${restaurant.text('name')} • Today\'s Performance',
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text('Live Summary', style: TextStyle(color: Color(0xFF1D4ED8), fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Revenue Metric Cards Row
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFBBF7D0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Completed Sales', style: TextStyle(fontSize: 12, color: Color(0xFF15803D), fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text(
                          formatBdt(prov.todayCompletedRevenue),
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF16A34A)),
                        ),
                        Text('${prov.completedOrders.length} paid orders', style: TextStyle(fontSize: 11, color: Colors.green.shade800)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Total Pipeline', style: TextStyle(fontSize: 12, color: Color(0xFF475569), fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text(
                          formatBdt(prov.todayTotalRevenue),
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                        ),
                        Text('${prov.orders.length} total orders', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Orders Queue Breakdown
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildQueueCount('New', '${prov.newOrders.length}', const Color(0xFF2563EB)),
                  Container(height: 28, width: 1, color: Colors.grey.shade200),
                  _buildQueueCount('Prep', '${prov.prepOrders.length}', const Color(0xFFD97706)),
                  Container(height: 28, width: 1, color: Colors.grey.shade200),
                  _buildQueueCount('Ready', '${prov.readyOrders.length}', const Color(0xFF059669)),
                  Container(height: 28, width: 1, color: Colors.grey.shade200),
                  _buildQueueCount('Cancelled', '${prov.cancelledOrders.length}', const Color(0xFFDC2626)),
                ],
              ),
            ),
            const SizedBox(height: 20),

            const Text(
              'Top Selling Items Today',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 8),

            Expanded(
              child: topItems.isEmpty
                  ? Center(
                      child: Text(
                        'No items sold today yet.',
                        style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                      ),
                    )
                  : ListView.builder(
                      itemCount: topItems.length,
                      itemBuilder: (context, idx) {
                        final item = topItems[idx];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Row(
                            children: [
                              Text(
                                '#${idx + 1}',
                                style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey.shade500, fontSize: 13),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  item.key,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '${item.value} sold',
                                  style: const TextStyle(color: Color(0xFF1D4ED8), fontWeight: FontWeight.bold, fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQueueCount(String label, String count, Color color) {
    return Column(
      children: [
        Text(count, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
      ],
    );
  }

  Widget _buildOrderList(List<Record> list, KitchenProvider prov, String emptyText) {
    if (prov.loading) return const Center(child: CircularProgressIndicator());
    if (prov.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, size: 48, color: Colors.redAccent),
              const SizedBox(height: 12),
              Text(
                'Failed to load kitchen orders: ${prov.error}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      );
    }
    if (list.isEmpty) return Center(child: Text(emptyText, style: const TextStyle(color: Colors.grey)));

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      itemBuilder: (ctx, i) => KitchenOrderCard(order: list[i], provider: prov),
    );
  }
}

class KitchenOrderCard extends StatelessWidget {
  final Record order;
  final KitchenProvider provider;
  const KitchenOrderCard({super.key, required this.order, required this.provider});

  @override
  Widget build(BuildContext context) {
    final status = order.text('status').toLowerCase();
    final items = order['items'] as List? ?? [];
    final elapsed = _formatElapsedTime(order['createdAt']);
    // Safe fallback for deleted/missing user documents
    final customerName = order.text('customerName').isEmpty
        ? 'Unknown user'
        : order.text('customerName');

    // Pickup time on order card (DOCX Requirement)
    final pickupLabel = order.text('pickupSlotLabel');
    final pickupDisplay = _formatPickupDisplay(order['pickupSlot'], pickupLabel);

    // Explicit item quantities count (DOCX Requirement)
    var totalQty = 0;
    for (final it in items) {
      totalQty += (it['qty'] as num? ?? 1).toInt();
    }

    // Extract cooking notes if any item has one
    final allNotes = <String>[];
    for (final it in items) {
      final note = (it['note'] ?? '').toString().trim();
      if (note.isNotEmpty) allNotes.add(note);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: #014 on Left, 4m ago badge on Right (Matches Mockup)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    'Order #${order.text('orderNumber')}',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    customerName,
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: kPeachBadge,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  elapsed,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: kPeachText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Sub-header: Pickup Time Slot & Total Quantity Badges (Kitchen Board Requirements)
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.schedule, size: 14, color: Color(0xFF16A34A)),
                    const SizedBox(width: 5),
                    Text(
                      'Pickup Time: $pickupDisplay',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF15803D),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.restaurant_menu, size: 13, color: Color(0xFF475569)),
                    const SizedBox(width: 4),
                    Text(
                      '$totalQty ${totalQty == 1 ? 'item' : 'items'}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Numbered Items List with explicit, prominent quantity chips
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: Text(
                      'Qty: ${items[i]['qty'] ?? 1}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${items[i]['name'] ?? 'Item'}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Special Notes Highlight Box (Matches Mockup Right Screen)
          if (allNotes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: kPeachLight,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFFE0B2)),
              ),
              child: Row(
                children: [
                  const Text('🔥 ', style: TextStyle(fontSize: 14)),
                  Expanded(
                    child: Text(
                      allNotes.join(', '),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFB45309),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),
          // Action Buttons Row (Matches Mockup Right Screen)
          _buildActionButtons(context, status),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context, String status) {
    if (status == 'placed') {
      return Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 42,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kGreenAccent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                onPressed: provider.busy ? null : () => provider.advance(order, 'accepted', context: context),
                child: const Text('Start Prep', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.redAccent,
              side: const BorderSide(color: Colors.redAccent),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: provider.busy ? null : () => _showRejectDialog(context),
            child: const Text('Reject'),
          ),
        ],
      );
    }

    if (status == 'accepted') {
      return SizedBox(
        width: double.infinity,
        height: 42,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: kGreenAccent,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            elevation: 0,
          ),
          onPressed: provider.busy ? null : () => provider.advance(order, 'preparing', context: context),
          child: const Text('Cooking in Kitchen', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      );
    }

    if (status == 'preparing') {
      return SizedBox(
        width: double.infinity,
        height: 42,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: kGreenAccent,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            elevation: 0,
          ),
          onPressed: provider.busy ? null : () => provider.advance(order, 'ready', context: context),
          child: const Text('Mark Ready', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      );
    }

    if (status == 'ready') {
      return SizedBox(
        width: double.infinity,
        height: 42,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: kNavyPrimary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            elevation: 0,
          ),
          onPressed: provider.busy ? null : () => provider.advance(order, 'completed', context: context),
          child: const Text('Complete Pickup', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      );
    }

    return const SizedBox();
  }

  void _showRejectDialog(BuildContext context) {
    var reason = 'Kitchen too busy';
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Reject Order'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final r in ['Kitchen too busy', 'Ingredients out of stock', 'Cafeteria closing'])
                ListTile(
                  dense: true,
                  title: Text(r),
                  leading: Icon(
                    reason == r ? Icons.radio_button_checked : Icons.radio_button_off,
                    color: reason == r ? kNavyPrimary : Colors.grey,
                  ),
                  onTap: () => setState(() => reason = r),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: () {
                provider.advance(order, 'cancelled', reason: reason, context: context);
                Navigator.pop(ctx);
              },
              child: const Text('Reject Order'),
            ),
          ],
        ),
      ),
    );
  }

  String _formatElapsedTime(dynamic raw) {
    if (raw is! Timestamp) return 'Just now';
    final diff = DateTime.now().difference(raw.toDate());
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    return '${diff.inHours}h ago';
  }

  String _formatPickupDisplay(dynamic slotRaw, dynamic labelRaw) {
    final label = (labelRaw ?? '').toString().trim();
    if (label.isNotEmpty) {
      if (slotRaw is Timestamp) {
        final dt = slotRaw.toDate();
        final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
        final ampm = dt.hour >= 12 ? 'PM' : 'AM';
        final m = dt.minute.toString().padLeft(2, '0');
        return '$label ($h:$m $ampm)';
      }
      return label;
    }
    if (slotRaw is Timestamp) {
      final dt = slotRaw.toDate();
      final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
      final ampm = dt.hour >= 12 ? 'PM' : 'AM';
      final m = dt.minute.toString().padLeft(2, '0');
      return 'At $h:$m $ampm';
    }
    return 'ASAP';
  }
}

// ============================================================================
// MENU MANAGER SCREEN
// ============================================================================

class MenuManagerScreen extends StatelessWidget {
  final Record restaurant;
  final FoodRepository? repo;
  const MenuManagerScreen({super.key, required this.restaurant, this.repo});

  @override
  Widget build(BuildContext context) {
    FoodRepository? repository = repo;
    if (repository == null) {
      try {
        repository = context.read<KitchenProvider>().repo;
      } catch (_) {
        try {
          repository = context.read<MenuProvider>().repo;
        } catch (_) {
          repository = FoodRepository();
        }
      }
    }
    final activeRepo = repository;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: kNavyPrimary,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('${restaurant.text('name')} Menu', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded, color: Colors.white),
            tooltip: 'Add Item',
            onPressed: () => _showAddEditDialog(context, activeRepo),
          ),
        ],
      ),
      body: StreamBuilder<List<Record>>(
        stream: activeRepo.menu(restaurant.id),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline_rounded, size: 48, color: Colors.redAccent),
                    const SizedBox(height: 12),
                    Text(
                      'Failed to load menu: ${snap.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            );
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final items = snap.data!;
          if (items.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.restaurant_menu_outlined, size: 48, color: Colors.grey),
                  SizedBox(height: 12),
                  Text('No menu items yet. Tap "+" to add.', style: TextStyle(color: Colors.grey, fontSize: 14)),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            itemBuilder: (ctx, i) {
              final it = items[i];
              final available = it.flag('available');
              return Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text(it.text('name'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${formatBdt(it.number('price'))} • ${it.text('category')}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(
                        value: available,
                        activeThumbColor: kGreenAccent,
                        onChanged: (_) async {
                          try {
                            await activeRepo.toggleAvailability(restaurant.id, it.id, available);
                          } catch (e) {
                            if (ctx.mounted) toast(ctx, 'Update failed: $e');
                          }
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit, size: 18),
                        onPressed: () => _showAddEditDialog(context, activeRepo, item: it),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showAddEditDialog(BuildContext context, FoodRepository repo, {Record? item}) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: item?.text('name') ?? '');
    final descCtrl = TextEditingController(text: item?.text('description') ?? '');
    final catCtrl = TextEditingController(text: item?.text('category') ?? 'Main Meals');
    final priceCtrl = TextEditingController(text: item != null ? (item.number('price') / 100).toStringAsFixed(0) : '');
    bool isVeg = item?.flag('isVeg') ?? false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(item == null ? 'Add Menu Item' : 'Edit Menu Item'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    maxLength: 80,
                    decoration: const InputDecoration(labelText: 'Item Name'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Item name is required' : null,
                  ),
                  TextFormField(
                    controller: descCtrl,
                    maxLength: 200,
                    decoration: const InputDecoration(labelText: 'Description'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Description is required' : null,
                  ),
                  TextFormField(
                    controller: catCtrl,
                    maxLength: 40,
                    decoration: const InputDecoration(labelText: 'Category'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Category is required' : null,
                  ),
                  TextFormField(
                    controller: priceCtrl,
                    maxLength: 10,
                    decoration: const InputDecoration(labelText: 'Price (৳)'),
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Price is required';
                      final p = int.tryParse(v.trim());
                      if (p == null || p <= 0) return 'Enter a valid positive price';
                      return null;
                    },
                  ),
                  CheckboxListTile(
                    title: const Text('Vegetarian'),
                    value: isVeg,
                    onChanged: (v) => setState(() => isVeg = v ?? false),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kNavyPrimary),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final price = int.parse(priceCtrl.text.trim());

                try {
                  if (item == null) {
                    await repo.addMenuItem(
                      restaurant.id,
                      name: nameCtrl.text.trim(),
                      description: descCtrl.text.trim(),
                      category: catCtrl.text.trim(),
                      price: price * 100,
                      isVeg: isVeg,
                    );
                  } else {
                    await repo.editMenuItem(
                      restaurant.id,
                      item.id,
                      name: nameCtrl.text.trim(),
                      description: descCtrl.text.trim(),
                      category: catCtrl.text.trim(),
                      price: price * 100,
                      isVeg: isVeg,
                    );
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                } catch (e) {
                  if (ctx.mounted) toast(ctx, 'Save failed: $e');
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
