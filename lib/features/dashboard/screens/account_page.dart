import 'package:flutter/material.dart';
import 'package:copramart/core/theme/brand_page_header.dart';
import 'package:copramart/core/theme/theme_controller.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/dashboard/widgets/email_verification_dialog.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({super.key, required this.auth, required this.onLogout});
  final AuthService auth;
  final VoidCallback onLogout;
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  late Future<Map<String, dynamic>> reports;

  @override
  void initState() {
    super.initState();
    reports = widget.auth.request('/api/reports/mine', authorized: true);
  }

  Future<void> submitVerification() async {
    var note = '';
    var valid = false;
    final submitted = await showDialog<String>(context: context, builder: (context) => StatefulBuilder(builder: (context, update) => AlertDialog(
      title: const Text('Request verification'),
      content: SizedBox(width: 440, child: TextField(maxLines: 4, maxLength: 500,
        onChanged: (value) => update(() { note = value; valid = value.trim().length >= 10; }),
        decoration: const InputDecoration(labelText: 'Describe your farming, buying, or hauling activity', helperText: 'Do not include ID numbers or private documents.'))),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: valid ? () => Navigator.pop(context, note) : null, child: const Text('Submit'))],
    )));
    if (submitted == null) return;
    try {
      await widget.auth.request('/api/verification', authorized: true, body: {'note': submitted});
      await widget.auth.getMe();
      if (mounted) setState(() {});
    } on AuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> openEmailVerification() async {
    final email = widget.auth.currentUser?.email;
    if (email == null) return;
    final verified = await showDialog<bool>(context: context,
      builder: (_) => EmailVerificationDialog(auth: widget.auth, email: email));
    if (verified == true && mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Email address verified successfully.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.auth.currentUser;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 680), child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const BrandPageHeader(title: 'Your account', subtitle: 'Manage your profile, verification request, and submitted reports.', icon: Icons.person_outline),
          const SizedBox(height: 20),
          Card(child: Column(children: [
            ListTile(leading: const Icon(Icons.person_outline), title: const Text('Name'), subtitle: Text(user?.name ?? 'Unavailable')),
            const Divider(height: 1),
            ListTile(leading: const Icon(Icons.badge_outlined), title: const Text('Account type'), subtitle: Text(switch (user?.role) {
              'buyer' => 'Buyer', 'hauler' => 'Hauling provider', 'admin' => 'Administrator', _ => 'Farmer',
            })),
          ])),
          const SizedBox(height: 20),
          Text('Account security', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Icon(Icons.alternate_email, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 10), Expanded(child: Text('Registered email address',
                  style: Theme.of(context).textTheme.titleMedium))]),
              const SizedBox(height: 8),
              SelectableText(user?.email ?? 'Unavailable'),
              const SizedBox(height: 14),
              Row(children: [Icon(user?.emailVerified == true ? Icons.verified_rounded : Icons.info_outline,
                  color: user?.emailVerified == true ? const Color(0xFF22C55E) : const Color(0xFFFFB74D)),
                const SizedBox(width: 8),
                Text(user?.emailVerified == true ? 'Email Verified' : 'Email not verified',
                  style: const TextStyle(fontWeight: FontWeight.w800))]),
              if (user?.emailVerified == true && user!.emailVerifiedAt.isNotEmpty)
                Padding(padding: const EdgeInsets.only(top: 6),
                  child: Text('Verified on ${user.emailVerifiedAt.split('T').first}')),
              if (user?.emailVerified != true) Padding(
                padding: const EdgeInsets.only(top: 16),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF064E3B), Color(0xFF22C55E)]),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: FilledButton.icon(
                    onPressed: openEmailVerification,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.mark_email_read_outlined),
                    label: const Text('Verify Email Address'),
                  ),
                ),
              ),
            ]))),
          const SizedBox(height: 20),
          Text('Identity or business verification', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          Card(child: ListTile(leading: const Icon(Icons.verified_user_outlined),
            title: const Text('Administrator review'),
            subtitle: Text('${user?.verificationStatus ?? 'unverified'}${user?.verificationReason.isNotEmpty == true ? ' · ${user!.verificationReason}' : ''}'))),
          const SizedBox(height: 12),
          if (user?.role != 'admin' && user?.verificationStatus != 'verified' && user?.verificationStatus != 'pending')
            FilledButton.icon(onPressed: submitVerification, icon: const Icon(Icons.verified_user_outlined), label: const Text('Request verification')),
          const SizedBox(height: 12),
          const Text('A verified badge means an administrator reviewed your submitted information. It does not guarantee transaction safety.'),
          const SizedBox(height: 20),
          Text('My reports', style: Theme.of(context).textTheme.titleLarge),
          FutureBuilder<Map<String, dynamic>>(future: reports, builder: (context, snapshot) {
            if (snapshot.hasError) return ListTile(title: Text('Reports unavailable: ${snapshot.error}'));
            if (!snapshot.hasData) return const LinearProgressIndicator();
            final items = (snapshot.data!['reports'] as List).cast<Map<String, dynamic>>();
            if (items.isEmpty) return const ListTile(title: Text('No reports submitted'));
            return Column(children: [for (final item in items) Card(child: ListTile(title: Text(item['listing_title'] ?? 'Listing'), subtitle: Text('${item['category']} · ${item['status']}')))]);
          }),
          const SizedBox(height: 20),
          ListTile(leading: const Icon(Icons.brightness_6_outlined), title: const Text('Toggle light or dark theme'), onTap: toggleTheme),
          OutlinedButton.icon(onPressed: widget.onLogout, icon: const Icon(Icons.logout), label: const Text('Logout')),
        ],
      ))),
    );
  }
}
