import 'dart:async';
import 'package:flutter/foundation.dart';
import 'local_store.dart';

class Record {
  final String id;
  final Map<String, dynamic> data;
  const Record(this.id, this.data);
  dynamic operator [](String key) => data[key];
  String text(String key, [String fallback = '']) => (data[key] ?? fallback).toString();
  int number(String key) => (data[key] as num?)?.toInt() ?? 0;
  bool flag(String key) => data[key] == true;
}

List<Record> records(QuerySnapshot<Map<String, dynamic>> snapshot) =>
    snapshot.docs.map((d) => Record(d.id, d.data())).toList();

class RealtimeStore extends ChangeNotifier {
  StreamSubscription<List<Record>>? _firstSubscription;
  StreamSubscription<List<Record>>? _secondSubscription;
  List<Record> first = const [];
  List<Record> second = const [];
  bool loadingFirst = true;
  bool loadingSecond = true;
  bool busy = false;
  String? error;

  RealtimeStore(Stream<List<Record>> firstStream, Stream<List<Record>> secondStream) {
    _firstSubscription = firstStream.listen((items) {
      first = items;
      loadingFirst = false;
      notifyListeners();
    }, onError: (Object e) {
      error = readableError(e);
      loadingFirst = false;
      notifyListeners();
    });
    _secondSubscription = secondStream.listen((items) {
      second = items;
      loadingSecond = false;
      notifyListeners();
    }, onError: (Object e) {
      error = readableError(e);
      loadingSecond = false;
      notifyListeners();
    });
  }

  Future<bool> run(Future<void> Function() action) async {
    if (busy) return false;
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
      return true;
    } catch (e) {
      error = readableError(e);
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  void clearError() {
    error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _firstSubscription?.cancel();
    _secondSubscription?.cancel();
    super.dispose();
  }
}

class DetailStore extends ChangeNotifier {
  StreamSubscription<List<Record>>? _subscription;
  List<Record> items = const [];
  bool loading = true;
  String? error;

  DetailStore(Stream<List<Record>> stream) {
    _subscription = stream.listen((value) {
      items = value;
      loading = false;
      notifyListeners();
    }, onError: (Object e) {
      error = readableError(e);
      loading = false;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

String readableError(Object exception) {
  if (exception is FirebaseException) {
    if (exception.code == 'permission-denied') return 'Access denied. Your account cannot view or change this item.';
    if (exception.code == 'unavailable') return 'Connection lost. Check your internet and try again.';
    if (exception.code == 'failed-precondition') return 'Firestore index missing. Use the index link in the debug console.';
    return exception.message ?? exception.code;
  }
  return exception.toString().replaceAll('Exception: ', '');
}
