import 'package:flutter/material.dart';
import 'package:copramart/core/theme/brand_page_header.dart';
import 'package:copramart/core/theme/theme_controller.dart';
import 'package:copramart/features/auth/services/auth_service.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key, required this.auth, required this.onLogout});
  final AuthService auth;
  final VoidCallback onLogout;
  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  late Future<List<AccountSummary>> accounts;
  late Future<List<AccountSummary>> pending;
  late Future<Map<String, dynamic>> summary;
  late Future<Map<String, dynamic>> reports;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  void refresh() => setState(() {
    accounts = widget.auth.getAdminUsers();
    pending = widget.auth.getPendingVerifications();
    summary = widget.auth.request('/api/admin/summary', authorized: true);
    reports = widget.auth.request('/api/admin/reports', authorized: true);
  });

  Future<void> decide(AccountSummary user, String decision) async {
    var explanation = '';
    var valid = decision == 'verified';
    final approved = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, update) => AlertDialog(
      title: Text(decision == 'verified' ? 'Approve verification?' : 'Reject verification?'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${user.name} · ${user.role}'),
        const SizedBox(height: 12),
        Text('Submitted information: ${user.verificationNote}'),
        if (decision == 'rejected') Padding(padding: const EdgeInsets.only(top: 12), child: TextField(maxLength: 500, onChanged: (value) => update(() { explanation = value; valid = value.trim().isNotEmpty; }), decoration: const InputDecoration(labelText: 'Rejection reason'))),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: valid ? () => Navigator.pop(context, true) : null, child: Text(decision == 'verified' ? 'Approve' : 'Reject'))],
    )));
    if (approved != true) return;
    try {
      await widget.auth.decideVerification(user.email, decision, explanation);
      refresh();
    } on AuthException catch (e) { showError(e.message); }
  }

  Future<void> changeRole(AccountSummary user, String role) async {
    try {
      await widget.auth.updateUserRole(user.email, role);
      refresh();
    } on AuthException catch (e) { showError(e.message); }
  }

  Future<void> changeStatus(AccountSummary user) async {
    final newStatus = user.accountStatus == 'active' ? 'suspended' : 'active';
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: Text('${newStatus == 'suspended' ? 'Suspend' : 'Reactivate'} ${user.name}?'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm'))],
    ));
    if (confirmed != true) return;
    try {
      await widget.auth.request('/api/admin/users/status', authorized: true, method: 'PATCH', body: {'email': user.email, 'status': newStatus});
      refresh();
    } on AuthException catch (e) { showError(e.message); }
  }

  void showError(String message) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> decideReport(Map<String, dynamic> report, String status) async {
    var explanation = '';
    var valid = false;
    final confirmed = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, update) => AlertDialog(
      title: Text('Mark report $status?'),
      content: SizedBox(width: 420, child: TextField(maxLines: 3, maxLength: 1000,
        onChanged: (value) => update(() { explanation = value; valid = value.trim().length >= 5; }),
        decoration: const InputDecoration(labelText: 'Private administrative findings'))),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: valid ? () => Navigator.pop(context, true) : null, child: const Text('Save'))],
    )));
    if (confirmed != true) return;
    try {
      await widget.auth.request('/api/admin/reports/${report['id']}', authorized: true,
        method: 'PATCH', body: {'status': status, 'note': explanation});
      refresh();
    } on AuthException catch (e) { showError(e.message); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('CocoMart Admin'), actions: [
      IconButton(onPressed: refresh, tooltip: 'Refresh', icon: const Icon(Icons.refresh)),
      IconButton(onPressed: toggleTheme, tooltip: 'Toggle theme', icon: const Icon(Icons.brightness_6_outlined)),
      IconButton(onPressed: widget.onLogout, tooltip: 'Logout', icon: const Icon(Icons.logout)),
    ]),
    body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1000), child: ListView(padding: const EdgeInsets.all(20), children: [
      const BrandPageHeader(title: 'Administration', subtitle: 'Review user accounts, verification requests, reports, and live system totals.', icon: Icons.admin_panel_settings_outlined),
      const SizedBox(height: 20),
      Text('System overview', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      FutureBuilder<Map<String, dynamic>>(future: summary, builder: (context, snapshot) {
        if (snapshot.hasError) return Card(child: ListTile(title: Text('Counts unavailable: ${snapshot.error}')));
        if (!snapshot.hasData) return const LinearProgressIndicator();
        final data = snapshot.data!;
        return Card(child: Padding(padding: const EdgeInsets.all(16), child: Wrap(spacing: 24, runSpacing: 12, children: [
          Text('Users: ${data['total_users']}'), Text('Listings: ${data['total_listings']}'),
          Text('Reports: ${data['total_reports'] ?? 0}'),
          for (final e in (data['listings_by_type'] as Map<String, dynamic>).entries) Text('${e.key}: ${e.value}'),
        ])));
      }),
      const SizedBox(height: 24),
      Text('Verification requests', style: Theme.of(context).textTheme.titleLarge),
      FutureBuilder<List<AccountSummary>>(future: pending, builder: (context, snapshot) {
        if (snapshot.hasError) return ListTile(title: Text('Requests unavailable: ${snapshot.error}'));
        if (!snapshot.hasData) return const LinearProgressIndicator();
        if (snapshot.data!.isEmpty) return const ListTile(title: Text('No pending requests'));
        return Column(children: [for (final user in snapshot.data!) Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${user.name} · ${user.role}', style: Theme.of(context).textTheme.titleMedium),
          Text(user.verificationNote),
          Wrap(spacing: 8, children: [TextButton(onPressed: () => decide(user, 'verified'), child: const Text('Approve')),
            TextButton(onPressed: () => decide(user, 'rejected'), child: const Text('Reject'))]),
        ]))) ]);
      }),
      const SizedBox(height: 24),
      Text('User reports', style: Theme.of(context).textTheme.titleLarge),
      FutureBuilder<Map<String, dynamic>>(future: reports, builder: (context, snapshot) {
        if (snapshot.hasError) return ListTile(title: Text('Reports unavailable: ${snapshot.error}'));
        if (!snapshot.hasData) return const LinearProgressIndicator();
        final items = (snapshot.data!['reports'] as List).cast<Map<String, dynamic>>();
        if (items.isEmpty) return const ListTile(title: Text('No reports submitted'));
        return Column(children: [for (final item in items) Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${item['listing_title']} · ${item['category']}', style: Theme.of(context).textTheme.titleMedium),
          Text(item['description'] ?? ''), Text('Status: ${item['status']}'),
          Wrap(spacing: 8, children: [
            TextButton(onPressed: () => decideReport(item, 'under_review'), child: const Text('Review')),
            TextButton(onPressed: () => decideReport(item, 'resolved'), child: const Text('Resolve')),
            TextButton(onPressed: () => decideReport(item, 'dismissed'), child: const Text('Dismiss')),
          ]),
        ])))]);
      }),
      const SizedBox(height: 24),
      Text('Registered accounts', style: Theme.of(context).textTheme.titleLarge),
      FutureBuilder<List<AccountSummary>>(future: accounts, builder: (context, snapshot) {
        if (snapshot.hasError) return ListTile(title: Text('Accounts unavailable: ${snapshot.error}'));
        if (!snapshot.hasData) return const LinearProgressIndicator();
        if (snapshot.data!.isEmpty) return const ListTile(title: Text('No accounts found'));
        return Column(children: [for (final user in snapshot.data!) Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(user.name, style: Theme.of(context).textTheme.titleMedium),
          Text(user.email), Text('${user.role} · ${user.accountStatus} · ${user.verificationStatus}'),
          if (user.email != widget.auth.currentUser?.email) Wrap(spacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
            DropdownButton<String>(value: user.role, items: const [
              DropdownMenuItem(value: 'farmer', child: Text('Farmer')),
              DropdownMenuItem(value: 'buyer', child: Text('Buyer')),
              DropdownMenuItem(value: 'hauler', child: Text('Hauler')),
              DropdownMenuItem(value: 'admin', child: Text('Admin')),
            ], onChanged: (role) { if (role != null && role != user.role) changeRole(user, role); }),
            TextButton(onPressed: () => changeStatus(user), child: Text(user.accountStatus == 'active' ? 'Suspend' : 'Reactivate')),
          ]),
        ]))) ]);
      }),
    ]))),
  );
}
