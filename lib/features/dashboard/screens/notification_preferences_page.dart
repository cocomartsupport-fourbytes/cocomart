import 'package:flutter/material.dart';
import 'package:copramart/features/auth/services/auth_service.dart';

class NotificationPreferencesPage extends StatefulWidget {
  const NotificationPreferencesPage({super.key, required this.auth});
  final AuthService auth;

  @override
  State<NotificationPreferencesPage> createState() =>
      _NotificationPreferencesPageState();
}

class _NotificationPreferencesPageState extends State<NotificationPreferencesPage> {
  late bool marketplace;
  late bool reports;
  bool saving = false;
  String? error;

  @override
  void initState() {
    super.initState();
    final profile = widget.auth.currentUser?.profile ?? {};
    marketplace = profile['notify_marketplace'] != 'false';
    reports = profile['notify_reports'] != 'false';
  }

  Future<void> save() async {
    if (saving) return;
    setState(() { saving = true; error = null; });
    try {
      await widget.auth.updateProfile({
        'notify_marketplace': '$marketplace',
        'notify_reports': '$reports',
      });
      if (mounted) Navigator.of(context).pop(true);
    } on AuthException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notification preferences')),
    body: SafeArea(child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 620),
      child: ListView(padding: const EdgeInsets.all(18), children: [
        Text('Choose the updates you want',
          style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 6),
        const Text('These choices apply to your CocoMart account.'),
        const SizedBox(height: 16),
        Card(child: Column(children: [
          SwitchListTile(secondary: const Icon(Icons.storefront_outlined),
            title: const Text('Marketplace updates'),
            subtitle: const Text('Updates about marketplace activity.'),
            value: marketplace, onChanged: saving ? null :
              (value) => setState(() => marketplace = value)),
          const Divider(height: 1),
          SwitchListTile(secondary: const Icon(Icons.flag_outlined),
            title: const Text('Routine report updates'),
            subtitle: const Text('Updates about reports you submitted.'),
            value: reports, onChanged: saving ? null :
              (value) => setState(() => reports = value)),
        ])),
        const SizedBox(height: 10),
        const ListTile(leading: Icon(Icons.shield_outlined),
          title: Text('Critical account and security updates stay available.')),
        if (error != null) Padding(padding: const EdgeInsets.all(12),
          child: Text(error!, style: TextStyle(
            color: Theme.of(context).colorScheme.error))),
        if (saving) const LinearProgressIndicator(),
        const SizedBox(height: 14),
        FilledButton.icon(onPressed: saving ? null : save,
          icon: const Icon(Icons.save_outlined),
          label: const Text('Save preferences')),
      ])))),
  );
}
