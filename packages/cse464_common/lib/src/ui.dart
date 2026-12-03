import 'local_store.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'auth.dart';
import 'live.dart';

String displayTime(dynamic raw) {
  if (raw is! Timestamp) return 'Syncing...';
  final d = raw.toDate();
  final now = DateTime.now();
  if (DateUtils.isSameDay(now, d)) return DateFormat('h:mm a').format(d);
  if (DateUtils.isSameDay(now.subtract(const Duration(days: 1)), d)) return 'Yesterday';
  return DateFormat('MMM d, yyyy').format(d);
}
String displayDate(dynamic raw) => raw is Timestamp ?
    DateFormat('MMM d, yyyy · h:mm a').format(raw.toDate()) : 'Pending sync';
String money(int minor) => '৳${(minor / 100).toStringAsFixed(2)}';
int? parseMinor(String value) {
  final input = value.trim();
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(input)) return null;
  final parts = input.split('.');
  final whole = int.tryParse(parts[0]);
  if (whole == null || whole > 100000000) return null;
  final frac = parts.length == 1 ? 0 : int.parse(parts[1].padRight(2, '0'));
  final result = whole * 100 + frac;
  return result <= 0 ? null : result;
}

class AppTab {
  final String title;
  final IconData icon;
  final Widget child;
  const AppTab(this.title, this.icon, this.child);
}
class AppShell extends StatefulWidget {
  final String title;
  final List<AppTab> tabs;
  final Widget? fab;
  const AppShell({super.key, required this.title, required this.tabs, this.fab});
  @override State<AppShell> createState() => _AppShellState();
}
class _AppShellState extends State<AppShell> {
  int selected = 0;
  @override Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(title: Text(widget.title), actions: const [Padding(
      padding: EdgeInsets.only(right: 16), child: Icon(Icons.school_outlined))]),
      body: IndexedStack(index: selected, children: widget.tabs.map((e) => e.child).toList()),
      bottomNavigationBar: NavigationBar(selectedIndex: selected,
        onDestinationSelected: (i) => setState(() => selected = i),
        destinations: [for (final tab in widget.tabs)
          NavigationDestination(icon: Icon(tab.icon), label: tab.title)]),
      floatingActionButton: widget.fab);
  }
}
class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});
  @override Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Padding(padding: const EdgeInsets.all(20), child: Column(
      mainAxisSize: MainAxisSize.min, children: [
      const CircleAvatar(radius: 34, child: Icon(Icons.person, size: 34)),
      const SizedBox(height: 18), Text(user?.email ?? '',
        textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8), const Text('IUB CSE464 Â· Flutter + Firebase', textAlign: TextAlign.center),
      const SizedBox(height: 24), OutlinedButton.icon(onPressed: () => context.read<AuthProvider>().logout(),
        icon: const Icon(Icons.logout), label: const Text('Sign out')),
    ]));
  }
}
class FeedbackView extends StatelessWidget {
  final bool loading;
  final String? error;
  final bool empty;
  final String emptyText;
  final Widget child;
  const FeedbackView({super.key, required this.loading, required this.error,
    required this.empty, this.emptyText = 'Nothing here yet', required this.child});
  @override Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(error!, textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
      );
    }
    if (empty) {
      return Center(child: Padding(padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.inbox_outlined, size: 52), const SizedBox(height: 12),
          Text(emptyText, textAlign: TextAlign.center)])));
    }
    return child;
  }
}

void toast(BuildContext context, String text) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}
Future<String?> askText(BuildContext context, String title,
    {String hint = '', String initial = '', int maxLength = 120}) async {
  final controller = TextEditingController(text: initial);
  final formKey = GlobalKey<FormState>();
  try {
    return await showDialog<String>(context: context, builder: (context) => AlertDialog(
      title: Text(title), content: Form(key: formKey, child: TextFormField(
        controller: controller, autofocus: true, maxLength: maxLength,
        maxLines: maxLength > 200 ? 4 : 1, decoration: InputDecoration(hintText: hint),
        validator: (value) => (value?.trim().isEmpty ?? true) ? 'Required' : null)),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: () { if (formKey.currentState!.validate()) {
          Navigator.pop(context, controller.text.trim()); } }, child: const Text('Save'))]));
  } finally { controller.dispose(); }
}
Future<bool> confirm(BuildContext context, String title, String detail) async =>
  await showDialog<bool>(context: context, builder: (c) => AlertDialog(title: Text(title),
    content: Text(detail), actions: [
      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
      FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Confirm'))])) ?? false;
Widget banner(RealtimeStore store) => store.error == null ? const SizedBox.shrink() :
  Builder(builder: (context) => MaterialBanner(content: Text(store.error!),
    actions: [TextButton(onPressed: store.clearError, child: const Text('Dismiss'))]));
ThemeData campusTheme() {
  final color = ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB));
  return ThemeData(useMaterial3: true, colorScheme: color,
    scaffoldBackgroundColor: const Color(0xFFF8FAFC),
    appBarTheme: AppBarTheme(backgroundColor: color.surface, centerTitle: false),
    cardTheme: const CardThemeData(margin: EdgeInsets.symmetric(vertical: 5, horizontal: 8)),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14))));
}

