import 'package:flutter/material.dart';
import 'package:copramart/core/theme/theme_controller.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/auth/utils/auth_validation.dart';
import 'package:copramart/features/dashboard/screens/edit_profile_page.dart';
import 'package:copramart/features/dashboard/screens/notification_preferences_page.dart';
import 'package:copramart/features/dashboard/widgets/email_verification_dialog.dart';
import 'package:copramart/features/dashboard/widgets/notification_bell.dart';
import 'package:copramart/features/auth/widgets/social_auth_options.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({super.key, required this.auth, required this.onLogout});
  final AuthService auth;
  final VoidCallback onLogout;
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  late Future<Map<String, dynamic>> reports;
  late Future<Map<String, dynamic>> stats;
  late Future<Map<String, dynamic>> authMethods;

  @override
  void initState() {
    super.initState();
    reports = widget.auth.request('/api/reports/mine', authorized: true);
    if (!AuthService.isOffline) {
      stats = widget.auth.request('/api/me/stats', authorized: true);
      authMethods = widget.auth.socialMethods();
    }
  }

  void refreshAuthMethods() {
    if (mounted) setState(() => authMethods = widget.auth.socialMethods());
  }

  Future<void> disconnectSocial(String provider) async {
    final controller = TextEditingController();
    try {
      final password = await showDialog<String>(context: context,
        builder: (dialog) => AlertDialog(title: Text('Disconnect ${provider == 'google' ? 'Google' : 'Facebook'}?'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Confirm your CocoMart password. Your listings and profile will stay here.'),
            TextField(controller: controller, obscureText: true,
              decoration: const InputDecoration(labelText: 'Current password'))]),
          actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialog, controller.text),
              child: const Text('Disconnect'))]));
      if (password == null || password.isEmpty) return;
      await widget.auth.unlinkSocial(provider, password);
      refreshAuthMethods();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${provider == 'google' ? 'Google' : 'Facebook'} disconnected.')));
      }
    } on AuthException catch (e) { showError(e.message); }
    finally { controller.dispose(); }
  }

  Future<void> editProfile() async {
    await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => EditProfilePage(auth: widget.auth)));
    if (mounted) setState(() {});
  }

  Future<void> editNotificationPreferences() async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => NotificationPreferencesPage(auth: widget.auth)));
    if (saved == true && mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Notification preferences saved.')));
    }
  }

  Future<void> submitVerification() async {
    var note = '';
    final submitted = await showDialog<String>(context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, update) =>
        AlertDialog(title: const Text('Request verification'),
          content: SizedBox(width: 440, child: TextField(maxLines: 4, maxLength: 500,
            onChanged: (value) => update(() => note = value),
            decoration: const InputDecoration(labelText: 'Describe your farming, buying, or hauling activity',
              helperText: 'Do not include ID numbers or private documents.'))),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
            FilledButton(onPressed: note.trim().length >= 10
              ? () => Navigator.pop(dialogContext, note.trim()) : null,
              child: const Text('Submit'))])));
    if (submitted == null) return;
    try {
      await widget.auth.request('/api/verification', authorized: true,
        body: {'note': submitted});
      await widget.auth.getMe();
      if (mounted) setState(() {});
    } on AuthException catch (error) { showError(error.message); }
  }

  Future<void> openEmailVerification() async {
    final email = widget.auth.currentUser?.email;
    if (email == null) return;
    final verified = await showDialog<bool>(context: context,
      builder: (_) => EmailVerificationDialog(auth: widget.auth, email: email));
    if (verified == true && mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Email address verified.')));
    }
  }

  Future<void> changePassword() async {
    final form = GlobalKey<FormState>();
    var current = '';
    var next = '';
    final submitted = await showDialog<bool>(context: context,
      builder: (dialogContext) => AlertDialog(title: const Text('Change password'),
        content: SizedBox(width: 420, child: Form(key: form, child: Column(
          mainAxisSize: MainAxisSize.min, children: [
            TextFormField(obscureText: true,
              decoration: const InputDecoration(labelText: 'Current password'),
              validator: (value) => value == null || value.isEmpty ? 'Enter your current password.' : null,
              onSaved: (value) => current = value ?? ''),
            TextFormField(obscureText: true,
              decoration: const InputDecoration(labelText: 'New strong password'),
              validator: validateRegistrationPassword,
              onSaved: (value) => next = value ?? ''),
          ]))),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel')),
          FilledButton(onPressed: () {
            if (form.currentState!.validate()) {
              form.currentState!.save();
              Navigator.pop(dialogContext, true);
            }
          }, child: const Text('Save password'))]));
    if (submitted != true) return;
    try {
      await widget.auth.changePassword(current, next);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Password changed. Other sessions must sign in again.')));
      }
    } on AuthException catch (error) { showError(error.message); }
  }

  Future<void> reportIncident() async {
    var description = '';
    final submitted = await showDialog<String>(context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, update) =>
        AlertDialog(title: const Text('Report a security concern'),
          content: SizedBox(width: 440, child: TextField(maxLines: 5, maxLength: 1000,
            decoration: const InputDecoration(labelText: 'Describe what happened',
              helperText: 'Do not include passwords or verification codes.'),
            onChanged: (value) => update(() => description = value))),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel')),
            FilledButton(onPressed: description.trim().length >= 10
              ? () => Navigator.pop(dialogContext, description.trim()) : null,
              child: const Text('Send report'))])));
    if (submitted == null) return;
    try {
      await widget.auth.request('/api/security/incidents', authorized: true,
        body: {'description': submitted});
      if (mounted) {
        setState(() => reports = widget.auth.request('/api/reports/mine', authorized: true));
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Security concern sent to the administrator.')));
      }
    } on AuthException catch (error) { showError(error.message); }
  }

  void showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  String roleLabel(String? role) => switch (role) {
    'buyer' => 'Buyer / comprador', 'hauler' => 'Hauling provider',
    'admin' => 'Administrator', _ => 'Farmer / seller',
  };

  String photoUrl(AuthUser user, String kind) =>
    '${AuthService.baseUrl}/api/profile-images/${user.profileId}/$kind?v=${user.profile[kind == 'avatar' ? 'profile_photo' : 'cover_photo']}';

  Widget profileHeader(AuthUser? user) {
    final profile = user?.profile ?? {};
    final initials = (profile['display_name']?.isNotEmpty == true
      ? profile['display_name']! : user?.name ?? '?').trim().split(RegExp(r'\s+'))
      .take(2).map((part) => part.isEmpty ? '' : part[0].toUpperCase()).join();
    final avatar = profile['profile_photo']?.isNotEmpty == true && user?.profileId.isNotEmpty == true;
    final cover = profile['cover_photo']?.isNotEmpty == true && user?.profileId.isNotEmpty == true;
    return Card(clipBehavior: Clip.antiAlias, child: Column(children: [
      SizedBox(height: 170, width: double.infinity, child: DecoratedBox(
        decoration: BoxDecoration(gradient: const LinearGradient(
          colors: [Color(0xFF064E3B), Color(0xFF16A34A), Color(0xFF22C55E)]),
          image: cover ? DecorationImage(image: NetworkImage(photoUrl(user!, 'cover')),
            fit: BoxFit.cover) : null),
        child: Align(alignment: Alignment.topRight, child: Padding(
          padding: const EdgeInsets.all(12), child: FilledButton.tonalIcon(
            onPressed: editProfile, icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Change cover')))))),
      Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Transform.translate(offset: const Offset(0, -33), child: CircleAvatar(radius: 45,
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            backgroundImage: avatar ? NetworkImage(photoUrl(user!, 'avatar')) : null,
            child: avatar ? null : Text(initials,
              style: Theme.of(context).textTheme.headlineMedium))),
          Transform.translate(offset: const Offset(0, -20), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(profile['display_name']?.isNotEmpty == true
                ? profile['display_name']! : user?.name ?? 'Account',
                style: Theme.of(context).textTheme.headlineMedium),
              Text(roleLabel(user?.role)),
              if (profile['bio']?.isNotEmpty == true) Padding(padding: const EdgeInsets.only(top: 8),
                child: Text(profile['bio']!)),
              if ([profile['barangay'], profile['municipality'], profile['province']]
                .any((value) => value?.isNotEmpty == true))
                Text([profile['barangay'], profile['municipality'], profile['province']]
                  .where((value) => value?.isNotEmpty == true).join(', ')),
              if (user?.createdAt.isNotEmpty == true)
                Text('Member since ${user!.createdAt.split('T').first}'),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 6, children: [
                Chip(label: Text(user?.emailVerified == true ? 'Email verified' : 'Email not verified'),
                  avatar: Icon(user?.emailVerified == true ? Icons.mark_email_read_outlined : Icons.mail_outline)),
                Chip(label: Text('Identity: ${user?.verificationStatus ?? 'unverified'}'),
                  avatar: const Icon(Icons.verified_user_outlined)),
              ]),
              const SizedBox(height: 10),
              Wrap(spacing: 8, children: [
                FilledButton.icon(onPressed: editProfile, icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit profile')),
                if (user?.profileId.isNotEmpty == true)
                  OutlinedButton.icon(onPressed: () => Navigator.of(context).pushNamed(
                    '/public-profile', arguments: user!.profileId),
                    icon: const Icon(Icons.visibility_outlined), label: const Text('View public profile')),
              ]),
            ])),
        ])),
    ]));
  }

  Widget cardSection(String title, List<Widget> children) => Card(child: Padding(
    padding: const EdgeInsets.all(18), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10), ...children,
      ])));

  Widget profileCompletion(AuthUser? user) {
    final profile = user?.profile ?? {};
    final roleField = switch (user?.role) {
      'buyer' => 'products_purchased',
      'hauler' => 'vehicle_types',
      'admin' => '',
      _ => 'products_produced',
    };
    final keys = ['profile_photo', 'contact_number', 'province', 'bio',
      if (roleField.isNotEmpty) roleField];
    final completed = keys.where((key) => profile[key]?.isNotEmpty == true).length;
    return cardSection('Profile completion', [
      Text('$completed of ${keys.length} optional details added'),
      const SizedBox(height: 8),
      LinearProgressIndicator(value: completed / keys.length),
      const SizedBox(height: 8),
      const Text('Email and identity verification are separate from profile completion.'),
      if (completed < keys.length) TextButton(onPressed: editProfile,
        child: const Text('Complete profile')),
    ]);
  }

  Widget about(AuthUser? user) {
    final profile = user?.profile ?? {};
    final roleKeys = switch (user?.role) {
      'buyer' => ['business_name', 'business_description', 'buyer_type', 'products_purchased', 'purchasing_preferences'],
      'hauler' => ['service_name', 'service_description', 'vehicle_types', 'capacity_note', 'service_areas', 'operating_hours'],
      'admin' => <String>[],
      _ => ['farm_name', 'farm_description', 'products_produced', 'supply_capacity', 'cooperative', 'selling_arrangements'],
    };
    final details = [...['bio', 'province', 'municipality', 'barangay'], ...roleKeys]
      .where((key) => profile[key]?.isNotEmpty == true).toList();
    return cardSection('About ${roleLabel(user?.role)}', [
      if (details.isEmpty) const Text('Add details with Edit profile.'),
      for (final key in details) ListTile(contentPadding: EdgeInsets.zero,
        title: Text(key.replaceAll('_', ' ')), subtitle: Text(profile[key]!)),
    ]);
  }

  Widget statistics(AuthUser? user) {
    if (AuthService.isOffline) return const SizedBox.shrink();
    return FutureBuilder<Map<String, dynamic>>(future: stats, builder: (context, snapshot) {
      if (snapshot.hasError) {
        return cardSection('My activity', [
        const Text('Activity unavailable right now.'),
        TextButton(onPressed: () => setState(() => stats = widget.auth.request(
          '/api/me/stats', authorized: true)), child: const Text('Retry'))]);
      }
      if (!snapshot.hasData) return const LinearProgressIndicator();
      final data = snapshot.data!;
      final isAdmin = user?.role == 'admin';
      final labels = isAdmin ? ['Recent admin actions'] : switch (user?.role) {
        'buyer' => ['My demands', 'Open demands', 'Closed or fulfilled'],
        'hauler' => ['My services', 'Available services', 'Unavailable services'],
        _ => ['My products', 'Available products', 'Marked sold'],
      };
      final values = isAdmin ? [data['total_actions'] ?? 0] :
        [data['total'] ?? 0, data['active'] ?? 0, data['completed'] ?? 0];
      return cardSection('My activity', [Wrap(spacing: 10, runSpacing: 10,
        children: [for (var index = 0; index < labels.length; index++)
          Chip(label: Text('${labels[index]}: ${values[index]}'))]),
        if (isAdmin) const Text('Recent audit events only; not a lifetime total.'),
        if (user?.role == 'farmer') const Text('Marked sold means listing status, not a confirmed transaction.'),
      ]);
    });
  }

  Widget reportsSection() => cardSection('My reports', [
    FutureBuilder<Map<String, dynamic>>(future: reports, builder: (context, snapshot) {
      if (snapshot.hasError) return const Text('Reports are unavailable.');
      if (!snapshot.hasData) return const LinearProgressIndicator();
      final items = (snapshot.data!['reports'] as List).cast<Map<String, dynamic>>();
      if (items.isEmpty) return const Text('No reports submitted.');
      return Column(children: [for (final item in items) ListTile(
        title: Text(item['listing_title']?.toString() ?? 'Report'),
        subtitle: Text('${item['category']} · ${item['status']}'))]);
    }),
  ]);

  Widget settings(AuthUser? user) => Column(children: [
    cardSection('Account security', [
      ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.alternate_email),
        title: const Text('Registered email'), subtitle: Text(user?.email ?? 'Unavailable')),
      if (user?.emailVerified == true && user!.emailVerifiedAt.isNotEmpty)
        Text('Verified on ${user.emailVerifiedAt.split('T').first}'),
      if (!AuthService.isOffline && user?.emailVerified != true)
        OutlinedButton.icon(onPressed: openEmailVerification,
          icon: const Icon(Icons.mark_email_read_outlined), label: const Text('Verify email')),
      ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.lock_reset),
        title: const Text('Change password'), onTap: changePassword),
      if (!AuthService.isOffline) ListTile(contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.report_gmailerrorred_outlined),
        title: const Text('Report a security concern'), onTap: reportIncident),
    ]),
    cardSection('Identity or business verification', [
      Text('Status: ${user?.verificationStatus ?? 'unverified'}'),
      if (user?.verificationReason.isNotEmpty == true) Text(user!.verificationReason),
      if (user?.role != 'admin' && user?.verificationStatus != 'verified' &&
          user?.verificationStatus != 'pending')
        OutlinedButton.icon(onPressed: submitVerification,
          icon: const Icon(Icons.verified_user_outlined), label: const Text('Request review')),
      const Text('Administrator review is separate from email ownership.'),
    ]),
    cardSection('Preferences and privacy', [
      ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.tune),
        title: const Text('Notification preferences'),
        onTap: editNotificationPreferences),
      ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.privacy_tip_outlined),
        title: const Text('Privacy and account safety'),
        onTap: () => Navigator.of(context).pushNamed('/privacy')),
      ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.brightness_6),
        title: const Text('Toggle light or dark theme'), onTap: toggleTheme),
    ]),
    if (!AuthService.isOffline && user?.role != 'admin') cardSection('Connected sign-in accounts', [
      FutureBuilder<Map<String, dynamic>>(future: authMethods, builder: (context, snapshot) {
        if (snapshot.hasError) return const Text('Connected account status is unavailable.');
        if (!snapshot.hasData) return const LinearProgressIndicator();
        final methods = snapshot.data!;
        return Column(children: [
          ListTile(title: const Text('Email and password'),
            trailing: Text(methods['password'] == true ? 'Available' : 'Not set')),
          for (final provider in ['google', 'facebook']) ListTile(
            title: Text(provider == 'google' ? 'Google' : 'Facebook'),
            trailing: methods[provider] == true
              ? TextButton(onPressed: methods['password'] == true
                  ? () => disconnectSocial(provider) : null,
                  child: const Text('Disconnect'))
              : const Text('Not connected')),
          if (methods['password'] != true) const Text(
            'To add or disconnect sign-in methods, set a CocoMart password using Forgot Password after verifying your email.'),
        ]);
      }),
      const Text('Connect a provider with the same email. Confirm your current CocoMart password.'),
      SocialAuthOptions(auth: widget.auth, linkExisting: true,
        onSignedIn: refreshAuthMethods),
    ]),
    const SizedBox(height: 8),
    OutlinedButton.icon(onPressed: widget.onLogout,
      icon: const Icon(Icons.logout), label: const Text('Sign out')),
  ]);

  @override
  Widget build(BuildContext context) {
    final user = widget.auth.currentUser;
    final desktop = MediaQuery.sizeOf(context).width >= 980;
    final main = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      profileHeader(user), const SizedBox(height: 10), profileCompletion(user), statistics(user),
      about(user), reportsSection(),
    ]);
    return Scaffold(
      appBar: AppBar(title: const Text('My profile'), actions: [
        NotificationBell(auth: widget.auth, desktop: desktop),
        IconButton(onPressed: toggleTheme, tooltip: 'Toggle theme',
          icon: const Icon(Icons.brightness_6_outlined)),
      ]),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(18), children: [
        Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1320),
          child: desktop ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 7, child: main), const SizedBox(width: 18),
            Expanded(flex: 4, child: settings(user)),
          ]) : Column(children: [main, settings(user)]))),
      ])),
    );
  }
}
