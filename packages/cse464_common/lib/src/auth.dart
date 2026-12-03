import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'local_store.dart';

class AuthRepository {
  final FirebaseAuth auth;
  final FirebaseFirestore db;
  AuthRepository({FirebaseAuth? auth, FirebaseFirestore? db})
      : auth = auth ?? FirebaseAuth.instance,
        db = db ?? FirebaseFirestore.instance;

  Stream<User?> sessions() => auth.authStateChanges();

  Future<void> login(String email, String password) async {
    await auth.signInWithEmailAndPassword(email: email.trim(), password: password);
  }

  Future<void> register(String name, String email, String password,
      {Map<String, dynamic> extras = const {}}) async {
    final credential = await auth.createUserWithEmailAndPassword(
        email: email.trim(), password: password);
    final uid = credential.user!.uid;
    await db.collection('users').doc(uid).set({
      'name': name.trim(),
      'nameLower': name.trim().toLowerCase(),
      'email': email.trim().toLowerCase(),
      'createdAt': FieldValue.serverTimestamp(),
      ...extras,
    });
  }

  Future<void> logout() => auth.signOut();
}

class AuthProvider extends ChangeNotifier {
  final AuthRepository repository;
  StreamSubscription<User?>? _subscription;
  User? user;
  bool initialized = false;
  bool busy = false;
  String? error;

  AuthProvider(this.repository) {
    _subscription = repository.sessions().listen((value) {
      user = value;
      initialized = true;
      notifyListeners();
    }, onError: (Object e) {
      error = e.toString();
      initialized = true;
      notifyListeners();
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (busy) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
    } on FirebaseAuthException catch (e) {
      error = e.message ?? e.code;
    } catch (e) {
      error = e.toString();
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> login(String email, String password) =>
      _run(() => repository.login(email, password));

  Future<void> register(String name, String email, String password,
      {Map<String, dynamic> extras = const {}}) =>
      _run(() => repository.register(name, email, password, extras: extras));

  Future<void> logout() => _run(repository.logout);

  void clearError() {
    if (error != null) {
      error = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

class AuthGate extends StatelessWidget {
  final Widget Function(BuildContext context, String uid) signedIn;
  final String appTitle;
  final Widget? registrationExtra;
  final Map<String, dynamic> Function()? registrationFields;
  final bool showDemoLogins;
  final String? subtitle;

  const AuthGate({
    super.key,
    required this.signedIn,
    required this.appTitle,
    this.registrationExtra,
    this.registrationFields,
    this.showDemoLogins = true,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) => Consumer<AuthProvider>(
    builder: (context, auth, _) {
      if (!auth.initialized) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final user = auth.user;
      if (user == null) {
        return AuthScreen(
          title: appTitle,
          registrationExtra: registrationExtra,
          registrationFields: registrationFields,
          showDemoLogins: showDemoLogins,
          subtitle: subtitle,
        );
      }
      return KeyedSubtree(key: ValueKey(user.uid), child: signedIn(context, user.uid));
    },
  );
}

class AuthScreen extends StatefulWidget {
  final String title;
  final Widget? registrationExtra;
  final Map<String, dynamic> Function()? registrationFields;
  final bool showDemoLogins;
  final String? subtitle;

  const AuthScreen({
    super.key,
    required this.title,
    this.registrationExtra,
    this.registrationFields,
    this.showDemoLogins = true,
    this.subtitle,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  bool register = false;
  bool visible = false;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  void _quickLogin(String e, String p) {
    email.text = e;
    password.text = p;
    context.read<AuthProvider>().login(e, p);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final theme = Theme.of(context);

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Form(
                  key: form,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(Icons.school_outlined, size: 48, color: theme.colorScheme.primary),
                      const SizedBox(height: 12),
                      Text(
                        widget.title,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.subtitle ??
                            (register
                                ? 'Create your campus account (Offline / Local Mode)'
                                : 'Welcome to IUB CSE464 Suite (No Firebase Required)'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                      ),
                      const SizedBox(height: 20),

                      if (widget.showDemoLogins) ...[
                        // Quick Demo Logins Container
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.2)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '⚡ 1-Click Demo Logins:',
                                style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  ActionChip(
                                    avatar: const Icon(Icons.person, size: 16),
                                    label: const Text('Student'),
                                    onPressed: auth.busy ? null : () => _quickLogin('student@iub.edu.bd', 'password123'),
                                  ),
                                  ActionChip(
                                    avatar: const Icon(Icons.restaurant, size: 16),
                                    label: const Text('Kitchen Staff'),
                                    onPressed: auth.busy ? null : () => _quickLogin('chef@iub.edu.bd', 'password123'),
                                  ),
                                  ActionChip(
                                    avatar: const Icon(Icons.admin_panel_settings, size: 16),
                                    label: const Text('Admin'),
                                    onPressed: auth.busy ? null : () => _quickLogin('admin@iub.edu.bd', 'password123'),
                                  ),
                                  ActionChip(
                                    avatar: const Icon(Icons.psychology, size: 16),
                                    label: const Text('Tutor'),
                                    onPressed: auth.busy ? null : () => _quickLogin('tutor@iub.edu.bd', 'password123'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],

                      if (register)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: TextFormField(
                            controller: name,
                            maxLength: 80,
                            decoration: const InputDecoration(
                              labelText: 'Full name',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                            validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Enter at least 2 characters' : null,
                          ),
                        ),
                      TextFormField(
                        controller: email,
                        maxLength: 120,
                        keyboardType: TextInputType.emailAddress,
                        onChanged: (_) => context.read<AuthProvider>().clearError(),
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                        validator: (v) {
                          final trimmed = v?.trim() ?? '';
                          if (trimmed.isEmpty) return 'Email is required';
                          return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(trimmed)
                              ? null
                              : 'Enter a valid email';
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: password,
                        maxLength: 64,
                        obscureText: !visible,
                        onChanged: (_) => context.read<AuthProvider>().clearError(),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            onPressed: () => setState(() => visible = !visible),
                            icon: Icon(visible ? Icons.visibility_off : Icons.visibility),
                          ),
                        ),
                        validator: (v) => (v?.length ?? 0) < 6 ? 'Use at least 6 characters' : null,
                      ),
                      if (register && widget.registrationExtra != null) widget.registrationExtra!,
                      if (auth.error != null)
                        Container(
                          margin: const EdgeInsets.only(top: 12),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFFCA5A5)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline_rounded, color: Color(0xFFDC2626), size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  auth.error!,
                                  style: const TextStyle(
                                    color: Color(0xFFB91C1C),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: auth.busy
                            ? null
                            : () async {
                                if (!form.currentState!.validate()) return;
                                if (register) {
                                  await context.read<AuthProvider>().register(
                                    name.text,
                                    email.text,
                                    password.text,
                                    extras: widget.registrationFields?.call() ?? {},
                                  );
                                } else {
                                  await context.read<AuthProvider>().login(email.text, password.text);
                                }
                              },
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            auth.busy
                                ? 'Please wait…'
                                : register
                                    ? 'Create account'
                                    : 'Sign in',
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: auth.busy
                            ? null
                            : () {
                                context.read<AuthProvider>().clearError();
                                setState(() => register = !register);
                              },
                        child: Text(register ? 'Have an account? Sign in' : 'New here? Register'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
