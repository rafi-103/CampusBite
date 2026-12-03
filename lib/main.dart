import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as real_firestore;
import 'package:provider/provider.dart';
import 'package:cse464_common/cse464_common.dart' hide Firebase, DefaultFirebaseOptions;
import 'firebase_options.dart';
import 'features/food/feature.dart';
import 'services/real_firebase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(const Duration(seconds: 6));
    try {
      real_firestore.FirebaseFirestore.instance.settings =
          const real_firestore.Settings(persistenceEnabled: true);
    } catch (_) {}
  } catch (e) {
    debugPrint('Firebase initialization notice: $e');
  }
  runApp(const CampusApp());
}

class CampusApp extends StatelessWidget {
  const CampusApp({super.key});
  @override
  Widget build(BuildContext context) {
    final useLiveFirebase = Firebase.apps.isNotEmpty;
    return ChangeNotifierProvider<AuthProvider>(
      create: (_) => AuthProvider(
        useLiveFirebase ? RealAuthRepository() : AuthRepository(),
      ),
      child: MaterialApp(
        title: 'CampusBite',
        theme: campusTheme(),
        debugShowCheckedModeBanner: false,
        home: AuthGate(
          appTitle: 'CampusBite',
          showDemoLogins: !useLiveFirebase,
          subtitle: useLiveFirebase
              ? 'IUB Campus Food Ordering · Live Firebase'
              : null,
          signedIn: (context, uid) => FeatureRoot(uid: uid),
        ),
      ),
    );
  }
}
