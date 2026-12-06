// ignore_for_file: prefer_interpolation_to_compose_strings

import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:copramart/core/theme/app_theme.dart';
import 'package:copramart/core/theme/brand_page_header.dart';
import 'package:copramart/core/theme/theme_controller.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/dashboard/widgets/notification_bell.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key, required this.auth, required this.onLogout});
  final AuthService auth;
  final VoidCallback onLogout;

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _RoleDonutPainter extends CustomPainter {
  const _RoleDonutPainter(this.values, this.emptyColor);
  final List<double> values;
  final Color emptyColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()..style = PaintingStyle.stroke..strokeWidth = 17;
    final total = values.fold<double>(0, (sum, value) => sum + value);
    if (total <= 0) {
      canvas.drawArc(rect.deflate(12), 0, math.pi * 2, false,
        paint..color = emptyColor);
      return;
    }
    const colors = [forest, leaf, fresh, lime];
    var start = -math.pi / 2;
    for (var index = 0; index < values.length; index++) {
      if (values[index] <= 0) continue;
      final sweep = values[index] / total * math.pi * 2;
      canvas.drawArc(rect.deflate(12), start, sweep, false,
        paint..color = colors[index % colors.length]);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _RoleDonutPainter oldDelegate) =>
      oldDelegate.emptyColor != emptyColor ||
      !listEquals(oldDelegate.values, values);
}

class _AdminPageState extends State<AdminPage> {
  late Future<List<AccountSummary>> accounts;
  late Future<List<AccountSummary>> pending;
  late Future<Map<String, dynamic>> summary;
  late Future<Map<String, dynamic>> reports;
  late Future<Map<String, dynamic>> listings;
  late Future<Map<String, dynamic>> activity;
  late Future<Map<String, dynamic>> health;
  late Future<Map<String, dynamic>> locationReview;
  String mapRole = 'all';
  String mapVerification = 'all';
  String mapArea = '';
  int selected = 0;
  String search = '';
  String roleFilter = 'all';
  String statusFilter = 'all';
  String verificationFilter = 'all';
  String emailFilter = 'all';
  final searchController = TextEditingController();
  final userSearchFocus = FocusNode();
  bool sidebarExpanded = true;
  int userPage = 0;
  int sortColumn = 0;
  bool sortAscending = true;
  String listingQuery = '';
  String activityQuery = '';
  String verificationView = 'pending';
  String verificationSearch = '';

  @override
  void initState() {
    super.initState();
    _load(selected);
  }

  @override
  void dispose() {
    searchController.dispose();
    userSearchFocus.dispose();
    super.dispose();
  }

  void _load(int section) {
    if (section == 0 || section == 9) {
      summary = _guard(widget.auth.request('/api/admin/summary', authorized: true));
    }
    if (section == 0) activity = _guard(widget.auth.request('/api/admin/activity', authorized: true));
    if (section == 1 || section == 2) accounts = _guard(widget.auth.getAdminUsers());
    if (section == 2) pending = _guard(widget.auth.getPendingVerifications());
    if (section == 3) reports = _guard(widget.auth.request('/api/admin/reports', authorized: true));
    if (section == 8) {
      locationReview = _guard(widget.auth.request(
        '/api/admin/locations', authorized: true));
    }
    if (section >= 5 && section <= 7) {
      listings = _guard(widget.auth.request('/api/admin/listings', authorized: true));
    }
    if (section == 10) activity = _guard(widget.auth.request('/api/admin/activity', authorized: true));
    if (section == 11) health = _guard(widget.auth.request('/api/admin/health', authorized: true));
    if (section == 12) {
      activity = _guard(widget.auth.request('/api/admin/activity?limit=500', authorized: true));
      reports = _guard(widget.auth.request('/api/admin/reports', authorized: true));
    }
  }

  Future<T> _guard<T>(Future<T> future) {
    future.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return future;
  }

  void refresh() => setState(() => _load(selected));
  void select(int section) => setState(() {
    selected = section;
    _load(section);
  });

  void openUserSearch() {
    select(1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) userSearchFocus.requestFocus();
    });
  }

  void showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  String emailState(bool? verified) => verified == true ? 'Verified'
    : verified == false ? 'Unverified' : 'Unknown';

  Widget statusPill(String label, Color color) {
    final foreground = Theme.of(context).brightness == Brightness.dark
        ? Color.lerp(color, Colors.white, 0.45)! : color;
    return Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(100)),
      child: Text(label, style: TextStyle(color: foreground, fontWeight: FontWeight.w700,
        fontSize: 12)));
  }

  Future<void> decide(AccountSummary user, String decision) async {
    var reason = '';
    final needsReason = {'rejected', 'needs_correction', 'revoked'}.contains(decision);
    final confirmed = await showDialog<bool>(context: context,
      builder: (context) => StatefulBuilder(builder: (context, update) => AlertDialog(
        title: Text('Confirm ' + decision.replaceAll('_', ' ') + '?'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(user.name + ' · ' + user.role),
            if (user.verificationNote.isNotEmpty) Padding(
              padding: const EdgeInsets.only(top: 12), child: Text(user.verificationNote)),
            if (needsReason) Padding(padding: const EdgeInsets.only(top: 12),
              child: TextField(maxLength: 500,
                onChanged: (value) => update(() => reason = value.trim()),
                decoration: InputDecoration(labelText: decision == 'rejected'
                  ? 'Rejection reason' : 'Decision reason'))),
          ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel')),
          FilledButton(onPressed: !needsReason || reason.isNotEmpty
              ? () => Navigator.pop(context, true) : null,
            child: Text(decision == 'verified' ? 'Approve' : decision == 'rejected'
                ? 'Reject' : 'Confirm')),
        ],
      )));
    if (confirmed != true) {
      return;
    }
    try {
      await widget.auth.decideVerification(user.email, decision, reason);
      refresh();
    } on AuthException catch (error) { showError(error.message); }
  }

  Future<void> changeRole(AccountSummary user, String role) async {
    final confirmed = await showDialog<bool>(context: context,
      builder: (context) => AlertDialog(
        title: const Text('Change account role?'),
        content: Text('Change ' + user.name + ' to ' + role + '? Their identity approval will reset.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Change role')),
        ],
      ));
    if (confirmed != true) return;
    try {
      await widget.auth.updateUserRole(user.email, role);
      refresh();
    } on AuthException catch (error) { showError(error.message); }
  }

  Future<void> changeStatus(AccountSummary user) async {
    final status = user.accountStatus == 'active' ? 'suspended' : 'active';
    var reason = '';
    final confirmed = await showDialog<bool>(context: context,
      builder: (context) => StatefulBuilder(builder: (context, update) => AlertDialog(
        title: Text(status == 'suspended' ? 'Suspend account?' : 'Reactivate account?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(user.name + ' · ' + user.email),
          const SizedBox(height: 12),
          TextField(maxLength: 500,
            onChanged: (value) => update(() => reason = value.trim()),
            decoration: const InputDecoration(labelText: 'Reason (at least 5 characters)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: reason.length >= 5 ? () => Navigator.pop(context, true) : null,
            child: Text(status == 'suspended' ? 'Suspend' : 'Reactivate')),
        ],
      )));
    if (confirmed != true) return;
    try {
      await widget.auth.request('/api/admin/users/status', authorized: true,
        method: 'PATCH', body: {'email': user.email, 'status': status, 'reason': reason});
      refresh();
    } on AuthException catch (error) { showError(error.message); }
  }

  Future<void> decideReport(Map<String, dynamic> report, String status) async {
    var note = '';
    final confirmed = await showDialog<bool>(context: context,
      builder: (context) => StatefulBuilder(builder: (context, update) => AlertDialog(
        title: Text('Mark report ' + status.replaceAll('_', ' ') + '?'),
        content: TextField(maxLines: 3, maxLength: 1000,
          onChanged: (value) => update(() => note = value.trim()),
          decoration: const InputDecoration(labelText: 'Private administrative findings')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: note.length >= 5 ? () => Navigator.pop(context, true) : null,
            child: const Text('Save')),
        ],
      )));
    if (confirmed != true) return;
    try {
      await widget.auth.request('/api/admin/reports/' + report['id'].toString(),
        authorized: true, method: 'PATCH', body: {'status': status, 'note': note});
      refresh();
    } on AuthException catch (error) { showError(error.message); }
  }

  Future<void> moderate(Map<String, dynamic> listing) async {
    final action = listing['moderation_status'] == 'inactive' ? 'restore' : 'deactivate';
    var reason = '';
    final confirmed = await showDialog<bool>(context: context,
      builder: (context) => StatefulBuilder(builder: (context, update) => AlertDialog(
        title: Text(action == 'restore' ? 'Restore listing?' : 'Deactivate listing?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(listing['title']?.toString() ?? 'Listing'),
          const SizedBox(height: 12),
          TextField(maxLength: 500, onChanged: (value) => update(() => reason = value.trim()),
            decoration: const InputDecoration(labelText: 'Moderation reason')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: reason.length >= 5 ? () => Navigator.pop(context, true) : null,
            child: Text(action == 'restore' ? 'Restore' : 'Deactivate')),
        ],
      )));
    if (confirmed != true) return;
    try {
      await widget.auth.request('/api/admin/listings/' + listing['id'].toString() + '/moderation',
        authorized: true, method: 'PATCH', body: {'action': action, 'reason': reason});
      refresh();
    } on AuthException catch (error) { showError(error.message); }
  }

  Future<void> showDetails(AccountSummary user) async {
    try {
      final data = await widget.auth.request(
        '/api/admin/users/${Uri.encodeComponent(user.email)}', authorized: true);
      if (!mounted) return;
      final profile = (data['user'] as Map).cast<String, dynamic>();
      final related = (data['listings'] as List?) ?? [];
      final relatedReports = (data['reports'] as List?) ?? [];
      await showDialog<void>(context: context, builder: (dialogContext) {
        final mobile = MediaQuery.sizeOf(dialogContext).width < 600;
        final content = ListView(padding: const EdgeInsets.all(20), children: [
          Row(children: [
            CircleAvatar(radius: 32, child: Text((profile['name'] ?? '?').toString().substring(0, 1).toUpperCase())),
            const SizedBox(width: 16),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((profile['name'] ?? 'Account').toString(), style: Theme.of(dialogContext).textTheme.titleLarge),
              Text((profile['role'] ?? '').toString()),
            ])),
          ]),
          const SizedBox(height: 18),
          SelectableText('Email: ${profile['email'] ?? ''}'),
          const SizedBox(height: 8),
          SelectableText('User ID: ${profile['id'] ?? ''}'),
          const SizedBox(height: 14),
          Text('Email ownership', style: Theme.of(dialogContext).textTheme.titleMedium),
          Text(emailState(profile['email_verified'] as bool?)),
          if ((profile['email_verified_at'] ?? '').toString().isNotEmpty)
            Text('Verified on ${profile['email_verified_at'].toString().split('T').first}'),
          const SizedBox(height: 14),
          Text('Identity review', style: Theme.of(dialogContext).textTheme.titleMedium),
          Text((profile['verification_status'] ?? 'Unknown').toString().replaceAll('_', ' ')),
          if ((profile['verification_reason'] ?? '').toString().isNotEmpty)
            Text('Decision reason: ${profile['verification_reason']}'),
          const SizedBox(height: 14),
          Text('Account access', style: Theme.of(dialogContext).textTheme.titleMedium),
          Text((profile['account_status'] ?? 'Unknown').toString()),
          Text((profile['created_at'] ?? '').toString().isEmpty
            ? 'Registration date unavailable'
            : 'Registered: ${profile['created_at'].toString().split('T').first}'),
          const SizedBox(height: 20),
          Text('Associated listings (${related.length})', style: Theme.of(dialogContext).textTheme.titleMedium),
          for (final item in related.take(20))
            ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.inventory_2_outlined),
              title: Text(((item as Map)['title'] ?? 'Untitled').toString()),
              subtitle: Text((item['type'] ?? '').toString())),
          const SizedBox(height: 10),
          Text('Related reports: ${relatedReports.length}', style: Theme.of(dialogContext).textTheme.titleMedium),
        ]);
        if (mobile) {
          return Dialog.fullscreen(child: Scaffold(
            appBar: AppBar(title: const Text('Account details'),
              leading: IconButton(onPressed: () => Navigator.pop(dialogContext),
                icon: const Icon(Icons.close))),
            body: content,
          ));
        }
        return AlertDialog(title: const Text('Account details'),
          content: SizedBox(width: 680, height: 600, child: content),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close'))]);
      });
    } on AuthException catch (error) { showError(error.message); }
  }

  Widget _header(String title, String subtitle, IconData icon) => BrandPageHeader(
    title: title, subtitle: subtitle, icon: icon);

  Widget _loadingOrError(AsyncSnapshot<Object?> snapshot, String label) {
    if (snapshot.hasError) {
      final issue = snapshot.error;
      final message = issue is AuthException ? issue.message : 'Unable to load ${label.toLowerCase()}. Please try again.';
      final expired = issue is AuthException && issue.statusCode == 401;
      return Card(child: ListTile(
      leading: const Icon(Icons.error_outline),
      title: Text(label + ' unavailable'),
      subtitle: Text(message),
      trailing: TextButton(onPressed: expired
        ? () => Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false)
        : refresh, child: Text(expired ? 'Sign in' : 'Retry'))));
    }
    return const Center(child: Padding(padding: EdgeInsets.all(24),
      child: CircularProgressIndicator()));
  }

  Widget _metric(String label, Object? value, {IconData icon = Icons.insights_outlined,
    VoidCallback? onTap}) {
    final viewport = MediaQuery.sizeOf(context).width;
    final available = viewport >= 1024
        ? viewport - (sidebarExpanded ? 252 : 76) - 40 : viewport - 40;
    final columns = available >= 1000 ? 4 : available >= 630 ? 3 : 2;
    final width = (available - (columns - 1) * 12) / columns;
    return SizedBox(width: width, child: Card(child: InkWell(
      borderRadius: BorderRadius.circular(20), onTap: onTap,
      child: Padding(padding: const EdgeInsets.all(17), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(padding: const EdgeInsets.all(9), decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: Theme.of(context).colorScheme.primary, size: 22)),
          const SizedBox(height: 14),
          Text(value?.toString() ?? 'Unavailable',
            style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ])),
    )));
  }

  Widget _monthlyChart(Map months) {
    if (months.isEmpty) {
      return const Card(child: ListTile(title: Text('No dated registration records yet')));
    }
    final entries = months.entries.toList()..sort((a, b) => a.key.toString().compareTo(b.key.toString()));
    final peak = entries.fold<int>(1, (max, item) => math.max(max, (item.value as num).toInt()));
    return Card(child: Padding(padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(
        crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final item in entries) SizedBox(width: 85, child: Column(
            mainAxisSize: MainAxisSize.min, children: [
              Text(item.value.toString()), const SizedBox(height: 6),
              SizedBox(height: 100, child: Align(alignment: Alignment.bottomCenter,
                child: Container(width: 42, height: 100 * (item.value as num).toDouble() / peak,
                  decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(8)))))),
              const SizedBox(height: 8), Text(item.key.toString(), style: Theme.of(context).textTheme.bodySmall),
            ])),
        ]))));
  }

  Widget _distributionChart(Map values) {
    if (values.isEmpty) return const Card(child: ListTile(title: Text('No records for this distribution')));
    final peak = values.values.fold<int>(1, (max, value) => math.max(max, (value as num).toInt()));
    return Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(children: [
      for (final entry in values.entries) Padding(padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          SizedBox(width: 132, child: Text(entry.key.toString().replaceAll('_', ' '),
            overflow: TextOverflow.ellipsis)),
          Expanded(child: LinearProgressIndicator(value: (entry.value as num).toDouble() / peak,
            minHeight: 10, borderRadius: BorderRadius.circular(8))),
          const SizedBox(width: 12), Text(entry.value.toString()),
        ])),
    ])));
  }

  Widget _dashboard() => ListView(padding: const EdgeInsets.all(20), children: [
    _header('Welcome back, Admin', 'CocoMart management overview · ${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}',
      Icons.admin_panel_settings_outlined),
    const SizedBox(height: 20),
    FutureBuilder<Map<String, dynamic>>(future: summary, builder: (context, snapshot) {
      if (!snapshot.hasData) return _loadingOrError(snapshot, 'Dashboard');
      final data = snapshot.data!;
      final roles = (data['users_by_role'] as Map?) ?? {};
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('At a glance', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 12, children: [
          _metric('Registered users', data['total_users'], icon: Icons.people_outline,
            onTap: () => select(1)),
          _metric('Active accounts', data['active_accounts'], icon: Icons.person_outline,
            onTap: () => select(1)),
          _metric('Pending verification', data['pending_verification_requests'],
            icon: Icons.verified_user_outlined, onTap: () => select(2)),
          _metric('Pending reports', data['pending_reports'], icon: Icons.flag_outlined,
            onTap: () => select(3)),
        ]),
        const SizedBox(height: 24),
        Text('Accounts and marketplace', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 12, children: [
          _metric('Farmers', roles['farmer'], icon: Icons.agriculture_outlined),
          _metric('Buyers', roles['buyer'], icon: Icons.shopping_bag_outlined),
          _metric('Haulers', roles['hauler'], icon: Icons.local_shipping_outlined),
          _metric('Administrators', roles['admin'], icon: Icons.admin_panel_settings_outlined),
          _metric('Email verified', data['email_verified_accounts'], icon: Icons.mark_email_read_outlined),
          _metric('Identity approved', data['identity_verified_accounts'], icon: Icons.verified_outlined),
          _metric('Active products', data['active_product_listings'], icon: Icons.inventory_2_outlined,
            onTap: () => select(5)),
          _metric('Open demands', data['open_buyer_demands'], icon: Icons.shopping_cart_outlined,
            onTap: () => select(6)),
          _metric('Available hauling', data['available_hauling_services'], icon: Icons.local_shipping_outlined,
            onTap: () => select(7)),
          _metric('Resolved reports', data['resolved_reports'], icon: Icons.task_alt_outlined),
          _metric('Suspended', data['suspended_accounts'], icon: Icons.block_outlined),
        ]),
        const SizedBox(height: 24),
        Text('Users by role · includes administrators', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(20), child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center, spacing: 30, runSpacing: 20, children: [
            SizedBox(width: 150, height: 150, child: Stack(alignment: Alignment.center, children: [
              CustomPaint(size: const Size(150, 150), painter: _RoleDonutPainter([
                for (final role in ['farmer', 'buyer', 'hauler', 'admin'])
                  (roles[role] as num?)?.toDouble() ?? 0,
              ], Theme.of(context).colorScheme.outlineVariant)),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${data['total_users'] ?? '—'}', style: Theme.of(context).textTheme.headlineSmall),
                const Text('accounts'),
              ]),
            ])),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final role in ['farmer', 'buyer', 'hauler', 'admin'])
                Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Text(
                  '${role[0].toUpperCase()}${role.substring(1)}: ${roles[role] ?? 'Unavailable'}')),
            ]),
          ]))),
        const SizedBox(height: 24),
        Text('Needs your attention', style: Theme.of(context).textTheme.titleLarge),
        Card(child: Column(children: [
          ListTile(leading: const Icon(Icons.verified_user_outlined),
            title: Text('Verification requests: ' +
              (data['pending_verification_requests'] ?? 0).toString()),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => select(2)),
          ListTile(leading: const Icon(Icons.flag_outlined),
            title: Text('Pending reports: ' + (data['pending_reports'] ?? 0).toString()),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => select(3)),
        ])),
        const SizedBox(height: 24),
        Text('Recent administrative activity', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        FutureBuilder<Map<String, dynamic>>(future: activity, builder: (context, activitySnapshot) {
          if (!activitySnapshot.hasData) return _loadingOrError(activitySnapshot, 'Activity');
          final events = ((activitySnapshot.data!['activities'] as List?) ?? []).take(5).toList();
          if (events.isEmpty) return const Card(child: ListTile(title: Text('No administrative actions recorded yet')));
          return Card(child: Column(children: [for (final event in events)
            ListTile(leading: const Icon(Icons.history),
              title: Text((event['action'] ?? '').toString().replaceAll('_', ' ')),
              subtitle: Text('${event['actor_name'] ?? ''} · ${event['target_id'] ?? ''}'),
              trailing: Text((event['timestamp'] ?? '').toString().split('T').first)),
          ]));
        }),
        const SizedBox(height: 16),
        Text('Registrations by month', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        _monthlyChart((data['registration_by_month'] as Map?) ?? {}),
        if ((data['undated_accounts'] as num? ?? 0) > 0)
          ListTile(leading: const Icon(Icons.event_busy_outlined),
            title: Text('${data['undated_accounts']} legacy account(s) have no reliable registration date')),
      ]);
    }),
  ]);

  Future<void> chooseRole(AccountSummary user) async {
    var role = user.role;
    final selectedRole = await showDialog<String>(context: context,
      builder: (context) => StatefulBuilder(builder: (context, update) => AlertDialog(
        title: const Text('Choose account role'),
        content: DropdownButtonFormField<String>(initialValue: role,
          items: const [
            DropdownMenuItem(value: 'farmer', child: Text('Farmer')),
            DropdownMenuItem(value: 'buyer', child: Text('Buyer')),
            DropdownMenuItem(value: 'hauler', child: Text('Hauler')),
          ], onChanged: (value) => update(() => role = value ?? role)),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: role == user.role ? null : () => Navigator.pop(context, role),
            child: const Text('Continue'))],
      )));
    if (selectedRole != null) await changeRole(user, selectedRole);
  }

  Widget _userActions(AccountSummary user) => PopupMenuButton<String>(
    tooltip: 'Actions for ${user.name}',
    onSelected: (action) {
      if (action == 'details') showDetails(user);
      if (action == 'role') chooseRole(user);
      if (action == 'status') changeStatus(user);
      if (action == 'review') decide(user, 'revoked');
    },
    itemBuilder: (context) => [
      const PopupMenuItem(value: 'details', child: Text('View details')),
      if (user.role != 'admin' && user.email != widget.auth.currentUser?.email)
        const PopupMenuItem(value: 'role', child: Text('Change role')),
      if (user.email != widget.auth.currentUser?.email)
        PopupMenuItem(value: 'status', child: Text(user.accountStatus == 'active' ? 'Suspend account' : 'Reactivate account')),
      if (user.verificationStatus == 'verified')
        const PopupMenuItem(value: 'review', child: Text('Revoke verification')),
    ],
  );

  Widget _desktopUsers(List<AccountSummary> users) {
    final sorted = [...users];
    String field(AccountSummary user) => switch (sortColumn) {
      1 => user.email, 2 => user.role, 3 => emailState(user.emailVerified),
      4 => user.verificationStatus, 5 => user.accountStatus, 6 => user.createdAt,
      _ => user.name,
    };
    sorted.sort((a, b) => sortAscending ? field(a).compareTo(field(b)) : field(b).compareTo(field(a)));
    const pageSize = 10;
    final maxPage = sorted.isEmpty ? 0 : (sorted.length - 1) ~/ pageSize;
    final currentPage = userPage > maxPage ? maxPage : userPage;
    final page = sorted.skip(currentPage * pageSize).take(pageSize).toList();
    DataColumn column(String title, int index) => DataColumn(label: Text(title),
      onSort: (_, ascending) => setState(() { sortColumn = index; sortAscending = ascending; userPage = 0; }));
    return Card(child: Column(children: [
      SingleChildScrollView(scrollDirection: Axis.horizontal, child: DataTable(
        sortColumnIndex: sortColumn, sortAscending: sortAscending,
        headingRowColor: WidgetStatePropertyAll(Theme.of(context).colorScheme.primary.withValues(alpha: 0.08)),
        columns: [column('User', 0), column('Email', 1), column('Role', 2),
          column('Email status', 3), column('Identity', 4), column('Account', 5),
          column('Registered', 6), const DataColumn(label: Text('Actions'))],
        rows: [for (final user in page) DataRow(cells: [
          DataCell(Row(children: [CircleAvatar(radius: 15, child: Text(user.name.isEmpty ? '?' : user.name[0].toUpperCase())),
            const SizedBox(width: 9), Text(user.name)])),
          DataCell(Text(user.email)), DataCell(Text(user.role)),
          DataCell(statusPill(emailState(user.emailVerified),
            user.emailVerified == true ? leaf : user.emailVerified == false ? Colors.orange.shade800 : Colors.grey)),
          DataCell(statusPill(user.verificationStatus.replaceAll('_', ' '),
            user.verificationStatus == 'verified' ? leaf :
              user.verificationStatus == 'rejected' || user.verificationStatus == 'revoked'
                ? Colors.red.shade700 : Colors.orange.shade800)),
          DataCell(statusPill(user.accountStatus,
            user.accountStatus == 'active' ? leaf : Colors.red.shade700)),
          DataCell(Text(user.createdAt.isEmpty ? 'Undated' : user.createdAt.split('T').first)),
          DataCell(_userActions(user)),
        ])],
      )),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: Row(children: [
        Text('${sorted.length} results'), const Spacer(),
        IconButton(onPressed: currentPage > 0 ? () => setState(() => userPage--) : null,
          icon: const Icon(Icons.chevron_left), tooltip: 'Previous page'),
        Text('Page ${currentPage + 1} of ${maxPage + 1}'),
        IconButton(onPressed: currentPage < maxPage ? () => setState(() => userPage++) : null,
          icon: const Icon(Icons.chevron_right), tooltip: 'Next page'),
      ])),
    ]));
  }

  Widget _mobileUser(AccountSummary user) => Card(child: Padding(
    padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [CircleAvatar(child: Text(user.name.isEmpty ? '?' : user.name[0].toUpperCase())),
        const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text(user.name, style: Theme.of(context).textTheme.titleMedium), Text(user.email,
            overflow: TextOverflow.ellipsis)])), _userActions(user)]),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 6, children: [
        statusPill(user.role, forest),
        statusPill(user.accountStatus, user.accountStatus == 'active' ? leaf : Colors.red.shade700),
        statusPill('Email ${emailState(user.emailVerified).toLowerCase()}',
          user.emailVerified == true ? leaf : Colors.orange.shade800),
        statusPill('Identity: ${user.verificationStatus.replaceAll('_', ' ')}',
          user.verificationStatus == 'verified' ? leaf : Colors.orange.shade800),
      ]),
      Text(user.createdAt.isEmpty ? 'Registration date unavailable' : 'Joined ${user.createdAt.split('T').first}'),
    ])));

  Widget _users() => ListView(padding: const EdgeInsets.all(20), children: [
    _header('Registered accounts', 'Search and review account access and legitimacy.',
      Icons.people_outline),
    const SizedBox(height: 16),
    TextField(controller: searchController, focusNode: userSearchFocus,
      decoration: const InputDecoration(labelText: 'Search name, email, or user ID',
      prefixIcon: Icon(Icons.search)), onChanged: (value) => setState(() {
        search = value.toLowerCase(); userPage = 0;
      })),
    const SizedBox(height: 12),
    Wrap(spacing: 16, children: [
      DropdownButton<String>(value: roleFilter, items: const [
        DropdownMenuItem(value: 'all', child: Text('All roles')),
        DropdownMenuItem(value: 'farmer', child: Text('Farmers')),
        DropdownMenuItem(value: 'buyer', child: Text('Buyers')),
        DropdownMenuItem(value: 'hauler', child: Text('Haulers')),
        DropdownMenuItem(value: 'admin', child: Text('Administrators')),
      ], onChanged: (value) => setState(() => roleFilter = value ?? 'all')),
      DropdownButton<String>(value: statusFilter, items: const [
        DropdownMenuItem(value: 'all', child: Text('All statuses')),
        DropdownMenuItem(value: 'active', child: Text('Active')),
        DropdownMenuItem(value: 'suspended', child: Text('Suspended')),
      ], onChanged: (value) => setState(() => statusFilter = value ?? 'all')),
      SizedBox(width: MediaQuery.sizeOf(context).width > 340 ? 300 : MediaQuery.sizeOf(context).width - 40,
        child: DropdownButton<String>(isExpanded: true, value: verificationFilter, items: const [
        DropdownMenuItem(value: 'all', child: Text('All identity statuses')),
        DropdownMenuItem(value: 'unverified', child: Text('Not submitted')),
        DropdownMenuItem(value: 'pending', child: Text('Pending review')),
        DropdownMenuItem(value: 'under_review', child: Text('Under review')),
        DropdownMenuItem(value: 'verified', child: Text('Approved')),
        DropdownMenuItem(value: 'rejected', child: Text('Rejected')),
        DropdownMenuItem(value: 'needs_correction', child: Text('Needs correction')),
        DropdownMenuItem(value: 'revoked', child: Text('Revoked')),
      ], onChanged: (value) => setState(() => verificationFilter = value ?? 'all'))),
      DropdownButton<String>(value: emailFilter, items: const [
        DropdownMenuItem(value: 'all', child: Text('All email statuses')),
        DropdownMenuItem(value: 'verified', child: Text('Email verified')),
        DropdownMenuItem(value: 'unverified', child: Text('Email unverified')),
        DropdownMenuItem(value: 'unknown', child: Text('Email unknown')),
      ], onChanged: (value) => setState(() => emailFilter = value ?? 'all')),
    ]),
    Align(alignment: Alignment.centerLeft, child: TextButton.icon(
      onPressed: () { searchController.clear(); setState(() {
        search = ''; roleFilter = 'all'; statusFilter = 'all';
        verificationFilter = 'all'; emailFilter = 'all'; userPage = 0;
      }); }, icon: const Icon(Icons.filter_alt_off_outlined), label: const Text('Clear filters'))),
    FutureBuilder<List<AccountSummary>>(future: accounts, builder: (context, snapshot) {
      if (!snapshot.hasData) return _loadingOrError(snapshot, 'Accounts');
      final visible = snapshot.data!.where((user) =>
        (search.isEmpty || user.name.toLowerCase().contains(search) ||
          user.email.toLowerCase().contains(search) || user.id.toLowerCase().contains(search)) &&
        (roleFilter == 'all' || user.role == roleFilter) &&
        (statusFilter == 'all' || user.accountStatus == statusFilter) &&
        (verificationFilter == 'all' || user.verificationStatus == verificationFilter) &&
        (emailFilter == 'all' || (emailFilter == 'unknown' ? user.emailVerified == null
          : user.emailVerified == (emailFilter == 'verified')))).toList();
      if (visible.isEmpty) return const Card(child: ListTile(title: Text('No matching accounts')));
      return MediaQuery.sizeOf(context).width >= 1024
        ? _desktopUsers(visible)
        : Column(children: [for (final user in visible) Padding(
            padding: const EdgeInsets.only(bottom: 10), child: _mobileUser(user))]);
    }),
  ]);

  Widget _verifications() => ListView(padding: const EdgeInsets.all(20), children: [
    _header('Verification center', 'Email ownership and administrator identity review are separate.',
      Icons.verified_user_outlined),
    const SizedBox(height: 18),
    TextField(decoration: const InputDecoration(labelText: 'Search applicant name or email',
      prefixIcon: Icon(Icons.search)),
      onChanged: (value) => setState(() => verificationSearch = value.toLowerCase())),
    const SizedBox(height: 12),
    Wrap(spacing: 8, runSpacing: 8, children: [
      for (final entry in <(String, String)>[
        ('pending', 'Pending'), ('under_review', 'Under review'),
        ('verified', 'Approved'), ('rejected', 'Rejected'),
        ('needs_correction', 'Needs correction'), ('revoked', 'Revoked'),
      ]) ChoiceChip(label: Text(entry.$2), selected: verificationView == entry.$1,
        onSelected: (_) => setState(() => verificationView = entry.$1)),
    ]),
    const SizedBox(height: 18),
    FutureBuilder<List<AccountSummary>>(
      future: verificationView == 'pending' ? pending : accounts,
      builder: (context, snapshot) {
        if (!snapshot.hasData) return _loadingOrError(snapshot, 'Verification requests');
        final items = snapshot.data!.where((user) =>
          (verificationView == 'pending'
            ? user.verificationStatus == 'pending' || user.verificationStatus == 'under_review'
            : user.verificationStatus == verificationView) &&
          (verificationSearch.isEmpty || user.name.toLowerCase().contains(verificationSearch) ||
            user.email.toLowerCase().contains(verificationSearch))).toList();
        if (items.isEmpty) return const Card(child: ListTile(title: Text('No matching verification applications')));
        return Column(children: [for (final user in items) Padding(
          padding: const EdgeInsets.only(bottom: 10), child: Card(child: Padding(
            padding: const EdgeInsets.all(16), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(user.name, style: Theme.of(context).textTheme.titleMedium),
                Text(user.email),
                const SizedBox(height: 8),
                Text('Role: ${user.role} ? Identity: ${user.verificationStatus.replaceAll('_', ' ')}'),
                Text('Email ${emailState(user.emailVerified).toLowerCase()}'),
                if (user.verificationNote.isNotEmpty)
                  Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(user.verificationNote)),
                if (user.verificationStatus == 'pending' || user.verificationStatus == 'under_review')
                  Wrap(spacing: 8, children: [
                    if (user.verificationStatus == 'pending')
                      TextButton(onPressed: () => decide(user, 'under_review'), child: const Text('Review')),
                    TextButton(onPressed: () => decide(user, 'verified'), child: const Text('Approve')),
                    TextButton(onPressed: () => decide(user, 'rejected'), child: const Text('Reject')),
                    TextButton(onPressed: () => decide(user, 'needs_correction'), child: const Text('Request correction')),
                  ]),
                if (user.verificationStatus == 'verified')
                  TextButton(onPressed: () => decide(user, 'revoked'), child: const Text('Revoke verification')),
              ],
            ),
          )),
        )]);
      },
    ),
  ]);

  Widget _reports() => ListView(padding: const EdgeInsets.all(20), children: [
    _header('User reports', 'Review submitted concerns and record private findings.',
      Icons.flag_outlined),
    const SizedBox(height: 16),
    FutureBuilder<Map<String, dynamic>>(future: reports, builder: (context, snapshot) {
      if (!snapshot.hasData) return _loadingOrError(snapshot, 'Reports');
      final items = ((snapshot.data!['reports'] as List?) ?? []).cast<Map<String, dynamic>>();
      if (items.isEmpty) return const Card(child: ListTile(title: Text('No reports submitted')));
      return Column(children: [for (final item in items) Card(child: Padding(
        padding: const EdgeInsets.all(14), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text((item['listing_title'] ?? 'Listing').toString() + ' · ' +
              (item['category'] ?? 'other').toString(), style: Theme.of(context).textTheme.titleMedium),
            Text((item['description'] ?? '').toString()),
            Text('Status: ' + (item['status'] ?? 'pending').toString()),
            Wrap(spacing: 8, children: [
              TextButton(onPressed: () => decideReport(item, 'under_review'), child: const Text('Review')),
              TextButton(onPressed: () => decideReport(item, 'resolved'), child: const Text('Resolve')),
              TextButton(onPressed: () => decideReport(item, 'dismissed'), child: const Text('Dismiss')),
            ]),
          ],
        )))]);
    }),
  ]);

  Widget _more() => ListView(padding: const EdgeInsets.all(20), children: [
    _header('More', 'Marketplace and monitoring tools for CocoMart.', Icons.grid_view_rounded),
    const SizedBox(height: 20),
    Text('Marketplace listings', style: Theme.of(context).textTheme.titleLarge),
    const SizedBox(height: 8),
    for (final entry in <(int, String, IconData, String)>[
      (5, 'Farmer listings', Icons.agriculture_outlined, 'Review products and moderation'),
      (6, 'Buyer demands', Icons.shopping_bag_outlined, 'Review purchasing requests'),
      (7, 'Hauling services', Icons.local_shipping_outlined, 'Review transport offers'),
      (8, 'Location and mapping', Icons.map_outlined, 'Explore approximate saved positions'),
    ]) Padding(padding: const EdgeInsets.only(bottom: 8), child: Card(child: ListTile(
      leading: Icon(entry.$3), title: Text(entry.$2), subtitle: Text(entry.$4),
      trailing: const Icon(Icons.chevron_right), onTap: () => select(entry.$1),
    ))),
    const SizedBox(height: 20),
    Text('Monitoring', style: Theme.of(context).textTheme.titleLarge),
    const SizedBox(height: 8),
    for (final entry in <(int, String, IconData, String)>[
      (9, 'Reports and analytics', Icons.bar_chart_rounded, 'Actual system distributions'),
      (10, 'Administrative activity', Icons.history, 'Recorded administrator actions'),
      (11, 'System health', Icons.monitor_heart_outlined, 'API, HBase, and email configuration'),
      (12, 'Security center', Icons.security_outlined, 'Account events and security concerns'),
    ]) Padding(padding: const EdgeInsets.only(bottom: 8), child: Card(child: ListTile(
      leading: Icon(entry.$3), title: Text(entry.$2), subtitle: Text(entry.$4),
      trailing: const Icon(Icons.chevron_right), onTap: () => select(entry.$1),
    ))),
  ]);

  Widget _listingPage(String kind, String title, IconData icon) => ListView(
    padding: const EdgeInsets.all(24), children: [
    _header(title, 'Review saved listings and record moderation decisions.', icon),
    const SizedBox(height: 20),
    TextField(decoration: const InputDecoration(labelText: 'Search listing or owner',
      prefixIcon: Icon(Icons.search)), onChanged: (value) => setState(() => listingQuery = value.toLowerCase())),
    const SizedBox(height: 18),
    FutureBuilder<Map<String, dynamic>>(future: listings, builder: (context, snapshot) {
      if (!snapshot.hasData) return _loadingOrError(snapshot, title);
      final all = ((snapshot.data!['listings'] as List?) ?? []).cast<Map<String, dynamic>>();
      final items = all.where((item) => item['type'] == kind &&
        (listingQuery.isEmpty || (item['title'] ?? '').toString().toLowerCase().contains(listingQuery) ||
        (item['owner_name'] ?? '').toString().toLowerCase().contains(listingQuery))).toList();
      if (items.isEmpty) return Card(child: ListTile(title: Text('No $title found')));
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${items.length} result${items.length == 1 ? '' : 's'}'),
        const SizedBox(height: 8),
        for (final item in items) Padding(padding: const EdgeInsets.only(bottom: 10),
          child: Card(child: ListTile(
            title: Text((item['title'] ?? '').toString()),
            subtitle: Text('${item['owner_name'] ?? 'Unknown owner'} · ${item['status'] ?? 'Unknown status'} · Reports: ${item['report_count'] ?? 0}'),
            trailing: TextButton(onPressed: () => moderate(item),
              child: Text(item['moderation_status'] == 'inactive' ? 'Restore' : 'Deactivate')),
          ))),
      ]);
    }),
  ]);

  Widget _activityPage() => ListView(padding: const EdgeInsets.all(24), children: [
    _header('Administrative activity', 'Actions saved to the HBase audit trail.', Icons.history),
    const SizedBox(height: 20),
    TextField(decoration: const InputDecoration(labelText: 'Search action or administrator',
      prefixIcon: Icon(Icons.search)), onChanged: (value) => setState(() => activityQuery = value.toLowerCase())),
    const SizedBox(height: 16),
    FutureBuilder<Map<String, dynamic>>(future: activity, builder: (context, snapshot) {
      if (!snapshot.hasData) return _loadingOrError(snapshot, 'Activity');
      final all = ((snapshot.data!['activities'] as List?) ?? []).cast<Map<String, dynamic>>();
      final items = all.where((item) => activityQuery.isEmpty ||
        ['action', 'actor_name', 'target_id'].any((key) =>
          (item[key] ?? '').toString().toLowerCase().contains(activityQuery))).toList();
      if (items.isEmpty) return const Card(child: ListTile(title: Text('No administrative actions found')));
      return Column(children: [for (final item in items) Padding(padding: const EdgeInsets.only(bottom: 10),
        child: Card(child: ListTile(
          leading: const Icon(Icons.fact_check_outlined),
          title: Text((item['action'] ?? '').toString().replaceAll('_', ' ')),
          subtitle: Text('${item['actor_name'] ?? ''} · ${item['target_id'] ?? ''}\n${item['reason'] ?? ''}'),
          trailing: Text((item['timestamp'] ?? '').toString().split('T').first),
        )))]);
    }),
  ]);

  Widget _healthPage() => ListView(padding: const EdgeInsets.all(24), children: [
    _header('System health', 'Current backend dependency checks.', Icons.monitor_heart_outlined),
    const SizedBox(height: 20),
    FutureBuilder<Map<String, dynamic>>(future: health, builder: (context, snapshot) {
      if (!snapshot.hasData) return _loadingOrError(snapshot, 'System health');
      final state = snapshot.data!;
      return Card(child: Column(children: [
        ListTile(leading: const Icon(Icons.cloud_done_outlined), title: const Text('Flask API'),
          trailing: Text((state['api'] ?? 'unknown').toString())),
        ListTile(leading: const Icon(Icons.storage_outlined), title: const Text('HBase'),
          trailing: Text((state['hbase'] ?? 'unknown').toString())),
        ListTile(leading: const Icon(Icons.mail_outline), title: const Text('Email configuration'),
          subtitle: const Text('Configuration does not confirm delivery'),
          trailing: Text((state['email'] ?? 'unknown').toString())),
        ListTile(title: Text('Checked: ${state['checked_at'] ?? 'unknown'}')),
      ]));
    }),
  ]);

  Widget _securityPage() => ListView(padding: const EdgeInsets.all(24), children: [
    _header('Security center', 'Review recorded account events and reported concerns.', Icons.security_outlined),
    const SizedBox(height: 16),
    const Text('Event history is limited to the 500 most recent audit records. Failed sign-ins are recorded without passwords.'),
    const SizedBox(height: 20),
    Text('Security concerns', style: Theme.of(context).textTheme.titleLarge),
    FutureBuilder<Map<String, dynamic>>(future: reports, builder: (context, snapshot) {
      if (!snapshot.hasData) return _loadingOrError(snapshot, 'Security reports');
      final items = ((snapshot.data!['reports'] as List?) ?? [])
        .cast<Map<String, dynamic>>()
        .where((item) => item['report_type'] == 'security_incident').toList();
      if (items.isEmpty) return const Card(child: ListTile(title: Text('No security concerns submitted')));
      return Column(children: [for (final item in items) Card(child: ListTile(
        leading: const Icon(Icons.report_outlined),
        title: Text((item['status'] ?? 'pending').toString()),
        subtitle: Text('${item['reporter_email'] ?? ''}\n${item['description'] ?? ''}'),
        trailing: TextButton(onPressed: () => select(3), child: const Text('Review')),
      ))]);
    }),
    const SizedBox(height: 20),
    Text('Account and session events', style: Theme.of(context).textTheme.titleLarge),
    FutureBuilder<Map<String, dynamic>>(future: activity, builder: (context, snapshot) {
      if (!snapshot.hasData) return _loadingOrError(snapshot, 'Security events');
      final all = ((snapshot.data!['activities'] as List?) ?? [])
        .cast<Map<String, dynamic>>();
      final cutoff = DateTime.now().toUtc().subtract(const Duration(hours: 1));
      final failures = <String, int>{};
      for (final event in all) {
        final when = DateTime.tryParse((event['timestamp'] ?? '').toString());
        if (event['action'] == 'login_failed' && when != null && when.isAfter(cutoff)) {
          final email = (event['actor_email'] ?? '').toString();
          failures[email] = (failures[email] ?? 0) + 1;
        }
      }
      final repeated = failures.entries.where((entry) => entry.value >= 5).toList();
      final items = all
        .where((item) => ['login_', 'password_', 'account_', 'logout', 'security_']
          .any((prefix) => (item['action'] ?? '').toString().startsWith(prefix))).toList();
      if (items.isEmpty) return const Card(child: ListTile(title: Text('No account events recorded')));
      return Column(children: [
        for (final entry in repeated) Card(child: ListTile(
          leading: const Icon(Icons.warning_amber_outlined),
          title: const Text('Repeated failed sign-ins to review'),
          subtitle: Text('${entry.key} · ${entry.value} attempts in the past hour'),
        )),
        for (final item in items) Card(child: ListTile(
        leading: const Icon(Icons.shield_outlined),
        title: Text((item['action'] ?? '').toString().replaceAll('_', ' ')),
        subtitle: Text('${item['actor_email'] ?? ''}  ${item['timestamp'] ?? ''}'),
      ))]);
    }),
  ]);

  Widget _analyticsPage() => ListView(padding: const EdgeInsets.all(24), children: [
    _header('Reports and analytics', 'Saved account, marketplace, and complaint totals.', Icons.bar_chart_rounded),
    const SizedBox(height: 20),
    FutureBuilder<Map<String, dynamic>>(future: summary, builder: (context, snapshot) {
      if (!snapshot.hasData) return _loadingOrError(snapshot, 'Analytics');
      final data = snapshot.data!;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final group in <(String, String)>[
          ('Users by role', 'users_by_role'), ('Identity status', 'verification_by_status'),
          ('Listings by type', 'listings_by_type'), ('Reports by category', 'reports_by_category'),
        ]) ...[
          Text(group.$1, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          _distributionChart((data[group.$2] as Map?) ?? {}),
          const SizedBox(height: 20),
        ],
      ]);
    }),
  ]);

  Widget _locationPage() => ListView(padding: const EdgeInsets.all(24), children: [
    _header('Location and mapping', 'Authorized public marketplace coverage and location reports.', Icons.map_outlined),
    const SizedBox(height: 14),
    OutlinedButton.icon(onPressed: () => Navigator.pushNamed(context, '/locations'),
      icon: const Icon(Icons.open_in_new), label: const Text('Explore nearby map')),
    FutureBuilder<Map<String, dynamic>>(future: locationReview, builder: (context, snapshot) {
      if (!snapshot.hasData) return _loadingOrError(snapshot, 'Locations');
      final data = snapshot.data!;
      final all = (data['locations'] as List).cast<Map<String, dynamic>>();
      final shown = all.where((item) =>
        (mapRole == 'all' || item['role'] == mapRole) &&
        (mapVerification == 'all' || item['verification_status'] == mapVerification) &&
        (mapArea.isEmpty || '${item['municipality']} ${item['barangay']}'.toLowerCase()
          .contains(mapArea.toLowerCase()))).toList();
      final reports = (data['incorrect_location_reports'] as List).cast<Map<String, dynamic>>();
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${data['total']} shared marketplace locations',
          style: Theme.of(context).textTheme.titleLarge),
        Wrap(spacing: 8, children: [
          for (final role in ['all', 'farmer', 'buyer', 'hauler'])
            ChoiceChip(label: Text(role), selected: mapRole == role,
              onSelected: (_) => setState(() => mapRole = role)),
          for (final status in ['all', 'verified', 'unverified'])
            ChoiceChip(label: Text(status == 'all' ? 'Any verification' : status),
              selected: mapVerification == status,
              onSelected: (_) => setState(() => mapVerification = status)),
        ]),
        TextField(decoration: const InputDecoration(labelText: 'Filter municipality or barangay'),
          onChanged: (value) => setState(() => mapArea = value)),
        if (shown.isEmpty) const ListTile(title: Text('No shared locations match these filters.')),
        for (final item in shown) Card(child: ListTile(
          title: Text(item['name']?.toString() ?? 'Member'),
          subtitle: Text('${item['role']} · ${item['municipality']} ${item['barangay']} · ${item['verification_status']}'),
          trailing: Text((item['location'] as Map)['visibility'].toString()))),
        const SizedBox(height: 14),
        Text('Incorrect location reports: ${reports.length}',
          style: Theme.of(context).textTheme.titleLarge),
        for (final report in reports) Card(child: ListTile(
          title: Text(report['listing_title']?.toString() ?? 'Location report'),
          subtitle: Text('${report['status']} · ${report['description']}'),
          onTap: () => select(3))),
      ]);
    }),
  ]);

  Widget _page() => switch (selected) {
    1 => _users(),
    2 => _verifications(),
    3 => _reports(),
    4 => _more(),
    5 => _listingPage('product', 'Farmer listings', Icons.agriculture_outlined),
    6 => _listingPage('demand', 'Buyer demands', Icons.shopping_bag_outlined),
    7 => _listingPage('hauling', 'Hauling services', Icons.local_shipping_outlined),
    8 => _locationPage(),
    9 => _analyticsPage(),
    10 => _activityPage(),
    11 => _healthPage(),
    12 => _securityPage(),
    _ => _dashboard(),
  };

  String _pageTitle() => switch (selected) {
    1 => 'All users', 2 => 'Verification center', 3 => 'User reports',
    4 => 'More', 5 => 'Farmer listings', 6 => 'Buyer demands',
    7 => 'Hauling services', 8 => 'Location and mapping',
    9 => 'Reports and analytics', 10 => 'Activity logs',
    11 => 'System health', 12 => 'Security center', _ => 'Dashboard',
  };

  Widget _sideGroup(String title) => sidebarExpanded
    ? Padding(padding: const EdgeInsets.fromLTRB(18, 20, 12, 6),
        child: Text(title.toUpperCase(), style: const TextStyle(color: Color(0xFFA9E7BD),
          fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2)))
    : const SizedBox(height: 16);

  Widget _sideItem(String title, IconData icon, int index) {
    final active = selected == index;
    final item = Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(color: active ? Colors.white.withValues(alpha: 0.17) : Colors.transparent,
        borderRadius: BorderRadius.circular(13), child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () => select(index),
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [Icon(icon, size: 21, color: active ? lime : Colors.white70),
              if (sidebarExpanded) ...[const SizedBox(width: 13),
                Expanded(child: Text(title, style: TextStyle(color: Colors.white,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500)))],
            ])),
        )));
    return sidebarExpanded ? item : Tooltip(message: title, child: item);
  }

  Widget _desktopSidebar() => AnimatedContainer(duration: const Duration(milliseconds: 180),
    width: sidebarExpanded ? 252 : 76,
    decoration: const BoxDecoration(gradient: brandGradient),
    child: SafeArea(child: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 20, 10, 8), child: Row(children: [
        const Icon(Icons.eco_rounded, color: lime, size: 30),
        if (sidebarExpanded) ...[const SizedBox(width: 10),
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('CocoMart', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
            Text('ADMINISTRATOR PORTAL', style: TextStyle(color: Color(0xFFBCE7C7), fontSize: 10,
              letterSpacing: 0.9)),
          ]))],
      ])),
      Align(alignment: Alignment.centerRight, child: IconButton(
        tooltip: sidebarExpanded ? 'Collapse sidebar' : 'Expand sidebar',
        onPressed: () => setState(() => sidebarExpanded = !sidebarExpanded),
        icon: Icon(sidebarExpanded ? Icons.chevron_left : Icons.chevron_right, color: Colors.white))),
      Expanded(child: ListView(children: [
        _sideGroup('Overview'), _sideItem('Dashboard', Icons.dashboard_outlined, 0),
        _sideGroup('User management'), _sideItem('All users', Icons.people_outline, 1),
        _sideItem('Verification center', Icons.verified_user_outlined, 2),
        _sideGroup('Marketplace'), _sideItem('Farmer listings', Icons.agriculture_outlined, 5),
        _sideItem('Buyer demands', Icons.shopping_bag_outlined, 6),
        _sideItem('Hauling services', Icons.local_shipping_outlined, 7),
        _sideItem('Location and mapping', Icons.map_outlined, 8),
        _sideGroup('Monitoring'), _sideItem('User reports', Icons.flag_outlined, 3),
        _sideItem('Reports and analytics', Icons.bar_chart_rounded, 9),
        _sideItem('Activity logs', Icons.history, 10),
        _sideItem('System health', Icons.monitor_heart_outlined, 11),
        _sideItem('Security center', Icons.security_outlined, 12),
      ])),
      const Divider(color: Colors.white24),
      ListTile(leading: const Icon(Icons.person_outline, color: Colors.white),
        title: sidebarExpanded ? const Text('Settings', style: TextStyle(color: Colors.white)) : null,
        onTap: () => Navigator.pushNamed(context, '/profile')),
      ListTile(leading: const Icon(Icons.logout, color: Colors.white),
        title: sidebarExpanded ? const Text('Logout', style: TextStyle(color: Colors.white)) : null,
        onTap: widget.onLogout),
      const SizedBox(height: 8),
    ])));

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width >= 1024;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: desktop ? 72 : 56,
        leading: !desktop && selected > 4 ? IconButton(
          onPressed: () => select(4),
          icon: const Icon(Icons.arrow_back), tooltip: 'Back to More') : null,
        title: desktop ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('COCOMART  /  ADMINISTRATOR', style: Theme.of(context).textTheme.labelSmall),
          Text(_pageTitle(), style: Theme.of(context).textTheme.titleLarge),
        ]) : Text(selected > 4 ? _pageTitle() : 'Admin'), actions: [
        if (desktop) SizedBox(width: 210, child: TextField(
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search),
            hintText: 'Search users', isDense: true),
          onSubmitted: (value) { select(1); setState(() { search = value.toLowerCase(); searchController.text = value; }); },
        )),
        NotificationBell(auth: widget.auth, desktop: desktop),
        IconButton(onPressed: toggleTheme, tooltip: 'Toggle theme',
          icon: const Icon(Icons.brightness_6_outlined)),
        IconButton(onPressed: () => Navigator.pushNamed(context, '/profile'),
          tooltip: 'Profile', icon: const Icon(Icons.person_outline)),
        IconButton(onPressed: refresh, tooltip: 'Refresh', icon: const Icon(Icons.refresh)),
        IconButton(onPressed: widget.onLogout, tooltip: 'Logout',
          icon: const Icon(Icons.logout)),
      ]),
      body: Row(children: [
        if (desktop) _desktopSidebar(),
        Expanded(child: _page()),
      ]),
      bottomNavigationBar: desktop ? null : NavigationBar(
        selectedIndex: selected > 4 ? 4 : selected,
        onDestinationSelected: (index) => select(index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.people_outline), label: 'Users'),
          NavigationDestination(icon: Icon(Icons.verified_user_outlined), label: 'Verify'),
          NavigationDestination(icon: Icon(Icons.flag_outlined), label: 'Reports'),
          NavigationDestination(icon: Icon(Icons.more_horiz), label: 'More'),
        ],
      ),
    );
  }
}
