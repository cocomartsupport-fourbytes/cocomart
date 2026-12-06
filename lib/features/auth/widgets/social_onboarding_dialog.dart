import 'package:flutter/material.dart';
import 'package:copramart/features/auth/services/auth_service.dart';

class SocialOnboardingDialog extends StatefulWidget {
  const SocialOnboardingDialog({super.key, required this.auth, required this.pending});
  final AuthService auth;
  final Map<String, dynamic> pending;

  @override
  State<SocialOnboardingDialog> createState() => _SocialOnboardingDialogState();
}

class _SocialOnboardingDialogState extends State<SocialOnboardingDialog> {
  late final Map<String, TextEditingController> fields;
  String role = 'farmer';
  bool accepted = false;
  bool busy = false;
  bool awaitingCode = false;
  String? error;

  @override
  void initState() {
    super.initState();
    final profile = widget.pending['profile'] as Map<String, dynamic>? ?? {};
    fields = {for (final key in ['name', 'email', 'contact_number', 'province',
      'municipality', 'barangay', 'farm_name', 'products_produced',
      'business_name', 'products_purchased', 'service_name', 'vehicle_types', 'code'])
      key: TextEditingController(text: profile[key]?.toString() ?? '')};
  }

  @override
  void dispose() {
    for (final field in fields.values) { field.dispose(); }
    super.dispose();
  }

  String value(String key) => fields[key]!.text.trim();

  Widget input(String key, String label, {bool required = false,
      bool enabled = true, TextInputType? keyboard}) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(controller: fields[key], enabled: enabled,
      keyboardType: keyboard, decoration: InputDecoration(
        labelText: required ? '$label *' : label, border: const OutlineInputBorder())));

  Future<void> submit() async {
    if (busy) return;
    if (!awaitingCode && (value('name').isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value('email')) || !accepted)) {
      setState(() => error = 'Enter your name and email, then accept the privacy notice.');
      return;
    }
    if (awaitingCode && !RegExp(r'^\d{6}$').hasMatch(value('code'))) {
      setState(() => error = 'Enter the six-digit email code.');
      return;
    }
    setState(() { busy = true; error = null; });
    try {
      if (awaitingCode) {
        await widget.auth.verifySocialRegistration(value('email'), value('code'));
      } else {
        final profile = <String, String>{for (final key in [
          'contact_number', 'province', 'municipality', 'barangay',
          ...switch (role) {
            'buyer' => ['business_name', 'products_purchased'],
            'hauler' => ['service_name', 'vehicle_types'],
            _ => ['farm_name', 'products_produced'],
          }]) key: value(key)};
        final result = await widget.auth.completeSocialRegistration({
          'onboarding_token': widget.pending['onboarding_token'],
          'name': value('name'), 'email': value('email'), 'role': role,
          'profile': profile, 'privacy_accepted': true});
        if (result['email_verification_required'] == true) {
          if (mounted) setState(() => awaitingCode = true);
          return;
        }
      }
      if (mounted) Navigator.pop(context, true);
    } on AuthException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final providerEmailVerified =
        (widget.pending['profile'] as Map<String, dynamic>?)?['email_verified'] == true;
    final pictureUrl = (widget.pending['profile'] as Map<String, dynamic>?)?['picture_url'];
    return AlertDialog(title: Text(awaitingCode ? 'Verify your email' : 'Complete your CocoMart account'),
      content: SizedBox(width: 480, child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
        children: awaitingCode ? [
          Text('We sent a code to ${value('email')}.'), const SizedBox(height: 10),
          input('code', 'Six-digit code', keyboard: TextInputType.number),
        ] : [
          if (pictureUrl is String && pictureUrl.startsWith('https://'))
            Center(child: CircleAvatar(radius: 28, backgroundImage: NetworkImage(pictureUrl))),
          const Text('Choose how you will use CocoMart.'),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(initialValue: role,
            decoration: const InputDecoration(labelText: 'Account type'),
            items: const [DropdownMenuItem(value: 'farmer', child: Text('Farmer / Seller')),
              DropdownMenuItem(value: 'buyer', child: Text('Buyer / Comprador')),
              DropdownMenuItem(value: 'hauler', child: Text('Hauling provider'))],
            onChanged: (value) => setState(() => role = value!)),
          const SizedBox(height: 12),
          input('name', 'Full name', required: true),
          input('email', 'Email address', required: true,
            enabled: !providerEmailVerified, keyboard: TextInputType.emailAddress),
          if (!providerEmailVerified) const Text('We will email a code to confirm this address.'),
          input('contact_number', 'Contact number (optional)', keyboard: TextInputType.phone),
          input('province', 'Province (optional)'),
          input('municipality', 'Municipality or city (optional)'),
          input('barangay', 'Barangay (optional)'),
          if (role == 'farmer') ...[input('farm_name', 'Farm name (optional)'),
            input('products_produced', 'Products produced (optional)')],
          if (role == 'buyer') ...[input('business_name', 'Trading name (optional)'),
            input('products_purchased', 'Products purchased (optional)')],
          if (role == 'hauler') ...[input('service_name', 'Service name (optional)'),
            input('vehicle_types', 'Vehicle types (optional)')],
          const Text('You can add a marketplace pin and other details later in Profile.'),
          TextButton(onPressed: () => Navigator.of(context).pushNamed('/privacy'),
            child: const Text('Read privacy and account safety notice')),
          CheckboxListTile(value: accepted, onChanged: (v) => setState(() => accepted = v ?? false),
            title: const Text('I have read and accept the privacy notice.'),
            controlAffinity: ListTileControlAffinity.leading),
        ]..addAll([
          if (busy) const LinearProgressIndicator(),
          if (error != null) Text(error!, style: TextStyle(
            color: Theme.of(context).colorScheme.error)),
        ])))),
      actions: [TextButton(onPressed: busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel')),
        FilledButton(onPressed: busy ? null : submit,
          child: Text(awaitingCode ? 'Verify and create account' : 'Create account'))]);
  }
}
