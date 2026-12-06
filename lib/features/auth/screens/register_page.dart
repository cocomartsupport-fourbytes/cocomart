import 'package:flutter/material.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/auth/utils/auth_validation.dart';
import 'package:copramart/features/auth/widgets/auth_components.dart';
import 'package:copramart/features/marketplace/screens/location_picker_page.dart';
import 'package:copramart/features/auth/widgets/social_auth_options.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, required this.auth, this.offlineAdminSetup = false});
  final AuthService auth;
  final bool offlineAdminSetup;
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final form = GlobalKey<FormState>();
  final fields = <String, TextEditingController>{
    for (final key in ['first_name', 'last_name', 'email', 'password', 'confirm_password',
      'contact_number', 'farm_name', 'products_produced', 'business_name',
      'products_purchased', 'service_name', 'vehicle_types', 'province',
      'municipality', 'barangay', 'code']) key: TextEditingController(),
  };
  int step = 0;
  String role = 'farmer';
  bool loading = false;
  bool awaitingCode = false;
  bool acceptedNotice = false;
  String? error;
  Map<String, dynamic>? marketplaceLocation;

  TextEditingController field(String key) => fields[key]!;
  String value(String key) => field(key).text.trim();

  @override
  void dispose() {
    for (final controller in fields.values) { controller.dispose(); }
    super.dispose();
  }

  void back() {
    if (loading) return;
    if (awaitingCode) {
      setState(() { awaitingCode = false; step = 4; error = null; });
    } else if (step > 0) {
      setState(() { step--; error = null; });
    } else {
      Navigator.of(context).pop();
    }
  }

  Map<String, String> registrationProfile() {
    final result = <String, String>{
      'first_name': value('first_name'), 'last_name': value('last_name'),
      'contact_number': value('contact_number'),
      'province': value('province'), 'municipality': value('municipality'),
      'barangay': value('barangay'), 'contact_visibility': 'private',
    };
    final keys = switch (role) {
      'buyer' => ['business_name', 'products_purchased'],
      'hauler' => ['service_name', 'vehicle_types'],
      _ => ['farm_name', 'products_produced'],
    };
    for (final key in keys) { result[key] = value(key); }
    return result;
  }

  Future<void> submit() async {
    if (loading) return;
    if (awaitingCode) {
      if (!RegExp(r'^[0-9]{6}$').hasMatch(value('code'))) {
        setState(() => error = 'Enter the six-digit code from your email.');
        return;
      }
    } else if ((step == 0 || step == 2 || step == 3) && !form.currentState!.validate()) {
      return;
    }
    if (!awaitingCode && !widget.offlineAdminSetup && step < 4) {
      setState(() { step++; error = null; });
      return;
    }
    if (!awaitingCode && !widget.offlineAdminSetup && !acceptedNotice) {
      setState(() => error = 'Read and acknowledge the privacy and account safety notice.');
      return;
    }
    setState(() { loading = true; error = null; });
    try {
      if (awaitingCode) {
        await widget.auth.verifyRegistration(value('email'), value('code'));
      } else if (widget.offlineAdminSetup) {
        await widget.auth.setupOfflineAdmin(
          '${value('first_name')} ${value('last_name')}', value('email'), field('password').text);
      } else {
        await widget.auth.register('${value('first_name')} ${value('last_name')}',
          value('email'), field('password').text, role: role,
          profile: registrationProfile(), location: marketplaceLocation);
      }
      if (!mounted) return;
      if (!awaitingCode && !AuthService.isOffline && !widget.offlineAdminSetup) {
        setState(() => awaitingCode = true);
        return;
      }
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: Text(AuthService.isOffline
        ? 'Account saved on this phone. Please sign in.'
        : 'Email confirmed. Account created. Please sign in.')));
    } on AuthException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Widget textInput(String key, String label, {TextInputType? keyboard, int maxLength = 100}) =>
    Padding(padding: const EdgeInsets.only(bottom: 14), child: TextFormField(
      controller: field(key), keyboardType: keyboard, maxLength: maxLength,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      validator: (text) {
        final content = text?.trim() ?? '';
        if (key == 'contact_number' && content.isNotEmpty &&
            !RegExp(r'^[+0-9() -]{7,25}$').hasMatch(content)) {
          return 'Enter a valid contact number.';
        }
        return null;
      }));

  Widget accountStep() => Column(children: [
    AuthField(label: 'First name', hint: 'Your first name', controller: field('first_name'),
      validator: (text) => text == null || text.trim().isEmpty ? 'Enter your first name.' : null),
    const SizedBox(height: 14),
    AuthField(label: 'Last name', hint: 'Your last name', controller: field('last_name'),
      validator: (text) => text == null || text.trim().isEmpty ? 'Enter your last name.' : null),
    const SizedBox(height: 14),
    AuthField(label: 'Email address', hint: 'you@example.com', controller: field('email'),
      keyboardType: TextInputType.emailAddress, validator: validateEmail),
    const SizedBox(height: 6),
    const Text('Use an inbox you can access. We confirm it before creating an online account.'),
    const SizedBox(height: 14),
    AuthField(label: 'Password', hint: 'Create a strong password', controller: field('password'),
      obscureText: true, validator: validateRegistrationPassword),
    const SizedBox(height: 6),
    const Text('At least 12 characters, uppercase, lowercase, number and symbol.'),
    const SizedBox(height: 14),
    AuthField(label: 'Confirm password', hint: 'Enter it again', controller: field('confirm_password'),
      obscureText: true, validator: (text) => text != field('password').text
        ? 'Passwords do not match.' : null),
    if (!widget.offlineAdminSetup) SocialAuthOptions(auth: widget.auth,
      onSignedIn: () {
        if (!mounted) return;
        Navigator.of(context).pushNamedAndRemoveUntil(
          widget.auth.currentUser?.role == 'admin' ? '/admin' : '/home',
          (_) => false);
      }),
  ]);

  Widget roleStep() => Column(children: [
    for (final option in <(String, String, String, IconData)>[
      ('farmer', 'Farmer / Seller', 'Offer coconut and copra products.', Icons.agriculture_outlined),
      ('buyer', 'Buyer / Comprador', 'Post demand and find suppliers.', Icons.shopping_bag_outlined),
      ('hauler', 'Hauling provider', 'Offer transport for the market.', Icons.local_shipping_outlined),
    ]) Padding(padding: const EdgeInsets.only(bottom: 10), child: Card(
      color: role == option.$1 ? Theme.of(context).colorScheme.primaryContainer : null,
      child: ListTile(onTap: () => setState(() {
        if (role != option.$1) marketplaceLocation = null;
        role = option.$1;
      }),
        leading: Icon(option.$4), title: Text(option.$2), subtitle: Text(option.$3),
        trailing: role == option.$1 ? const Icon(Icons.check_circle) : null))),
  ]);

  Widget detailsStep() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    textInput('contact_number', 'Contact number (optional)',
      keyboard: TextInputType.phone, maxLength: 25),
    const Text('Your contact number stays private until you choose to share it in Profile.'),
    const SizedBox(height: 14),
    if (role == 'farmer') ...[
      textInput('farm_name', 'Farm name (optional)'),
      textInput('products_produced', 'Main products (optional)', maxLength: 200),
    ] else if (role == 'buyer') ...[
      textInput('business_name', 'Trading name (optional)'),
      textInput('products_purchased', 'Products purchased (optional)', maxLength: 200),
    ] else ...[
      textInput('service_name', 'Service name (optional)'),
      textInput('vehicle_types', 'Vehicle types (optional)', maxLength: 120),
    ],
    const Text('You can add more information later in your profile.'),
  ]);

  Widget locationStep() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    textInput('province', 'Province (optional)', maxLength: 80),
    textInput('municipality', 'Municipality or city (optional)', maxLength: 80),
    textInput('barangay', 'Barangay (optional)', maxLength: 80),
    if (!AuthService.isOffline) ...[
      OutlinedButton.icon(onPressed: () async {
        final selected = await Navigator.of(context).push<Map<String, dynamic>>(
          MaterialPageRoute(builder: (_) => LocationPickerPage(
            role: role, initial: marketplaceLocation)));
        if (selected != null && mounted) setState(() => marketplaceLocation = selected);
      }, icon: const Icon(Icons.place_outlined),
        label: const Text('Choose marketplace location on map (optional)')),
      if (marketplaceLocation != null) Text(
        'Pin selected: ${marketplaceLocation!['visibility']} · ${marketplaceLocation!['type']}'),
      if (marketplaceLocation != null) TextButton(onPressed: () => setState(() => marketplaceLocation = null),
        child: const Text('Remove selected pin')),
    ],
    const Text('Only an approximate area is shown publicly. Exact home addresses are not requested.'),
  ]);

  Widget reviewStep() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${value('first_name')} ${value('last_name')}',
          style: Theme.of(context).textTheme.titleLarge),
        Text(value('email')),
        const SizedBox(height: 10),
        Text('Account type: ${switch (role) {'buyer' => 'Buyer', 'hauler' => 'Hauling provider', _ => 'Farmer'}}'),
        if (value('contact_number').isNotEmpty) Text('Contact: ${value('contact_number')} (private)'),
        if (value('province').isNotEmpty) Text('Area: ${value('barangay')} ${value('municipality')} ${value('province')}'),
        if (marketplaceLocation != null) Text('Marketplace pin: ${marketplaceLocation!['visibility']} · ${marketplaceLocation!['type']}'),
      ]))),
    const SizedBox(height: 10),
    TextButton(onPressed: () => Navigator.of(context).pushNamed('/privacy'),
      child: const Text('Read privacy and account safety notice')),
    CheckboxListTile(contentPadding: EdgeInsets.zero, value: acceptedNotice,
      onChanged: loading ? null : (value) => setState(() => acceptedNotice = value ?? false),
      title: const Text('I have read the privacy and account safety notice.'),
      controlAffinity: ListTileControlAffinity.leading),
    const Text('We will email a six-digit code. Your online account is created only after confirmation.'),
  ]);

  @override
  Widget build(BuildContext context) {
    final titles = ['Create your account', 'Choose your role', 'Tell us about your work',
      'Your area', 'Review your details'];
    return AuthScreen(
      heading: widget.offlineAdminSetup ? 'Device administrator' : 'Create account',
      title: awaitingCode ? 'Check your email' : widget.offlineAdminSetup
        ? 'Set up this phone' : titles[step],
      subtitle: awaitingCode ? 'Enter the six-digit code sent to ${value('email')}.'
        : widget.offlineAdminSetup ? 'Create the first administrator for local test data.'
        : 'Step ${step + 1} of 5 · ${AuthService.isOffline ? 'Stored on this phone' : 'Shared CocoMart account'}',
      onBack: back,
      child: Form(key: form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!widget.offlineAdminSetup && !awaitingCode) ...[
          LinearProgressIndicator(value: (step + 1) / 5),
          const SizedBox(height: 20),
        ],
        if (awaitingCode) ...[
          AuthField(label: 'Email code', hint: 'Six-digit code', controller: field('code'),
            keyboardType: TextInputType.number, validator: (text) =>
              text != null && RegExp(r'^[0-9]{6}$').hasMatch(text.trim())
                ? null : 'Enter the six-digit code.'),
          TextButton(onPressed: loading ? null : back,
            child: const Text('Change details or request another code')),
        ] else if (step == 0 || widget.offlineAdminSetup) accountStep()
          else if (step == 1) roleStep()
          else if (step == 2) detailsStep()
          else if (step == 3) locationStep()
          else reviewStep(),
        if (error != null) AuthError(message: error!),
        const SizedBox(height: 16),
        AuthButton(label: awaitingCode ? 'Confirm email and create account'
          : widget.offlineAdminSetup ? 'Create device administrator'
          : step == 4 ? AuthService.isOffline ? 'Create account' : 'Send verification code'
          : 'Continue', loading: loading, onPressed: submit),
        if (step > 0 && !awaitingCode) TextButton(onPressed: back,
          child: const Text('Back')),
        const SizedBox(height: 12),
        TextButton(onPressed: loading ? null : () => Navigator.of(context).pop(),
          child: const Text('Already have an account? Sign in')),
      ])),
    );
  }
}
