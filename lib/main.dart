import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'package:cse464_common/cse464_common.dart' hide Firebase, DefaultFirebaseOptions;
import 'firebase_options.dart';
import 'features/food/feature.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(const Duration(seconds: 4));
  } catch (e) {
    debugPrint('Firebase initialization notice: $e');
  }
  runApp(const CampusApp());
}

class CampusApp extends StatelessWidget {
  const CampusApp({super.key});
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => AuthProvider(AuthRepository()),
        child: MaterialApp(
          title: 'CampusBite',
          theme: campusTheme(),
          debugShowCheckedModeBanner: false,
          home: AuthGate(
            appTitle: 'CampusBite',
            signedIn: (context, uid) => FeatureRoot(uid: uid),
          ),
        ),
      );
}
