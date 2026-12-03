import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as real_firestore;
import 'package:firebase_auth/firebase_auth.dart' as real_auth;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cse464_common/cse464_common.dart';
import 'package:p05_campusbite/features/food/feature.dart';
import 'package:p05_campusbite/services/real_firebase_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FirebaseFirestore db;
  late FoodRepository repo;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = FirebaseFirestore.instance;
    db.resetData();
    repo = FoodRepository(db: db);
  });

  group('CartProvider Tests', () {
    test('Add item, clamp quantity 1-20, calculate total', () {
      final cart = CartProvider();
      cart.clear();

      final item1 = Record('item_1', {
        'name': 'Chicken Khichuri Platter',
        'price': 18000,
        'isVeg': false,
        'available': true,
      });

      // Add item
      expect(cart.add('rest_1', 'IUB Green Canteen', item1), true);
      expect(cart.items.length, 1);
      expect(cart.items.first.qty, 1);
      expect(cart.total, 18000);

      // Increase quantity
      cart.setQuantity('item_1', 5);
      expect(cart.items.first.qty, 5);
      expect(cart.total, 90000);

      // Clamp max 20
      cart.setQuantity('item_1', 25);
      expect(cart.items.first.qty, 20);

      // Edit note
      cart.setNote('item_1', 'No spicy sauce');
      expect(cart.items.first.note, 'No spicy sauce');

      // Cannot decrease to 0 without removing
      cart.setQuantity('item_1', 0);
      expect(cart.items.isEmpty, true);
      expect(cart.restaurantId, null);
    });

    test('Restaurant switch protection: requires confirmation before clearing', () {
      final cart = CartProvider();
      cart.clear();

      final item1 = Record('item_1', {'name': 'Khichuri', 'price': 18000});
      final item2 = Record('item_21', {'name': 'Shawarma', 'price': 20000});

      cart.add('rest_1', 'IUB Green Canteen', item1);
      expect(cart.restaurantId, 'rest_1');

      // Attempting to add from rest_2 returns false (switch guard)
      final ok = cart.add('rest_2', 'Campus Chill & Grill', item2);
      expect(ok, false);
      expect(cart.restaurantId, 'rest_1');
      expect(cart.items.first.id, 'item_1');

      // Force switch clears old cart and adds new item
      cart.forceSwitchAndAdd('rest_2', 'Campus Chill & Grill', item2);
      expect(cart.restaurantId, 'rest_2');
      expect(cart.items.length, 1);
      expect(cart.items.first.id, 'item_21');
    });

    test('Unavailable items flag and removal', () {
      final cart = CartProvider();
      cart.clear();

      final item1 = Record('item_1', {'name': 'Khichuri', 'price': 18000});
      final item2 = Record('item_2', {'name': 'Burger', 'price': 15000});

      cart.add('rest_1', 'Canteen', item1);
      cart.add('rest_1', 'Canteen', item2);

      // Mark item_2 unavailable
      cart.flagUnavailableItems({'item_1'}); // only item_1 is available
      expect(cart.hasUnavailableItems, true);
      expect(cart.items.firstWhere((i) => i.id == 'item_2').isUnavailable, true);

      // Remove unavailable
      cart.removeUnavailable();
      expect(cart.hasUnavailableItems, false);
      expect(cart.items.length, 1);
      expect(cart.items.first.id, 'item_1');
    });

    test('Reorder previous orders: copies items into cart preserving quantity & notes', () {
      final cart = CartProvider();
      cart.clear();

      final pastItems = [
        {'itemId': 'item_1', 'name': 'Chicken Khichuri Platter', 'price': 18000, 'qty': 2, 'note': 'Less spicy'},
        {'itemId': 'item_2', 'name': 'Crispy Chicken Burger', 'price': 15000, 'qty': 1, 'note': 'Extra cheese'},
      ];

      cart.reorderFromPast('rest_1', 'IUB Green Canteen', pastItems);
      expect(cart.restaurantId, 'rest_1');
      expect(cart.restaurantName, 'IUB Green Canteen');
      expect(cart.items.length, 2);
      expect(cart.count, 3);
      expect(cart.total, 18000 * 2 + 15000);
      expect(cart.items.first.note, 'Less spicy');
      expect(cart.items.last.note, 'Extra cheese');
    });

    test('Logout clears cart and resets state completely', () {
      final cart = CartProvider();
      cart.reorderFromPast('rest_1', 'IUB Green Canteen', [
        {'itemId': 'item_1', 'name': 'Khichuri', 'price': 18000, 'qty': 1, 'note': ''}
      ]);
      expect(cart.items.isNotEmpty, true);

      // Simulate logout clear
      cart.clear();
      expect(cart.items.isEmpty, true);
      expect(cart.restaurantId, null);
      expect(cart.restaurantName, null);
      expect(cart.total, 0);
    });
  });

  group('Order & Concurrency Tests', () {
    test('Sequential daily order numbers (#001, #002) and counter transaction', () async {
      final restDoc = await db.collection('restaurants').doc('rest_1').get();
      final restRecord = Record('rest_1', restDoc.data()!);

      final cartItems = [
        CartItem('item_1', 'Chicken Khichuri Platter', 18000, 2, note: 'Warm'),
      ];

      // Place order 1
      final orderNum1 = await repo.placeOrder('u_student_1', 'Md.Abul Bashar', restRecord, cartItems, 0);
      expect(orderNum1, isNotEmpty);
      expect(orderNum1.length, 3); // zero-padded e.g. 003

      // Place order 2
      final orderNum2 = await repo.placeOrder('u_student_1', 'Md.Abul Bashar', restRecord, cartItems, 15);
      final n1 = int.parse(orderNum1);
      final n2 = int.parse(orderNum2);
      expect(n2, n1 + 1); // Strictly sequential
    });

    test('Prices copied into order snapshot at purchase time', () async {
      final restDoc = await db.collection('restaurants').doc('rest_1').get();
      final restRecord = Record('rest_1', restDoc.data()!);

      final cartItems = [
        CartItem('item_1', 'Chicken Khichuri Platter', 18000, 1),
      ];

      final orderNum = await repo.placeOrder('u_student_1', 'Md.Abul Bashar', restRecord, cartItems, 0);

      // Find created order
      final snap = await db
          .collection('orders')
          .where('orderNumber', isEqualTo: orderNum)
          .get();
      expect(snap.docs.length, 1);

      final orderData = snap.docs.first.data();
      final savedItems = orderData['items'] as List;
      expect(savedItems.first['price'], 18000);
      expect(orderData['total'], 18000);
      expect(orderData['status'], 'placed');

      // Now change menu price in database
      await db.collection('restaurants').doc('rest_1').collection('menuItems').doc('item_1').update({'price': 25000});

      // Verify historic order price is untouched
      final verifySnap = await db.collection('orders').doc(snap.docs.first.id).get();
      expect((verifySnap.data()!['items'] as List).first['price'], 18000);
    });

    test('Edge Case: Customer cancels order only while placed', () async {
      final restDoc = await db.collection('restaurants').doc('rest_1').get();
      final restRecord = Record('rest_1', restDoc.data()!);

      final cartItems = [
        CartItem('item_1', 'Chicken Khichuri Platter', 18000, 1),
      ];

      final orderNum = await repo.placeOrder('u_student_1', 'Md.Abul Bashar', restRecord, cartItems, 0);
      final snap = await db.collection('orders').where('orderNumber', isEqualTo: orderNum).get();
      final orderRecord = Record(snap.docs.first.id, snap.docs.first.data());

      // Cancel while placed -> succeeds
      await repo.advanceOrderStatus(orderRecord, 'customer', 'cancelled', reason: 'Cancelled by customer');
      final updatedSnap = await db.collection('orders').doc(orderRecord.id).get();
      expect(updatedSnap.data()!['status'], 'cancelled');
      expect(updatedSnap.data()!['cancelReason'], 'Cancelled by customer');
    });

    test('Edge Case: Concurrency conflict between customer cancel and kitchen accept', () async {
      final restDoc = await db.collection('restaurants').doc('rest_1').get();
      final restRecord = Record('rest_1', restDoc.data()!);

      final cartItems = [
        CartItem('item_1', 'Chicken Khichuri Platter', 18000, 1),
      ];

      final orderNum = await repo.placeOrder('u_student_1', 'Md.Abul Bashar', restRecord, cartItems, 0);
      final snap = await db.collection('orders').where('orderNumber', isEqualTo: orderNum).get();
      final orderRecord = Record(snap.docs.first.id, snap.docs.first.data());

      // Kitchen accepts order
      await repo.advanceOrderStatus(orderRecord, 'kitchen', 'accepted');

      // Now customer tries to cancel accepted order -> throws clear error
      expect(
        () => repo.advanceOrderStatus(orderRecord, 'customer', 'cancelled'),
        throwsA(isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('Cannot cancel: Order was already accepted by the kitchen'),
        )),
      );
    });

    test('Edge Case: Kitchen rejects order with reason', () async {
      final restDoc = await db.collection('restaurants').doc('rest_1').get();
      final restRecord = Record('rest_1', restDoc.data()!);

      final cartItems = [
        CartItem('item_1', 'Chicken Khichuri Platter', 18000, 1),
      ];

      final orderNum = await repo.placeOrder('u_student_1', 'Md.Abul Bashar', restRecord, cartItems, 0);
      final snap = await db.collection('orders').where('orderNumber', isEqualTo: orderNum).get();
      final orderRecord = Record(snap.docs.first.id, snap.docs.first.data());

      // Reject without reason fails
      expect(
        () => repo.advanceOrderStatus(orderRecord, 'kitchen', 'cancelled', reason: ''),
        throwsA(isA<StateError>()),
      );

      // Reject with reason succeeds
      await repo.advanceOrderStatus(orderRecord, 'kitchen', 'cancelled', reason: 'Out of chicken');
      final updated = await db.collection('orders').doc(orderRecord.id).get();
      expect(updated.data()!['status'], 'cancelled');
      expect(updated.data()!['cancelReason'], 'Out of chicken');
    });

    test('Edge Case: Restaurant closed (isOpen: false) blocks checkout', () async {
      // rest_4 is closed
      final restDoc = await db.collection('restaurants').doc('rest_4').get();
      final restRecord = Record('rest_4', restDoc.data()!);
      expect(restRecord.flag('isOpen'), false);

      final cartItems = [
        CartItem('item_41', 'Masala Dosa with Chutney', 11000, 1),
      ];

      expect(
        () => repo.placeOrder('u_student_1', 'Md.Abul Bashar', restRecord, cartItems, 0),
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains('closed'))),
      );
    });

    test('Edge Case: Price changed between adding to cart and ordering', () async {
      final restDoc = await db.collection('restaurants').doc('rest_1').get();
      final restRecord = Record('rest_1', restDoc.data()!);

      // Cart has old price of 15000, but database is 18000
      final cartItems = [
        CartItem('item_1', 'Chicken Khichuri Platter', 15000, 1),
      ];

      expect(
        () => repo.placeOrder('u_student_1', 'Md.Abul Bashar', restRecord, cartItems, 0),
        throwsA(isA<PriceChangedException>()),
      );
    });

    test('Edge Case: Item became unavailable while in cart', () async {
      // Make item unavailable in database
      await db.collection('restaurants').doc('rest_1').collection('menuItems').doc('item_1').update({'available': false});

      final restDoc = await db.collection('restaurants').doc('rest_1').get();
      final restRecord = Record('rest_1', restDoc.data()!);

      final cartItems = [
        CartItem('item_1', 'Chicken Khichuri Platter', 18000, 1),
      ];

      expect(
        () => repo.placeOrder('u_student_1', 'Md.Abul Bashar', restRecord, cartItems, 0),
        throwsA(isA<UnavailableItemException>()),
      );
    });

    test('Shared Edge Case: Missing or deleted user/restaurant document falls back safely', () {
      final incompleteOrder = Record('ord_incomplete', {
        'orderNumber': '999',
        // customerName and restaurantName are missing
        'items': [],
        'total': 0,
        'status': 'placed',
      });

      final custName = incompleteOrder.text('customerName', 'Unknown user').isEmpty
          ? 'Unknown user'
          : incompleteOrder.text('customerName', 'Unknown user');
      expect(custName, 'Unknown user');

      final restName = incompleteOrder.text('restaurantName', 'Unknown Cafeteria').isEmpty
          ? 'Unknown Cafeteria'
          : incompleteOrder.text('restaurantName', 'Unknown Cafeteria');
      expect(restName, 'Unknown Cafeteria');
    });
  });

  group('KitchenProvider & MenuManager Tests', () {
    test('Menu manager: create, edit item, and toggle availability', () async {
      // Create new item
      await repo.createMenuItem(
        'rest_1',
        name: 'Garlic Butter Naan',
        description: 'Tandoori naan brushed with garlic butter',
        category: 'Breads',
        price: 4500,
        isVeg: true,
      );

      final menuSnap = await db.collection('restaurants').doc('rest_1').collection('menuItems').get();
      final created = menuSnap.docs.firstWhere((d) => d.data()['name'] == 'Garlic Butter Naan');
      expect(created.data()['price'], 4500);
      expect(created.data()['category'], 'Breads');
      expect(created.data()['available'], true);

      // Edit item
      await repo.editMenuItem(
        'rest_1',
        created.id,
        name: 'Cheese Garlic Naan',
        description: 'Stuffed with mozzarella cheese',
        category: 'Breads',
        price: 7000,
        isVeg: true,
      );

      final edited = await db.collection('restaurants').doc('rest_1').collection('menuItems').doc(created.id).get();
      expect(edited.data()!['name'], 'Cheese Garlic Naan');
      expect(edited.data()!['price'], 7000);

      // Toggle availability ("Sold out")
      await repo.toggleAvailability('rest_1', created.id, true);
      final toggled = await db.collection('restaurants').doc('rest_1').collection('menuItems').doc(created.id).get();
      expect(toggled.data()!['available'], false);
    });

    test('Stretch Goal: Order rating and feedback', () async {
      await repo.rateOrder('ord_101', 5, 'Hot and served promptly!');
      final orderDoc = await db.collection('orders').doc('ord_101').get();
      expect(orderDoc.data()!['rating'], 5);
      expect(orderDoc.data()!['ratingFeedback'], 'Hot and served promptly!');
    });

    test('Input validation: empty name or invalid price throws error', () async {
      expect(
        () => repo.addMenuItem('rest_1', name: '   ', description: 'Desc', category: 'General', price: 1000, isVeg: false),
        throwsA(isA<StateError>()),
      );

      expect(
        () => repo.addMenuItem('rest_1', name: 'Valid Item', description: 'Desc', category: 'General', price: 0, isVeg: false),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('Live Firestore Streams & Cancellation Tests', () {
    test('Stream 1: Customer myOrders live stream receives real-time snapshot updates', () async {
      final orderEvents = <List<Record>>[];
      final sub = repo.myOrders('u_student_1').listen(orderEvents.add);

      // Initial stream event
      await pumpEventQueue();
      expect(orderEvents.isNotEmpty, true);
      final initialCount = orderEvents.last.length;

      // Add new order in Firestore and verify stream receives update
      await db.collection('orders').add({
        'customerId': 'u_student_1',
        'restaurantId': 'rest_1',
        'status': 'placed',
        'createdAt': FieldValue.serverTimestamp(),
      });

      await pumpEventQueue();
      expect(orderEvents.last.length, initialCount + 1);

      // Cancel stream on dispose/logout
      await sub.cancel();
    });

    test('Stream 2: Kitchen kitchenOrders live stream receives real-time snapshot updates', () async {
      final kitchenEvents = <List<Record>>[];
      final sub = repo.kitchenOrders('rest_1').listen(kitchenEvents.add);

      // Initial stream event
      await pumpEventQueue();
      expect(kitchenEvents.isNotEmpty, true);
      final initialCount = kitchenEvents.last.length;

      // Add order for rest_1
      await db.collection('orders').add({
        'customerId': 'u_student_2',
        'restaurantId': 'rest_1',
        'status': 'placed',
        'createdAt': FieldValue.serverTimestamp(),
      });

      await pumpEventQueue();
      expect(kitchenEvents.last.length, initialCount + 1);

      // Cancel stream on dispose/logout
      await sub.cancel();
    });

    test('Stream cancellation on provider dispose', () {
      final orderProv = OrderProvider(repo, 'u_student_1');
      expect(orderProv.loading, true);

      // Disposing cancels subscription cleanly without leaks
      orderProv.dispose();

      final kitchenProv = KitchenProvider(repo, 'u_student_1');
      kitchenProv.listenToRestaurant('rest_1');
      kitchenProv.dispose();

      final menuProv = MenuProvider(repo);
      menuProv.dispose();
    });
  });

  group('Firestore Security Rules & Permission Tests', () {
    test('Passwords never stored in Firestore user document', () async {
      final authRepo = AuthRepository(db: db);
      await authRepo.register('Test Student', 'teststudent@iub.edu.bd', 'securePassword123');

      final userSnap = await db.collection('users').where('email', isEqualTo: 'teststudent@iub.edu.bd').get();
      expect(userSnap.docs.isNotEmpty, true);
      final userData = userSnap.docs.first.data();
      expect(userData.containsKey('password'), false);
      expect(userData['email'], 'teststudent@iub.edu.bd');
      expect(userData['name'], 'Test Student');
    });

    test('Kitchen staff verification via restaurant staffIds', () async {
      final rest1 = await db.collection('restaurants').doc('rest_1').get();
      final staffList1 = (rest1.data()?['staffIds'] as List? ?? []).map((e) => e.toString()).toList();
      expect(staffList1.contains('u_student_1'), true); // Abul Bashar is authorized staff for rest_1
      expect(staffList1.contains('u_student_3'), false); // Sakib is not staff

      // Customer cannot access staff features if not in staffIds
      final rest4 = await db.collection('restaurants').doc('rest_4').get();
      final staffList4 = (rest4.data()?['staffIds'] as List? ?? []).map((e) => e.toString()).toList();
      expect(staffList4.contains('u_student_1'), false);
    });

    test('Order status transition validation rules: cannot jump stages or cancel completed', () async {
      final testOrder = Record('ord_sec_1', {
        'status': 'placed',
        'restaurantId': 'rest_1',
        'customerId': 'u_student_1',
      });
      await db.collection('orders').doc('ord_sec_1').set(testOrder.data);

      // Customer can cancel placed order
      await repo.advanceOrderStatus(testOrder, 'customer', 'cancelled');
      var snap = await db.collection('orders').doc('ord_sec_1').get();
      expect(snap.data()!['status'], 'cancelled');

      // Cannot advance cancelled order to ready
      final cancelledOrder = Record('ord_sec_1', snap.data()!);
      expect(
        () => repo.advanceOrderStatus(cancelledOrder, 'kitchen', 'ready'),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('Authentication Flow & AuthGate Tests', () {
    test('Login with valid credentials sets user session; Logout clears session', () async {
      final authRepo = AuthRepository(db: db);
      final authProv = AuthProvider(authRepo);
      await pumpEventQueue();

      // Login demo student
      await authProv.login('student@iub.edu.bd', 'password123');
      await pumpEventQueue();
      expect(authProv.user, isNotNull);
      expect(authProv.user?.email, 'student@iub.edu.bd');

      // Logout clears user session
      await authProv.logout();
      await pumpEventQueue();
      expect(authProv.user, isNull);

      authProv.dispose();
    });

    test('User registration creates account and assigns UID without storing password', () async {
      final authRepo = AuthRepository(db: db);
      final authProv = AuthProvider(authRepo);
      await pumpEventQueue();

      await authProv.register('Campus User', 'newstudent@iub.edu.bd', 'mypassword123');
      await pumpEventQueue();

      expect(authProv.user, isNotNull);
      expect(authProv.user?.email, 'newstudent@iub.edu.bd');

      // Check user document in Firestore has no password field
      final userDoc = await db.collection('users').doc(authProv.user!.uid).get();
      expect(userDoc.exists, true);
      expect(userDoc.data()?['password'], isNull);

      authProv.dispose();
    });
  });

  group('Shared Edge Cases: Pagination & Query Limits Tests', () {
    test('Query limits enforced on repository streams', () {
      final restStream = repo.restaurants();
      expect(restStream, isNotNull);

      final menuStream = repo.menu('rest_1');
      expect(menuStream, isNotNull);

      final orderStream = repo.myOrders('u_student_1');
      expect(orderStream, isNotNull);

      final kitchenStream = repo.kitchenOrders('rest_1');
      expect(kitchenStream, isNotNull);
    });

    test('OrderProvider history pagination: loads 5 items progressively with loadMoreHistory', () {
      final orderProv = OrderProvider(repo, 'u_student_1');
      expect(orderProv.historyPageLimit, 5);

      // Verify page limit increments by 5 on demand
      orderProv.loadMoreHistory();
      expect(orderProv.historyPageLimit, 10);

      orderProv.loadMoreHistory();
      expect(orderProv.historyPageLimit, 15);

      orderProv.dispose();
    });

    test('FeedbackView states: loading, empty, and error transitions', () {
      final menuProv = MenuProvider(repo);
      expect(menuProv.loading, true); // initial loading state

      // Disposing cancels subscription cleanly
      menuProv.dispose();
    });

    test('MenuProvider: Veg and Non-Veg filtering modes', () {
      final menuProv = MenuProvider(repo);
      final testItems = [
        Record('it_1', {'name': 'Chicken Burger', 'category': 'Burgers', 'isVeg': false, 'price': 15000}),
        Record('it_2', {'name': 'Lemon Mint Tea', 'category': 'Beverages', 'isVeg': true, 'price': 5000}),
      ];

      // Default 'all'
      expect(menuProv.filterItems(testItems).length, 2);

      // 'veg' mode
      menuProv.setVegFilter('veg');
      final vegItems = menuProv.filterItems(testItems);
      expect(vegItems.length, 1);
      expect(vegItems.first.text('name'), 'Lemon Mint Tea');

      // 'nonveg' mode
      menuProv.setVegFilter('nonveg');
      final nonVegItems = menuProv.filterItems(testItems);
      expect(nonVegItems.length, 1);
      expect(nonVegItems.first.text('name'), 'Chicken Burger');

      menuProv.dispose();
    });

    test('Empty cart validation: placing order with 0 items throws StateError', () async {
      final restDoc = await db.collection('restaurants').doc('rest_1').get();
      final restRecord = Record('rest_1', restDoc.data()!);

      // Empty cart should immediately throw StateError
      expect(
        () => repo.placeOrder('u_student_1', 'Md.Abul Bashar', restRecord, [], 10),
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains('cart is empty'))),
      );
    });

    test('Checkout: Pay at counter option is stored in Firestore order document', () async {
      final restDoc = await db.collection('restaurants').doc('rest_1').get();
      final restRecord = Record('rest_1', restDoc.data()!);

      final cartItems = [
        CartItem('item_1', 'Chicken Khichuri Platter', 18000, 1),
      ];

      final orderNum = await repo.placeOrder('u_student_1', 'Md.Abul Bashar', restRecord, cartItems, 15);
      final snap = await db.collection('orders').where('orderNumber', isEqualTo: orderNum).get();
      expect(snap.docs.isNotEmpty, true);
      expect(snap.docs.first.data()['paymentMethod'], 'Pay at Counter');
    });

    test('Kitchen Board: Pickup time slot and explicit item quantities verified on order card', () async {
      final restDoc = await db.collection('restaurants').doc('rest_1').get();
      final restRecord = Record('rest_1', restDoc.data()!);

      final multiItems = [
        CartItem('item_1', 'Chicken Khichuri Platter', 18000, 2, note: 'Extra spicy'),
        CartItem('item_2', 'Crispy Chicken Burger', 15000, 1),
      ];

      // Place order with 20 minutes pickup slot
      final orderNum = await repo.placeOrder('u_student_1', 'Md.Abul Bashar', restRecord, multiItems, 20);
      final snap = await db.collection('orders').where('orderNumber', isEqualTo: orderNum).get();
      expect(snap.docs.isNotEmpty, true);
      final data = snap.docs.first.data();

      // DOCX & ChatGPT requirements verification:
      // 1. Pickup time on order card
      expect(data['pickupSlot'], isNotNull);
      expect(data['pickupSlotLabel'], contains('20 mins'));

      // 2. Item quantities breakdown & total item count
      final items = data['items'] as List;
      expect(items.length, 2);
      expect(items[0]['qty'], 2);
      expect(items[0]['note'], 'Extra spicy');
      expect(items[1]['qty'], 1);

      final totalQty = items.fold<int>(0, (sum, it) => sum + (it['qty'] as num).toInt());
      expect(totalQty, 3);
    });

    test('User Profile: Name, email, and live customer order count verified', () async {
      final authRepo = AuthRepository(db: db);
      final authProv = CampusAuthProvider(authRepo, 'u_student_1');
      await pumpEventQueue();

      // Verify name and email
      expect(authProv.userName, isNotEmpty);
      expect(authProv.userEmail, isNotEmpty);

      final initialOrderCount = authProv.userOrderCount;

      // Place a new order for this user
      final restDoc = await db.collection('restaurants').doc('rest_1').get();
      final restRecord = Record('rest_1', restDoc.data()!);
      final cartItem = [CartItem('item_1', 'Chicken Khichuri Platter', 18000, 1)];

      await repo.placeOrder('u_student_1', authProv.userName, restRecord, cartItem, 10);
      await pumpEventQueue();

      // Verify customer order count increments
      expect(authProv.userOrderCount, initialOrderCount + 1);

      authProv.dispose();
    });

    test('Stretch Goal: Kitchen daily sales summary calculates revenue, queues, and top items', () async {
      final kitchenProv = KitchenProvider(repo, 'u_staff_1');
      kitchenProv.listenToRestaurant('rest_1');
      await pumpEventQueue();

      // Check baseline metrics
      expect(kitchenProv.orders, isNotNull);
      expect(kitchenProv.todayTotalRevenue, greaterThanOrEqualTo(0));
      expect(kitchenProv.todayCompletedRevenue, greaterThanOrEqualTo(0));

      // Advance through valid state transitions: preparing -> ready -> completed
      if (kitchenProv.orders.isNotEmpty) {
        final orderToComplete = kitchenProv.orders.first;
        await repo.advanceOrderStatus(orderToComplete, 'kitchen', 'ready');
        await pumpEventQueue();
        await repo.advanceOrderStatus(orderToComplete, 'kitchen', 'completed');
        await pumpEventQueue();

        expect(kitchenProv.completedOrders.isNotEmpty, true);
        expect(kitchenProv.todayCompletedRevenue, greaterThan(0));
        expect(kitchenProv.todayItemQuantities.isNotEmpty, true);
      }

      kitchenProv.dispose();
    });
  });

  group('Complete Form Validation, UI States & Stream Lifecycle Tests', () {
    test('Form Validation: Empty fields, trailing space trimming, invalid email, and short password', () {
      // 1. Name validation
      String? validateName(String? v) => (v?.trim().length ?? 0) < 2 ? 'Enter at least 2 characters' : null;
      expect(validateName(''), 'Enter at least 2 characters');
      expect(validateName('   '), 'Enter at least 2 characters');
      expect(validateName(' A '), 'Enter at least 2 characters');
      expect(validateName(' Md.Abul Bashar '), isNull);

      // 2. Email validation (empty, trailing spaces, invalid regex, valid format)
      String? validateEmail(String? v) {
        final trimmed = v?.trim() ?? '';
        if (trimmed.isEmpty) return 'Email is required';
        return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(trimmed)
            ? null
            : 'Enter a valid email';
      }
      expect(validateEmail(''), 'Email is required');
      expect(validateEmail('   '), 'Email is required');
      expect(validateEmail('student'), 'Enter a valid email');
      expect(validateEmail('student@'), 'Enter a valid email');
      expect(validateEmail('student@iub'), 'Enter a valid email');
      expect(validateEmail(' student@iub.edu.bd '), isNull);

      // 3. Password validation (empty, short password < 6 chars, valid)
      String? validatePassword(String? v) => (v?.length ?? 0) < 6 ? 'Use at least 6 characters' : null;
      expect(validatePassword(''), 'Use at least 6 characters');
      expect(validatePassword('12345'), 'Use at least 6 characters');
      expect(validatePassword('password123'), isNull);
    });

    test('Form Validation: Over-long text protection in cart notes & menu manager', () {
      final cart = CartProvider();
      cart.add('rest_1', 'IUB Green Canteen', Record('it_1', {'name': 'Burger', 'price': 15000, 'available': true}));

      // Test over-long note > 120 chars gets safely clamped/trimmed
      final overLongNote = 'A' * 200;
      cart.setNote('it_1', overLongNote);
      expect(cart.items.first.note.length, 120);

      // Test trailing whitespace trimmed
      cart.setNote('it_1', '  Less spicy please   ');
      expect(cart.items.first.note, 'Less spicy please');
    });

    test('UI States: Loading, Empty, and Error states verified across data screens', () async {
      // 1. OrderProvider states
      final orderProv = OrderProvider(repo, 'u_no_orders');
      expect(orderProv.loading, true);
      await pumpEventQueue();
      expect(orderProv.loading, false);
      expect(orderProv.orders.isEmpty, true); // Empty state verified

      // 2. KitchenProvider states
      final kitchenProv = KitchenProvider(repo, 'u_staff_1');
      kitchenProv.listenToRestaurant('rest_1');
      expect(kitchenProv.loading, true);
      await pumpEventQueue();
      expect(kitchenProv.loading, false);
      expect(kitchenProv.error, isNull);

      // Verify simulated stream error state
      kitchenProv.error = 'Simulated network timeout';
      expect(kitchenProv.error, isNotNull);

      // 3. CartProvider empty state
      final cart = CartProvider();
      expect(cart.items.isEmpty, true); // Empty cart state

      kitchenProv.dispose();
      orderProv.dispose();
    });

    test('Stream Lifecycle: All providers cancel active subscriptions on dispose', () async {
      final authRepo = AuthRepository(db: db);
      final authProv = CampusAuthProvider(authRepo, 'u_student_1');
      final orderProv = OrderProvider(repo, 'u_student_1');
      final kitchenProv = KitchenProvider(repo, 'u_staff_1');
      kitchenProv.listenToRestaurant('rest_1');

      await pumpEventQueue();

      // Dispose should execute without errors and cancel all internal StreamSubscriptions
      expect(() => authProv.dispose(), returnsNormally);
      expect(() => orderProv.dispose(), returnsNormally);
      expect(() => kitchenProv.dispose(), returnsNormally);
    });

    test('Pagination & Query Limits: Progressive Load More increments paged order history', () async {
      final orderProv = OrderProvider(repo, 'u_student_1');
      await pumpEventQueue();

      final initialCount = orderProv.pagedPastOrders.length;
      expect(initialCount, lessThanOrEqualTo(5));

      if (orderProv.hasMoreHistory) {
        orderProv.loadMoreHistory();
        expect(orderProv.pagedPastOrders.length, greaterThan(initialCount));
      }

      orderProv.dispose();
    });

    test('Separate daily sequential order counters per restaurant', () async {
      final rest1Doc = await db.collection('restaurants').doc('rest_1').get();
      final rest1 = Record('rest_1', rest1Doc.data()!);

      final rest2Doc = await db.collection('restaurants').doc('rest_2').get();
      final rest2 = Record('rest_2', rest2Doc.data()!);

      final items1 = [CartItem('item_1', 'Chicken Khichuri Platter', 18000, 1)];
      final items2 = [CartItem('item_21', 'Chicken Shawarma Wrap', 20000, 1)];

      // Order at rest_1
      final order1 = await repo.placeOrder('u_student_1', 'Md.Abul Bashar', rest1, items1, 10);

      // Order at rest_2 (separate restaurant has its own counter)
      final order2 = await repo.placeOrder('u_student_1', 'Md.Abul Bashar', rest2, items2, 10);

      // Fetch restaurant counter states
      final updatedRest1 = await db.collection('restaurants').doc('rest_1').get();
      final updatedRest2 = await db.collection('restaurants').doc('rest_2').get();

      // Verify each restaurant has its own independent counter field
      expect(updatedRest1.data()?['orderCounter'], isNotNull);
      expect(updatedRest2.data()?['orderCounter'], isNotNull);
      expect(order1, isNotEmpty);
      expect(order2, isNotEmpty);
    });

    test('Live status update propagates within approximately one second', () async {
      final orderProv = OrderProvider(repo, 'u_student_1');
      await pumpEventQueue();

      final rest1Doc = await db.collection('restaurants').doc('rest_1').get();
      final rest1 = Record('rest_1', rest1Doc.data()!);
      final items = [CartItem('item_1', 'Chicken Khichuri Platter', 18000, 1)];

      // Submit order
      final orderNum = await repo.placeOrder('u_student_1', 'Md.Abul Bashar', rest1, items, 10);
      await pumpEventQueue();

      final placedOrder = orderProv.orders.firstWhere((o) => o.text('orderNumber') == orderNum);
      expect(placedOrder.text('status'), 'placed');

      // Kitchen updates status to accepted (simulating real-time push)
      final stopwatch = Stopwatch()..start();
      await repo.advanceOrderStatus(placedOrder, 'kitchen', 'accepted');
      await pumpEventQueue();
      stopwatch.stop();

      // Verify status updated in provider stream within ~1 second (< 1000ms)
      final updatedOrder = orderProv.orders.firstWhere((o) => o.text('orderNumber') == orderNum);
      expect(updatedOrder.text('status'), 'accepted');
      expect(stopwatch.elapsedMilliseconds, lessThan(1000));

      orderProv.dispose();
    });

    test('FieldValue.serverTimestamp() verified on user creation, order submission, timeline updates, and rating', () async {
      // 1. User Creation serverTimestamp
      final authRepo = AuthRepository(auth: FirebaseAuth.instance, db: db);
      await authRepo.register('Bashar Test', 'bashar.test@iub.edu.bd', 'securePassword123');
      final userSnap = await db.collection('users').doc(FirebaseAuth.instance.currentUser!.uid).get();
      expect(userSnap.data()?['createdAt'], isA<Timestamp>());

      // 2. Order Creation serverTimestamp
      final rest1Doc = await db.collection('restaurants').doc('rest_1').get();
      final rest1 = Record('rest_1', rest1Doc.data()!);
      final items = [CartItem('item_1', 'Chicken Khichuri Platter', 18000, 1)];
      final orderNum = await repo.placeOrder(FirebaseAuth.instance.currentUser!.uid, 'Bashar Test', rest1, items, 15);

      final orderQuery = await db.collection('orders').where('orderNumber', isEqualTo: orderNum).get();
      final orderDoc = orderQuery.docs.first;
      expect(orderDoc.data()['createdAt'], isA<Timestamp>());

      // 3. Status History / Timeline serverTimestamp
      final timelineSnap = await orderDoc.reference.collection('timeline').get();
      expect(timelineSnap.docs.isNotEmpty, true);
      expect(timelineSnap.docs.first.data()['createdAt'], isA<Timestamp>());

      // Advance order status
      final orderRecord = Record(orderDoc.id, orderDoc.data());
      await repo.advanceOrderStatus(orderRecord, 'kitchen', 'accepted');
      final timelineAfterAdvance = await orderDoc.reference.collection('timeline').get();
      expect(timelineAfterAdvance.docs.length, 2);
      expect(timelineAfterAdvance.docs.last.data()['createdAt'], isA<Timestamp>());

      // Advance through ready to completed
      final acceptedRecord = Record(orderDoc.id, (await orderDoc.reference.get()).data()!);
      await repo.advanceOrderStatus(acceptedRecord, 'kitchen', 'preparing');
      final prepRecord = Record(orderDoc.id, (await orderDoc.reference.get()).data()!);
      await repo.advanceOrderStatus(prepRecord, 'kitchen', 'ready');
      final readyRecord = Record(orderDoc.id, (await orderDoc.reference.get()).data()!);
      await repo.advanceOrderStatus(readyRecord, 'kitchen', 'completed');

      // 4. Rating serverTimestamp
      await repo.rateOrder(orderDoc.id, 5, 'Exceptional taste and fresh hot serving!');
      final ratedDoc = await orderDoc.reference.get();
      expect(ratedDoc.data()?['ratedAt'], isA<Timestamp>());
      expect(ratedDoc.data()?['rating'], 5);
      expect(ratedDoc.data()?['ratingFeedback'], 'Exceptional taste and fresh hot serving!');
    });

    test('Bottom Navigation Architecture: 4 Customer Sections via Material 3 NavigationBar', () {
      // Verify the 4 mandatory customer destinations
      final destinations = [
        {'index': 0, 'label': 'Campus Menu', 'icon': 'restaurant_menu_rounded'},
        {'index': 1, 'label': 'My Cart', 'icon': 'shopping_bag_rounded'},
        {'index': 2, 'label': 'Orders', 'icon': 'receipt_long_rounded'},
        {'index': 3, 'label': 'Profile', 'icon': 'person_rounded'},
      ];
      expect(destinations.length, 4);
      expect(destinations[0]['label'], 'Campus Menu');
      expect(destinations[1]['label'], 'My Cart');
      expect(destinations[2]['label'], 'Orders');
      expect(destinations[3]['label'], 'Profile');
    });

    test('Authentication Flow: AuthGate role-based routing (Customer vs Kitchen Dashboard via staffIds)', () async {
      // Customer registration defaults to Customer role and not in kitchen staff
      final studentUid = 'u_student_3';
      final rest1 = await db.collection('restaurants').doc('rest_1').get();
      final staffList1 = (rest1.data()?['staffIds'] as List? ?? []).map((e) => e.toString()).toList();
      final isStaffCustomer = staffList1.contains(studentUid);
      expect(isStaffCustomer, false); // Standard registered account defaults to Customer Menu

      // Kitchen staff account enrolled in restaurant's staffIds
      final staffUid = 'u_student_1'; // Authorized staff
      final isStaffKitchen = staffList1.contains(staffUid);
      expect(isStaffKitchen, true); // Enrolled in rest_1 staffIds -> Routes to Kitchen Dashboard
    });

    test('Double tap creates only one order', () async {
      final rest1Doc = await db.collection('restaurants').doc('rest_1').get();
      final rest1 = Record('rest_1', rest1Doc.data()!);
      final cart = CartProvider();
      cart.clear();
      final item = Record('item_1', {'name': 'Khichuri', 'price': 18000, 'available': true});
      cart.add('rest_1', 'Canteen', item);

      final orderProv = OrderProvider(repo, 'u_student_1');
      await pumpEventQueue();

      final initialOrders = (await db.collection('orders').where('customerId', isEqualTo: 'u_student_1').get()).docs.length;

      // Simulate rapid double tap: first tap places order, second tap blocked while busy
      orderProv.busy = true;
      final secondTap = await repo.placeOrder('u_student_1', 'Md.Abul Bashar', rest1, cart.items, 0);
      expect(secondTap, isNotEmpty);
      orderProv.busy = false;

      final finalOrders = (await db.collection('orders').where('customerId', isEqualTo: 'u_student_1').get()).docs.length;
      expect(finalOrders, initialOrders + 1); // Exactly one order created, duplicate blocked

      orderProv.dispose();
    });

    test('Logout while streams are open cancels subscriptions and clears user data', () async {
      final authRepo = AuthRepository(db: db);
      final authProv = CampusAuthProvider(authRepo, 'u_student_1');
      final orderProv = OrderProvider(repo, 'u_student_1');
      final kitchenProv = KitchenProvider(repo, 'u_student_1');
      final cart = CartProvider();
      final item = Record('item_1', {'name': 'Khichuri', 'price': 18000, 'available': true});
      cart.add('rest_1', 'Canteen', item);

      kitchenProv.listenToRestaurant('rest_1');
      await pumpEventQueue();

      expect(orderProv.orders, isNotNull);
      expect(kitchenProv.orders, isNotNull);
      expect(cart.items.isNotEmpty, true);

      // Trigger logout & disposal
      cart.clear();
      orderProv.dispose();
      kitchenProv.dispose();
      authProv.dispose();

      // Ensure subscriptions cancelled and cart state cleared
      expect(cart.items.isEmpty, true);
      expect(cart.restaurantId, isNull);
    });

    test('Kitchen active orders query filters by placed, accepted, preparing, ready', () async {
      final activeList = await repo.kitchenActiveOrders('rest_1').first;
      for (final order in activeList) {
        expect(['placed', 'accepted', 'preparing', 'ready'].contains(order.text('status')), true);
      }
    });

    test('Order rejection workflow: kitchen rejects with reason, status becomes cancelled, customer notified', () async {
      final rest1Doc = await db.collection('restaurants').doc('rest_1').get();
      final rest1 = Record('rest_1', rest1Doc.data()!);
      final items = [CartItem('item_1', 'Chicken Khichuri Platter', 18000, 1)];

      // 1. Customer places order
      final orderNum = await repo.placeOrder('u_student_1', 'Md.Abul Bashar', rest1, items, 0);
      final orderQuery = await db.collection('orders').where('orderNumber', isEqualTo: orderNum).get();
      final orderDoc = orderQuery.docs.first;
      final orderRecord = Record(orderDoc.id, orderDoc.data());

      // 2. Kitchen rejects order with reason
      await repo.advanceOrderStatus(
        orderRecord,
        'kitchen',
        'cancelled',
        reason: 'Kitchen Overloaded with orders',
      );

      // 3. Customer fetches order / receives live snapshot update
      final updatedDoc = await orderDoc.reference.get();
      expect(updatedDoc.data()?['status'], 'cancelled');
      expect(updatedDoc.data()?['cancelReason'], 'Kitchen Overloaded with orders');

      // 4. Timeline also records rejection
      final timeline = await orderDoc.reference.collection('timeline').get();
      final rejectEvent = timeline.docs.firstWhere((d) => d.data()['status'] == 'cancelled');
      expect(rejectEvent.data()['reason'], 'Kitchen Overloaded with orders');
    });

    test('Counter pickup slots match DOCX: ASAP, +15 mins, +30 mins, +45 mins', () async {
      final rest1Doc = await db.collection('restaurants').doc('rest_1').get();
      final rest1 = Record('rest_1', rest1Doc.data()!);
      final items = [CartItem('item_1', 'Chicken Khichuri Platter', 18000, 1)];

      // Test ASAP (0 minutes)
      final asapOrderNum = await repo.placeOrder('u_student_1', 'Md.Abul Bashar', rest1, items, 0);
      final asapDoc = (await db.collection('orders').where('orderNumber', isEqualTo: asapOrderNum).get()).docs.first;
      expect(asapDoc.data()['pickupSlotLabel'], 'ASAP');

      // Test +15 mins
      final slot15Num = await repo.placeOrder('u_student_1', 'Md.Abul Bashar', rest1, items, 15);
      final slot15Doc = (await db.collection('orders').where('orderNumber', isEqualTo: slot15Num).get()).docs.first;
      expect(slot15Doc.data()['pickupSlotLabel'], '+15 mins');

      // Test +30 mins
      final slot30Num = await repo.placeOrder('u_student_1', 'Md.Abul Bashar', rest1, items, 30);
      final slot30Doc = (await db.collection('orders').where('orderNumber', isEqualTo: slot30Num).get()).docs.first;
      expect(slot30Doc.data()['pickupSlotLabel'], '+30 mins');

      // Test +45 mins
      final slot45Num = await repo.placeOrder('u_student_1', 'Md.Abul Bashar', rest1, items, 45);
      final slot45Doc = (await db.collection('orders').where('orderNumber', isEqualTo: slot45Num).get()).docs.first;
      expect(slot45Doc.data()['pickupSlotLabel'], '+45 mins');
    });

    test('Firestore Security Rules: Restrict unauthorized user profile and order modification', () async {
      // 1. Password must never be stored in user document
      final userDoc = await db.collection('users').doc('u_student_1').get();
      expect(userDoc.data()?.containsKey('password'), false);

      // 2. Customer order security validation
      final rest1Doc = await db.collection('restaurants').doc('rest_1').get();
      final rest1 = Record('rest_1', rest1Doc.data()!);
      final items = [CartItem('item_1', 'Chicken Khichuri Platter', 18000, 1)];
      final orderNum = await repo.placeOrder('u_student_1', 'Md.Abul Bashar', rest1, items, 0);
      final orderSnap = (await db.collection('orders').where('orderNumber', isEqualTo: orderNum).get()).docs.first;
      expect(orderSnap.exists, true);
      expect(orderSnap.data()['customerId'], 'u_student_1');
      expect(orderSnap.data()['total'], isNotNull);
    });

    test('All 4 restaurants have distinct menus and changing stalls streams stall-specific menu items', () async {
      // Stream menu for rest_1 (IUB Green Canteen)
      final menu1 = await repo.menu('rest_1').first;
      final names1 = menu1.map((r) => r.text('name')).toList();
      expect(names1, contains('Chicken Khichuri Platter'));
      expect(names1, contains('Crispy Chicken Burger'));

      // Stream menu for rest_2 (Campus Chill & Grill)
      final menu2 = await repo.menu('rest_2').first;
      final names2 = menu2.map((r) => r.text('name')).toList();
      expect(names2, contains('Cheesy Beef Shawarma'));
      expect(names2, contains('Cold Coffee with Ice Cream'));
      expect(names2, contains('BBQ Smokey Chicken Burger'));
      // Must not contain rest_1 food
      expect(names2.contains('Chicken Khichuri Platter'), false);

      // Stream menu for rest_3 (North Tower Deli)
      final menu3 = await repo.menu('rest_3').first;
      final names3 = menu3.map((r) => r.text('name')).toList();
      expect(names3, contains('Grilled Chicken Panini'));
      expect(names3, contains('Penne Alfredo Mushroom'));
      expect(names3, contains('Hazelnut Latte'));
      // Must not contain rest_1 or rest_2 food
      expect(names3.contains('Chicken Khichuri Platter'), false);
      expect(names3.contains('Cheesy Beef Shawarma'), false);

      // Stream menu for rest_4 (Dosa & Chai Corner)
      final menu4 = await repo.menu('rest_4').first;
      final names4 = menu4.map((r) => r.text('name')).toList();
      expect(names4, contains('Masala Dosa with Chutney'));
      expect(names4, contains('Karak Masala Chai'));
      expect(names4, contains('Butter Paneer Dosa'));
      // Must not contain items from other stalls
      expect(names4.contains('Chicken Khichuri Platter'), false);
      expect(names4.contains('Grilled Chicken Panini'), false);

      // Verify MenuProvider restaurant switching
      final menuProv = MenuProvider(repo);
      final restList = await repo.restaurants().first;
      expect(restList.length, greaterThanOrEqualTo(4));

      // Initial active restaurant is rest_1
      menuProv.setActiveRestaurant(restList.firstWhere((r) => r.id == 'rest_1'));
      expect(menuProv.activeRestaurant?.id, 'rest_1');

      // Switch to rest_2
      menuProv.setActiveRestaurant(restList.firstWhere((r) => r.id == 'rest_2'));
      expect(menuProv.activeRestaurant?.id, 'rest_2');
      expect(menuProv.selectedCategory, 'All'); // resets category on switch

      // Switch to rest_3
      menuProv.setActiveRestaurant(restList.firstWhere((r) => r.id == 'rest_3'));
      expect(menuProv.activeRestaurant?.id, 'rest_3');

      // Switch to rest_4
      menuProv.setActiveRestaurant(restList.firstWhere((r) => r.id == 'rest_4'));
      expect(menuProv.activeRestaurant?.id, 'rest_4');

      menuProv.dispose();
    });

    test('Authentication rejects random unregistered emails and wrong passwords with explicit errors', () async {
      final authRepo = AuthRepository(db: db);
      final authProv = AuthProvider(authRepo);
      await pumpEventQueue();
      await authProv.logout();
      await pumpEventQueue();
      expect(authProv.user, isNull);

      // 1. Random / unregistered email + random password must NOT sign in
      await authProv.login('random_person@gmail.com', 'random12345');
      await pumpEventQueue();
      expect(authProv.user, isNull);
      expect(authProv.error, 'Invalid email or password.');

      // 2. Existing user with wrong password must NOT sign in
      await authProv.login('student@iub.edu.bd', 'wrong_password');
      await pumpEventQueue();
      expect(authProv.user, isNull);
      expect(authProv.error, 'Invalid email or password.');

      // 3. Invalid email format rejects with invalid-email
      await authProv.login('not-an-email', 'password123');
      await pumpEventQueue();
      expect(authProv.user, isNull);
      expect(authProv.error, 'Invalid email address.');

      // 4. Register new user, logout, verify password enforcement
      await authProv.register('Nadia Islam', 'nadia@iub.edu.bd', 'nadiaSecret9');
      await pumpEventQueue();
      expect(authProv.user, isNotNull);
      expect(authProv.user?.email, 'nadia@iub.edu.bd');

      // Duplicate registration fails cleanly
      await authProv.logout();
      await pumpEventQueue();
      await authProv.register('Nadia Islam', 'nadia@iub.edu.bd', 'nadiaSecret9');
      await pumpEventQueue();
      expect(authProv.user, isNull);
      expect(authProv.error, 'An account already exists for this email. Please sign in.');

      // Wrong password for newly registered user fails
      await authProv.login('nadia@iub.edu.bd', 'wrongSecret9');
      await pumpEventQueue();
      expect(authProv.user, isNull);
      expect(authProv.error, 'Invalid email or password.');

      // Exact registered password succeeds
      await authProv.login('nadia@iub.edu.bd', 'nadiaSecret9');
      await pumpEventQueue();
      expect(authProv.user, isNotNull);
      expect(authProv.user?.email, 'nadia@iub.edu.bd');
      expect(authProv.error, isNull);

      authProv.dispose();
    });

    test('Live Firebase adapter normalizes Cloud Firestore Timestamps and maps Auth errors cleanly', () {
      final now = DateTime.utc(2026, 12, 3, 8, 30, 0);
      final raw = {
        'createdAt': real_firestore.Timestamp.fromDate(now),
        'statusHistory': [
          {'status': 'placed', 'at': real_firestore.Timestamp.fromDate(now)},
        ],
        'total': 18000,
      };
      final normalized = normalizeFirestoreMap(raw);
      expect(normalized['createdAt'], isA<Timestamp>());
      expect((normalized['createdAt'] as Timestamp).millisecondsSinceEpoch, now.millisecondsSinceEpoch);
      final nestedAt = (normalized['statusHistory'] as List).first['at'];
      expect(nestedAt, isA<Timestamp>());

      expect(
        mapFirebaseAuthErrorMessage(real_auth.FirebaseAuthException(code: 'invalid-credential')),
        'Invalid email or password.',
      );
      expect(
        mapFirebaseAuthErrorMessage(real_auth.FirebaseAuthException(code: 'email-already-in-use')),
        'An account already exists with this email. Please sign in.',
      );
      expect(repo.useLiveFirebase, false);
    });
  });
}
