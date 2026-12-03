import 'dart:async';
import 'dart:math';

/// Local replacement for Firebase Timestamp
class Timestamp implements Comparable<Timestamp> {
  final int seconds;
  final int nanoseconds;

  const Timestamp(this.seconds, this.nanoseconds);

  factory Timestamp.now() {
    final now = DateTime.now();
    return Timestamp.fromDate(now);
  }

  factory Timestamp.fromDate(DateTime date) {
    final s = date.millisecondsSinceEpoch ~/ 1000;
    final ns = (date.microsecondsSinceEpoch % 1000000) * 1000;
    return Timestamp(s, ns);
  }

  factory Timestamp.fromMillisecondsSinceEpoch(int ms) {
    return Timestamp(ms ~/ 1000, (ms % 1000) * 1000000);
  }

  DateTime toDate() => DateTime.fromMillisecondsSinceEpoch(
    seconds * 1000 + (nanoseconds ~/ 1000000),
    isUtc: true,
  ).toLocal();

  int get millisecondsSinceEpoch => seconds * 1000 + (nanoseconds ~/ 1000000);

  @override
  int compareTo(Timestamp other) {
    if (seconds != other.seconds) return seconds.compareTo(other.seconds);
    return nanoseconds.compareTo(other.nanoseconds);
  }

  bool isBefore(Timestamp other) => compareTo(other) < 0;
  bool isAfter(Timestamp other) => compareTo(other) > 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Timestamp &&
          runtimeType == other.runtimeType &&
          seconds == other.seconds &&
          nanoseconds == other.nanoseconds;

  @override
  int get hashCode => seconds.hashCode ^ nanoseconds.hashCode;

  @override
  String toString() => 'Timestamp(seconds=$seconds, nanoseconds=$nanoseconds)';
}

/// Local replacement for FieldValue
abstract class FieldValue {
  static FieldValue serverTimestamp() => _ServerTimestampValue();
  static FieldValue arrayUnion(List<dynamic> elements) => _ArrayUnionValue(elements);
  static FieldValue increment(num value) => _IncrementValue(value);
  static FieldValue arrayRemove(List<dynamic> elements) => _ArrayRemoveValue(elements);
  static FieldValue delete() => _DeleteFieldValue();
}

class _ServerTimestampValue extends FieldValue {}

class _ArrayUnionValue extends FieldValue {
  final List<dynamic> elements;
  _ArrayUnionValue(this.elements);
}

class _ArrayRemoveValue extends FieldValue {
  final List<dynamic> elements;
  _ArrayRemoveValue(this.elements);
}

class _DeleteFieldValue extends FieldValue {}

class _IncrementValue extends FieldValue {
  final num value;
  _IncrementValue(this.value);
}

class FieldPath {
  final String field;
  const FieldPath(this.field);
  static const FieldPath documentId = FieldPath('__id__');
}

/// User & Auth representations
class User {
  final String uid;
  final String? email;
  final String? displayName;

  const User({required this.uid, this.email, this.displayName});
}

class UserCredential {
  final User? user;
  const UserCredential({this.user});
}

class FirebaseException implements Exception {
  final String plugin;
  final String code;
  final String? message;
  FirebaseException({required this.plugin, required this.code, this.message});
  @override
  String toString() => 'FirebaseException($code: $message)';
}

class FirebaseAuthException extends FirebaseException {
  FirebaseAuthException({required super.code, super.message})
      : super(plugin: 'auth');
}

class FirebaseOptions {
  const FirebaseOptions();
}

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => const FirebaseOptions();
}

class Firebase {
  static Future<void> initializeApp({FirebaseOptions? options}) async {}
}

class SetOptions {
  final bool merge;
  const SetOptions({this.merge = false});
}

class DocumentReference<T> {
  final FirebaseFirestore firestore;
  final String path;
  final String id;

  DocumentReference(this.firestore, this.path)
      : id = path.contains('/') ? path.split('/').last : path;

  CollectionReference collection(String subpath) {
    return firestore.collection('$path/$subpath');
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> get() async {
    return firestore._getDocumentSnapshot(path);
  }

  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async {
    firestore._setDocument(path, data, merge: options?.merge ?? false);
  }

  Future<void> update(Map<String, dynamic> data) async {
    firestore._updateDocument(path, data);
  }

  Future<void> delete() async {
    firestore._deleteDocument(path);
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> snapshots() {
    return firestore._documentSnapshots(path);
  }
}

class DocumentSnapshot<T extends Object?> {
  final String id;
  final String path;
  final DocumentReference reference;
  final Map<String, dynamic>? _data;

  DocumentSnapshot(this.reference, this._data)
      : id = reference.id,
        path = reference.path;

  bool get exists => _data != null;

  Map<String, dynamic>? data() => _data == null ? null : Map<String, dynamic>.from(_data);

  dynamic operator [](String key) => _data?[key];
}

class QueryDocumentSnapshot<T extends Object?> extends DocumentSnapshot<T> {
  QueryDocumentSnapshot(super.reference, super.data);

  @override
  Map<String, dynamic> data() => Map<String, dynamic>.from(_data!);
}

class QuerySnapshot<T extends Object?> {
  final List<QueryDocumentSnapshot<T>> docs;
  QuerySnapshot(this.docs);
  int get size => docs.length;
}

class _OrderClause {
  final String field;
  final bool descending;
  _OrderClause(this.field, this.descending);
}

class Query {
  final FirebaseFirestore firestore;
  final String path;
  final List<bool Function(Map<String, dynamic> data, String id)> _filters;
  final List<_OrderClause> _orders;
  final int? _limit;
  final DocumentSnapshot? _startAfter;
  final bool isCollectionGroup;

  Query(this.firestore, this.path, [
    this._filters = const [],
    this._orders = const [],
    this._limit,
    this._startAfter,
    this.isCollectionGroup = false,
  ]);

  Query where(Object field, {Object? isEqualTo, Object? arrayContains, List<Object?>? whereIn}) {
    final newFilters = List<bool Function(Map<String, dynamic>, String)>.from(_filters);
    if (isEqualTo != null) {
      newFilters.add((data, id) {
        if (field == FieldPath.documentId ||
            (field is FieldPath && field.field == '__id__')) {
          return id == isEqualTo;
        }
        return data[field.toString()] == isEqualTo;
      });
    }
    if (arrayContains != null) {
      newFilters.add((data, id) {
        final list = data[field.toString()];
        if (list is List) {
          return list.contains(arrayContains);
        }
        return false;
      });
    }
    if (whereIn != null) {
      newFilters.add((data, id) {
        final val = data[field.toString()];
        return whereIn.contains(val);
      });
    }
    return Query(firestore, path, newFilters, _orders, _limit, _startAfter, isCollectionGroup);
  }

  Query orderBy(Object field, {bool descending = false}) {
    final fieldName = (field is FieldPath && field.field == '__id__') ? '__id__' : field.toString();
    final newOrders = List<_OrderClause>.from(_orders)
      ..add(_OrderClause(fieldName, descending));
    return Query(firestore, path, _filters, newOrders, _limit, _startAfter, isCollectionGroup);
  }

  Query limit(int limit) {
    return Query(firestore, path, _filters, _orders, limit, _startAfter, isCollectionGroup);
  }

  Query startAfterDocument(DocumentSnapshot doc) {
    return Query(firestore, path, _filters, _orders, _limit, doc, isCollectionGroup);
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots() {
    return firestore._querySnapshots(this);
  }

  Future<QuerySnapshot<Map<String, dynamic>>> get() async {
    return firestore._executeQuery(this);
  }
}

class CollectionReference extends Query {
  CollectionReference(super.firestore, super.path);

  DocumentReference doc([String? id]) {
    final docId = (id == null || id.isEmpty) ? _generateId() : id;
    return DocumentReference(firestore, '$path/$docId');
  }

  Future<DocumentReference> add(Map<String, dynamic> data) async {
    final ref = doc();
    await ref.set(data);
    return ref;
  }
}

class WriteBatch {
  final FirebaseFirestore firestore;
  final List<void Function()> _ops = [];

  WriteBatch(this.firestore);

  void set(DocumentReference ref, Map<String, dynamic> data) {
    _ops.add(() => firestore._setDocument(ref.path, data));
  }

  void update(DocumentReference ref, Map<String, dynamic> data) {
    _ops.add(() => firestore._updateDocument(ref.path, data));
  }

  void delete(DocumentReference ref) {
    _ops.add(() => firestore._deleteDocument(ref.path));
  }

  Future<void> commit() async {
    for (final op in _ops) {
      op();
    }
  }
}

class Transaction {
  final FirebaseFirestore firestore;
  final Map<String, Map<String, dynamic>> _staging = {};
  final Set<String> _deletes = {};

  Transaction(this.firestore);

  Future<DocumentSnapshot<Map<String, dynamic>>> get(DocumentReference ref) async {
    if (_deletes.contains(ref.path)) {
      return DocumentSnapshot(ref, null);
    }
    if (_staging.containsKey(ref.path)) {
      return DocumentSnapshot(ref, _staging[ref.path]);
    }
    return firestore._getDocumentSnapshot(ref.path);
  }

  void set(DocumentReference ref, Map<String, dynamic> data) {
    _deletes.remove(ref.path);
    final map = _cloneMap(data);
    _resolveFieldValues(map, _staging[ref.path] ?? firestore._getRawDoc(ref.path));
    _staging[ref.path] = map;
  }

  void update(DocumentReference ref, Map<String, dynamic> data) {
    _deletes.remove(ref.path);
    final current = Map<String, dynamic>.from(
        _staging[ref.path] ?? firestore._getRawDoc(ref.path) ?? {});
    _applyUpdateMap(current, data);
    _staging[ref.path] = current;
  }

  void delete(DocumentReference ref) {
    _staging.remove(ref.path);
    _deletes.add(ref.path);
  }

  void _commit() {
    for (final entry in _staging.entries) {
      firestore._setRawDoc(entry.key, entry.value);
    }
    for (final path in _deletes) {
      firestore._deleteRawDoc(path);
    }
    for (final path in {..._staging.keys, ..._deletes}) {
      firestore._notifyChanged(path);
    }
  }
}

/// Reactive In-Memory / Local Firestore Engine
class FirebaseFirestore {
  static final FirebaseFirestore instance = FirebaseFirestore._();

  final Map<String, Map<String, dynamic>> _docs = {};
  final StreamController<String> _changeNotifier = StreamController<String>.broadcast();

  FirebaseFirestore._() {
    _seedDefaultData();
  }

  void resetData() {
    _docs.clear();
    _seedDefaultData();
    FirebaseAuth.instance._resetSeedCredentials();
    _notifyChanged('*');
  }

  Query collectionGroup(String collectionId) {
    final cleanId = collectionId.replaceAll(RegExp(r'^/|/$'), '');
    return Query(this, cleanId, const [], const [], null, null, true);
  }

  CollectionReference collection(String path) {
    final cleanPath = path.replaceAll(RegExp(r'^/|/$'), '');
    return CollectionReference(this, cleanPath);
  }

  DocumentReference doc([String? path]) {
    final cleanPath = (path == null || path.isEmpty) ? _generateId() : path.replaceAll(RegExp(r'^/|/$'), '');
    return DocumentReference(this, cleanPath);
  }

  WriteBatch batch() => WriteBatch(this);

  Future<T> runTransaction<T>(Future<T> Function(Transaction tx) action) async {
    final tx = Transaction(this);
    final result = await action(tx);
    tx._commit();
    return result;
  }

  DocumentSnapshot<Map<String, dynamic>> _getDocumentSnapshot(String path) {
    final raw = _docs[path];
    final ref = DocumentReference(this, path);
    return DocumentSnapshot(ref, raw == null ? null : _cloneMap(raw));
  }

  Map<String, dynamic>? _getRawDoc(String path) => _docs[path];

  void _setRawDoc(String path, Map<String, dynamic> data) {
    _docs[path] = _cloneMap(data);
  }

  void _deleteRawDoc(String path) {
    _docs.remove(path);
  }

  void _setDocument(String path, Map<String, dynamic> data, {bool merge = false}) {
    final existing = _docs[path];
    final map = merge && existing != null ? _cloneMap(existing) : <String, dynamic>{};
    if (merge) {
      _applyUpdateMap(map, data);
    } else {
      map.addAll(_cloneMap(data));
      _resolveFieldValues(map, existing);
    }
    _docs[path] = map;
    _notifyChanged(path);
  }

  void _updateDocument(String path, Map<String, dynamic> data) {
    final existing = _docs[path];
    if (existing == null) {
      throw FirebaseException(plugin: 'cloud_firestore', code: 'not-found', message: 'Document does not exist.');
    }
    final map = _cloneMap(existing);
    _applyUpdateMap(map, data);
    _docs[path] = map;
    _notifyChanged(path);
  }

  void _deleteDocument(String path) {
    if (_docs.containsKey(path)) {
      _docs.remove(path);
      _notifyChanged(path);
    }
  }

  void _notifyChanged(String path) {
    _changeNotifier.add(path);
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> _documentSnapshots(String path) {
    late StreamController<DocumentSnapshot<Map<String, dynamic>>> controller;
    StreamSubscription? sub;

    controller = StreamController<DocumentSnapshot<Map<String, dynamic>>>.broadcast(
      onListen: () {
        controller.add(_getDocumentSnapshot(path));
        sub = _changeNotifier.stream.listen((changedPath) {
          if (changedPath == '*' || changedPath == path) {
            controller.add(_getDocumentSnapshot(path));
          }
        });
      },
      onCancel: () => sub?.cancel(),
    );
    return controller.stream;
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> _querySnapshots(Query query) {
    late StreamController<QuerySnapshot<Map<String, dynamic>>> controller;
    StreamSubscription? sub;

    controller = StreamController<QuerySnapshot<Map<String, dynamic>>>.broadcast(
      onListen: () {
        controller.add(_executeQuery(query));
        sub = _changeNotifier.stream.listen((changedPath) {
          if (changedPath == '*' ||
              (query.isCollectionGroup && changedPath.contains('/${query.path}/')) ||
              (!query.isCollectionGroup && _belongsToCollection(changedPath, query.path))) {
            controller.add(_executeQuery(query));
          }
        });
      },
      onCancel: () => sub?.cancel(),
    );
    return controller.stream;
  }

  QuerySnapshot<Map<String, dynamic>> _executeQuery(Query query) {
    final list = <QueryDocumentSnapshot<Map<String, dynamic>>>[];

    for (final entry in _docs.entries) {
      final matches = query.isCollectionGroup
          ? _belongsToCollectionGroup(entry.key, query.path)
          : _belongsToCollection(entry.key, query.path);
      if (matches) {
        final id = entry.key.split('/').last;
        final data = _cloneMap(entry.value);

        var matches = true;
        for (final filter in query._filters) {
          if (!filter(data, id)) {
            matches = false;
            break;
          }
        }
        if (matches) {
          list.add(QueryDocumentSnapshot(DocumentReference(this, entry.key), data));
        }
      }
    }

    if (query._orders.isNotEmpty) {
      list.sort((a, b) {
        for (final order in query._orders) {
          final field = order.field;
          final dynamic valA = field == '__id__' ? a.id : a._data?[field];
          final dynamic valB = field == '__id__' ? b.id : b._data?[field];

          final cmp = _compareValues(valA, valB);
          if (cmp != 0) {
            return order.descending ? -cmp : cmp;
          }
        }
        return 0;
      });
    }

    var resultList = list;
    final startDoc = query._startAfter;
    if (startDoc != null) {
      final index = resultList.indexWhere((doc) => doc.id == startDoc.id);
      if (index >= 0 && index + 1 < resultList.length) {
        resultList = resultList.sublist(index + 1);
      } else if (index >= 0) {
        resultList = [];
      }
    }

    final limit = query._limit;
    if (limit != null && resultList.length > limit) {
      resultList = resultList.sublist(0, limit);
    }

    return QuerySnapshot(resultList);
  }

  Map<String, dynamic>? _findUserByEmail(String email) {
    for (final entry in _docs.entries) {
      if (_belongsToCollection(entry.key, 'users')) {
        final data = entry.value;
        if ((data['email']?.toString().toLowerCase()) == email.toLowerCase()) {
          return {'uid': entry.key.split('/').last, ...data};
        }
      }
    }
    return null;
  }

  void _seedDefaultData() {
    final now = DateTime.now();

    // Default users
    final users = [
      {'uid': 'u_student_1', 'name': 'Md.Abul Bashar', 'email': 'student@iub.edu.bd'},
      {'uid': 'u_student_2', 'name': 'Fatima Zahra', 'email': 'fatima@iub.edu.bd'},
      {'uid': 'u_student_3', 'name': 'Sakib Ahmed', 'email': 'sakib@iub.edu.bd'},
      {'uid': 'u_student_4', 'name': 'Anika Tabassum', 'email': 'anika@iub.edu.bd'},
      {'uid': 'u_staff_1', 'name': 'Kitchen Staff', 'email': 'chef@iub.edu.bd'},
      {'uid': 'u_admin_1', 'name': 'Campus Admin', 'email': 'admin@iub.edu.bd'},
      {'uid': 'u_tutor_1', 'name': 'Dr. Tanvir Rahman', 'email': 'tutor@iub.edu.bd'},
    ];

    for (final u in users) {
      _docs['users/${u['uid']}'] = {
        'name': u['name'],
        'nameLower': (u['name'] ?? '').toLowerCase(),
        'email': (u['email'] ?? '').toLowerCase(),
        'createdAt': Timestamp.now(),
      };
    }

    // Admins
    _docs['admins/u_admin_1'] = {'grantedAt': Timestamp.now()};

    // P05: CampusBite Seed
    final todayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    _docs['restaurants/rest_1'] = {
      'name': 'IUB Green Canteen',
      'description': 'Student cafeteria, fresh hot meals and daily specials',
      'isOpen': true,
      'staffIds': ['u_student_1', 'u_staff_1'],
      'counterDate': todayKey,
      'orderCounter': 2,
    };
    _docs['restaurants/rest_1/menuItems/item_1'] = {
      'name': 'Chicken Khichuri Platter',
      'description': 'Moong dal khichuri with spiced roast chicken and boiled egg',
      'category': 'Main Meals',
      'price': 18000,
      'isVeg': false,
      'available': true,
    };
    _docs['restaurants/rest_1/menuItems/item_2'] = {
      'name': 'Crispy Chicken Burger',
      'description': 'Crispy chicken patty, lettuce, cheese and special sauce',
      'category': 'Burgers',
      'price': 15000,
      'isVeg': false,
      'available': true,
    };
    _docs['restaurants/rest_1/menuItems/item_3'] = {
      'name': 'Egg Fried Rice Bowl',
      'description': 'Wok tossed fried rice with vegetables and scrambled egg',
      'category': 'Main Meals',
      'price': 12000,
      'isVeg': false,
      'available': true,
    };
    _docs['restaurants/rest_1/menuItems/item_4'] = {
      'name': 'Chilled Lemon Mint Tea',
      'description': 'Refreshing cold brewed tea with fresh mint and lime',
      'category': 'Beverages',
      'price': 5000,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_1/menuItems/item_5'] = {
      'name': 'Singara & Somosa Combo',
      'description': 'Crispy golden pastries stuffed with spiced potatoes and peas',
      'category': 'Snacks',
      'price': 4000,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_1/menuItems/item_6'] = {
      'name': 'Honey Glazed Donut',
      'description': 'Freshly fried ring donut with sweet honey glaze',
      'category': 'Bakery',
      'price': 7000,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_1/menuItems/item_7'] = {
      'name': 'Vegetable Pulao & Dal',
      'description': 'Fragrant basmati pulao served with spiced yellow moong dal',
      'category': 'Main Meals',
      'price': 10000,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_1/menuItems/item_8'] = {
      'name': 'Veggie Cheese Burger',
      'description': 'Crispy garden vegetable patty with melted cheddar and lettuce',
      'category': 'Burgers',
      'price': 12000,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_1/menuItems/item_9'] = {
      'name': 'Chicken Roll Paratha',
      'description': 'Flaky paratha stuffed with spiced roasted chicken and onions',
      'category': 'Snacks',
      'price': 9000,
      'isVeg': false,
      'available': true,
    };

    _docs['restaurants/rest_2'] = {
      'name': 'Campus Chill & Grill',
      'description': 'Grilled shawarmas, sandwiches and beverages',
      'isOpen': true,
      'staffIds': ['u_staff_1'],
      'counterDate': todayKey,
      'orderCounter': 1,
    };
    _docs['restaurants/rest_2/menuItems/item_21'] = {
      'name': 'Cheesy Beef Shawarma',
      'description': 'Grilled spiced beef wrapped in pita with mozzarella',
      'category': 'Main Meals',
      'price': 20000,
      'isVeg': false,
      'available': true,
    };
    _docs['restaurants/rest_2/menuItems/item_22'] = {
      'name': 'Cold Coffee with Ice Cream',
      'description': 'Thick blended iced espresso with vanilla scoop',
      'category': 'Beverages',
      'price': 11000,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_2/menuItems/item_23'] = {
      'name': 'BBQ Smokey Chicken Burger',
      'description': 'Flame grilled BBQ chicken breast with caramelized onions',
      'category': 'Burgers',
      'price': 19000,
      'isVeg': false,
      'available': true,
    };
    _docs['restaurants/rest_2/menuItems/item_24'] = {
      'name': 'Peri Peri Loaded Fries',
      'description': 'Golden fries topped with peri-peri seasoning and cheese sauce',
      'category': 'Snacks',
      'price': 13000,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_2/menuItems/item_25'] = {
      'name': 'Chocolate Fudge Brownie',
      'description': 'Warm dark chocolate brownie with chocolate drizzle',
      'category': 'Bakery',
      'price': 9000,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_2/menuItems/item_26'] = {
      'name': 'Grilled Chicken Rice Bowl',
      'description': 'Juicy grilled chicken slices over buttered basmati rice',
      'category': 'Main Meals',
      'price': 18500,
      'isVeg': false,
      'available': true,
    };
    _docs['restaurants/rest_2/menuItems/item_27'] = {
      'name': 'Paneer Tikka Rice Bowl',
      'description': 'Chargrilled spiced paneer cubes served over herbed rice',
      'category': 'Main Meals',
      'price': 16000,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_2/menuItems/item_28'] = {
      'name': 'Crispy Veg Supreme Burger',
      'description': 'Golden herb potato-corn patty with jalapenos and cheese',
      'category': 'Burgers',
      'price': 14000,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_2/menuItems/item_29'] = {
      'name': 'Spicy Chicken Wings (4 pcs)',
      'description': 'Crispy glazed wings tossed in smoky chilli garlic sauce',
      'category': 'Snacks',
      'price': 15000,
      'isVeg': false,
      'available': true,
    };

    _docs['restaurants/rest_3'] = {
      'name': 'North Tower Deli',
      'description': 'Artisanal sandwiches, pasta bowls, hot beverages and baked treats',
      'isOpen': true,
      'staffIds': ['u_staff_1'],
      'counterDate': todayKey,
      'orderCounter': 0,
    };
    _docs['restaurants/rest_3/menuItems/item_31'] = {
      'name': 'Grilled Chicken Panini',
      'description': 'Sourdough toast with pesto, smoked chicken and melted cheddar',
      'category': 'Snacks',
      'price': 16000,
      'isVeg': false,
      'available': true,
    };
    _docs['restaurants/rest_3/menuItems/item_32'] = {
      'name': 'Penne Alfredo Mushroom',
      'description': 'Creamy garlic parmesan sauce with sauteed portobello mushrooms',
      'category': 'Main Meals',
      'price': 19000,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_3/menuItems/item_33'] = {
      'name': 'Hazelnut Latte',
      'description': 'Freshly steamed milk with double espresso shot and hazelnut syrup',
      'category': 'Beverages',
      'price': 9500,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_3/menuItems/item_34'] = {
      'name': 'Club Sandwich Deluxe',
      'description': 'Triple-layer toasted sandwich with chicken, egg and sliced cheese',
      'category': 'Burgers',
      'price': 17500,
      'isVeg': false,
      'available': true,
    };
    _docs['restaurants/rest_3/menuItems/item_35'] = {
      'name': 'Blueberry Cream Muffin',
      'description': 'Freshly baked muffin bursting with wild blueberries',
      'category': 'Bakery',
      'price': 8500,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_3/menuItems/item_36'] = {
      'name': 'Peach Iced Tea',
      'description': 'Chilled brewed iced tea infused with natural peach puree',
      'category': 'Beverages',
      'price': 8000,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_3/menuItems/item_37'] = {
      'name': 'Chicken Pesto Pasta Bowl',
      'description': 'Penne pasta tossed in basil pesto with grilled chicken breast',
      'category': 'Main Meals',
      'price': 21000,
      'isVeg': false,
      'available': true,
    };
    _docs['restaurants/rest_3/menuItems/item_38'] = {
      'name': 'Avocado Veggie Burger',
      'description': 'Toasted brioche bun with grilled vegetable patty and avocado spread',
      'category': 'Burgers',
      'price': 15000,
      'isVeg': true,
      'available': true,
    };

    _docs['restaurants/rest_4'] = {
      'name': 'Dosa & Chai Corner',
      'description': 'South Asian street breakfast, crispy dosas, samosas and tea (Opens 8:00 AM)',
      'isOpen': false,
      'staffIds': <String>[],
      'counterDate': todayKey,
      'orderCounter': 0,
    };
    _docs['restaurants/rest_4/menuItems/item_41'] = {
      'name': 'Masala Dosa with Chutney',
      'description': 'Crispy fermented crepe stuffed with spiced potato mash and sambar',
      'category': 'Main Meals',
      'price': 11000,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_4/menuItems/item_42'] = {
      'name': 'Karak Masala Chai',
      'description': 'Slow-simmered milk tea with cardamom, cinnamon and cloves',
      'category': 'Beverages',
      'price': 3500,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_4/menuItems/item_43'] = {
      'name': 'Butter Paneer Dosa',
      'description': 'Golden crispy dosa loaded with spiced paneer and desi butter',
      'category': 'Main Meals',
      'price': 15000,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_4/menuItems/item_44'] = {
      'name': 'Aloo Tikki Burger',
      'description': 'Spiced potato patty with mint chutney and onions in toasted bun',
      'category': 'Burgers',
      'price': 9000,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_4/menuItems/item_45'] = {
      'name': 'Sweet Gulab Jamun (2 pcs)',
      'description': 'Warm milk solid dumplings soaked in rose cardamom sugar syrup',
      'category': 'Bakery',
      'price': 5000,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_4/menuItems/item_46'] = {
      'name': 'Mango Lassi Shake',
      'description': 'Rich yogurt smoothie blended with ripe sweet mango pulp',
      'category': 'Beverages',
      'price': 8500,
      'isVeg': true,
      'available': true,
    };
    _docs['restaurants/rest_4/menuItems/item_47'] = {
      'name': 'Egg Masala Dosa',
      'description': 'Crispy dosa layered with seasoned beaten egg and black pepper',
      'category': 'Main Meals',
      'price': 13000,
      'isVeg': false,
      'available': true,
    };
    _docs['restaurants/rest_4/menuItems/item_48'] = {
      'name': 'Chicken Keema Samosa (2 pcs)',
      'description': 'Golden fried pastry pockets filled with spiced minced chicken',
      'category': 'Snacks',
      'price': 6000,
      'isVeg': false,
      'available': true,
    };

    _docs['orders/ord_101'] = {
      'restaurantId': 'rest_1',
      'restaurantName': 'IUB Green Canteen',
      'customerId': 'u_student_1',
      'customerName': 'Md.Abul Bashar',
      'orderNumber': '001',
      'items': [
        {'itemId': 'item_1', 'name': 'Chicken Khichuri Platter', 'price': 18000, 'qty': 1, 'note': 'Less spicy'}
      ],
      'total': 18000,
      'status': 'preparing',
      'cancelReason': '',
      'pickupSlot': Timestamp.fromDate(now.add(const Duration(minutes: 15))),
      'createdAt': Timestamp.fromDate(now.subtract(const Duration(minutes: 10))),
      'statusHistory': [
        {'status': 'placed', 'at': Timestamp.fromDate(now.subtract(const Duration(minutes: 10)))},
        {'status': 'accepted', 'at': Timestamp.fromDate(now.subtract(const Duration(minutes: 6)))},
        {'status': 'preparing', 'at': Timestamp.fromDate(now.subtract(const Duration(minutes: 2)))},
      ],
    };
    _docs['orders/ord_101/timeline/tl_1'] = {
      'status': 'placed',
      'createdAt': Timestamp.fromDate(now.subtract(const Duration(minutes: 10))),
      'reason': '',
    };
    _docs['orders/ord_101/timeline/tl_2'] = {
      'status': 'accepted',
      'createdAt': Timestamp.fromDate(now.subtract(const Duration(minutes: 6))),
      'reason': '',
    };
    _docs['orders/ord_101/timeline/tl_3'] = {
      'status': 'preparing',
      'createdAt': Timestamp.fromDate(now.subtract(const Duration(minutes: 2))),
      'reason': '',
    };
  }
}

/// Local Authentication Engine
class FirebaseAuth {
  static final FirebaseAuth instance = FirebaseAuth._();
  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  static const Map<String, String> _defaultPasswords = {
    'student@iub.edu.bd': 'password123',
    'fatima@iub.edu.bd': 'password123',
    'sakib@iub.edu.bd': 'password123',
    'anika@iub.edu.bd': 'password123',
    'chef@iub.edu.bd': 'password123',
    'admin@iub.edu.bd': 'password123',
    'tutor@iub.edu.bd': 'password123',
  };

  final Map<String, String> _passwordsByEmail = Map<String, String>.from(_defaultPasswords);

  User? _currentUser;
  final StreamController<User?> _authStateController = StreamController<User?>.broadcast();

  FirebaseAuth._() {
    _currentUser = const User(
      uid: 'u_student_1',
      email: 'student@iub.edu.bd',
      displayName: 'Md.Abul Bashar',
    );
  }

  void _resetSeedCredentials() {
    _passwordsByEmail
      ..clear()
      ..addAll(_defaultPasswords);
  }

  User? get currentUser => _currentUser;

  Stream<User?> authStateChanges() async* {
    yield _currentUser;
    yield* _authStateController.stream;
  }

  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || !_emailRegex.hasMatch(cleanEmail)) {
      throw FirebaseAuthException(
        code: 'invalid-email',
        message: 'Invalid email address.',
      );
    }
    if (password.isEmpty || password.length < 6) {
      throw FirebaseAuthException(
        code: 'wrong-password',
        message: 'Invalid email or password.',
      );
    }

    final expectedPassword = _passwordsByEmail[cleanEmail];
    final userDoc = FirebaseFirestore.instance._findUserByEmail(cleanEmail);
    if (expectedPassword == null || userDoc == null) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'Invalid email or password.',
      );
    }
    if (expectedPassword != password) {
      throw FirebaseAuthException(
        code: 'wrong-password',
        message: 'Invalid email or password.',
      );
    }

    final uid = userDoc['uid'] as String;
    final name = (userDoc['name'] ?? cleanEmail.split('@').first).toString();
    _currentUser = User(uid: uid, email: cleanEmail, displayName: name);
    _authStateController.add(_currentUser);
    return UserCredential(user: _currentUser);
  }

  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || !_emailRegex.hasMatch(cleanEmail)) {
      throw FirebaseAuthException(
        code: 'invalid-email',
        message: 'Enter a valid email address.',
      );
    }
    if (password.length < 6) {
      throw FirebaseAuthException(
        code: 'weak-password',
        message: 'Password must be at least 6 characters.',
      );
    }

    final existingUser = FirebaseFirestore.instance._findUserByEmail(cleanEmail);
    if (existingUser != null || _passwordsByEmail.containsKey(cleanEmail)) {
      throw FirebaseAuthException(
        code: 'email-already-in-use',
        message: 'An account already exists for this email. Please sign in.',
      );
    }

    _passwordsByEmail[cleanEmail] = password;
    final uid = 'u_${cleanEmail.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')}';
    final name = cleanEmail.split('@').first;
    _currentUser = User(uid: uid, email: cleanEmail, displayName: name);
    _authStateController.add(_currentUser);
    return UserCredential(user: _currentUser);
  }

  Future<void> signOut() async {
    _currentUser = null;
    _authStateController.add(null);
  }

  void switchUser(User user) {
    _currentUser = user;
    _authStateController.add(_currentUser);
  }
}

// Helpers
bool _belongsToCollectionGroup(String docPath, String collectionId) {
  final segments = docPath.split('/');
  for (var i = 0; i < segments.length - 1; i += 2) {
    if (segments[i] == collectionId) return true;
  }
  return false;
}

bool _belongsToCollection(String docPath, String collectionPath) {
  if (!docPath.startsWith('$collectionPath/')) return false;
  final remainder = docPath.substring(collectionPath.length + 1);
  return !remainder.contains('/');
}

String _generateId() {
  const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
  final rnd = Random();
  return List.generate(20, (_) => chars[rnd.nextInt(chars.length)]).join();
}

Map<String, dynamic> _cloneMap(Map<String, dynamic> map) {
  final copy = <String, dynamic>{};
  for (final entry in map.entries) {
    final val = entry.value;
    if (val is Map) {
      copy[entry.key] = _cloneMap(Map<String, dynamic>.from(val));
    } else if (val is List) {
      copy[entry.key] = List<dynamic>.from(val);
    } else {
      copy[entry.key] = val;
    }
  }
  return copy;
}

void _resolveFieldValues(Map<String, dynamic> target, Map<String, dynamic>? existing) {
  for (final key in target.keys.toList()) {
    final resolved = _resolveFieldValue(target[key], existing?[key]);
    if (resolved is _DeleteFieldValue) {
      target.remove(key);
    } else {
      target[key] = resolved;
    }
  }
}

dynamic _resolveFieldValue(dynamic value, dynamic existing) {
  if (value is _ServerTimestampValue) {
    return Timestamp.now();
  }
  if (value is _IncrementValue) {
    final current = (existing as num?) ?? 0;
    return current + value.value;
  }
  if (value is _ArrayUnionValue) {
    final list = List<dynamic>.from((existing as List?) ?? []);
    for (final el in value.elements) {
      if (!list.contains(el)) list.add(el);
    }
    return list;
  }
  if (value is _ArrayRemoveValue) {
    final list = List<dynamic>.from((existing as List?) ?? []);
    list.removeWhere((el) => value.elements.contains(el));
    return list;
  }
  if (value is _DeleteFieldValue) {
    return value;
  }
  if (value is Map) {
    return _cloneMap(Map<String, dynamic>.from(value));
  }
  if (value is List) {
    return List<dynamic>.from(value);
  }
  return value;
}

void _applyUpdateMap(Map<String, dynamic> target, Map<String, dynamic> updates) {
  for (final entry in updates.entries) {
    final key = entry.key;
    final value = entry.value;

    if (key.contains('.')) {
      final parts = key.split('.');
      Map<String, dynamic> current = target;
      for (var i = 0; i < parts.length - 1; i++) {
        final p = parts[i];
        if (current[p] is! Map) {
          current[p] = <String, dynamic>{};
        } else if (current[p] is! Map<String, dynamic>) {
          current[p] = Map<String, dynamic>.from(current[p] as Map);
        }
        current = current[p] as Map<String, dynamic>;
      }
      final resolved = _resolveFieldValue(value, current[parts.last]);
      if (resolved is _DeleteFieldValue) {
        current.remove(parts.last);
      } else {
        current[parts.last] = resolved;
      }
    } else {
      final resolved = _resolveFieldValue(value, target[key]);
      if (resolved is _DeleteFieldValue) {
        target.remove(key);
      } else {
        target[key] = resolved;
      }
    }
  }
}

int _compareValues(dynamic a, dynamic b) {
  if (a == null && b == null) return 0;
  if (a == null) return 1;
  if (b == null) return -1;
  if (a is Comparable && b is Comparable) {
    try {
      return a.compareTo(b);
    } catch (_) {}
  }
  return a.toString().compareTo(b.toString());
}

