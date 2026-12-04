import 'package:flutter/material.dart';
import 'package:copramart/core/theme/app_theme.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/auth/widgets/auth_components.dart';
import 'package:copramart/features/auth/utils/auth_validation.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, required this.auth, this.offlineAdminSetup = false});
  final AuthService auth;
  final bool offlineAdminSetup;
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final code = TextEditingController();
  String selectedRole = 'farmer';
  bool loading = false;
  bool emailEdited = false;
  bool awaitingCode = false;
  String pendingEmail = '';
  String? error;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (loading || (!awaitingCode && !form.currentState!.validate())) return;
    if (awaitingCode && !RegExp(r'^[0-9]{6}$').hasMatch(code.text.trim())) {
      setState(() => error = 'Enter the six-digit code from your email.');
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    try {
      if (awaitingCode) {
        await widget.auth.verifyRegistration(pendingEmail, code.text);
      } else if (widget.offlineAdminSetup) {
        await widget.auth.setupOfflineAdmin(name.text, email.text, password.text);
      } else {
        await widget.auth.register(name.text, email.text, password.text,
          role: selectedRole);
      }
      if (mounted) {
        if (!awaitingCode && !AuthService.isOffline && !widget.offlineAdminSetup) {
          setState(() {
            pendingEmail = email.text.trim().toLowerCase();
            awaitingCode = true;
          });
          return;
        }
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(
          SnackBar(content: Text(AuthService.isOffline
              ? 'Account saved on this phone. Please log in.'
              : 'Email confirmed. Account created. Please sign in.')),
        );
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthScreen(
    heading: widget.offlineAdminSetup ? 'Device setup' : 'Create account',
    title: widget.offlineAdminSetup ? 'Device administrator' : awaitingCode ? 'Check your email' : 'Join CocoMart',
    subtitle: widget.offlineAdminSetup
        ? 'Create the first account on this phone to manage local test data.'
        : AuthService.isOffline
            ? 'Create an account stored on this phone for offline use.'
            : awaitingCode ? 'Enter the six-digit code sent to $pendingEmail. Your account is created after confirmation.' : 'Create your market account.',
    onBack: () => Navigator.of(context).pop(),
    child: Form(
      key: form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!awaitingCode) AuthField(
            label: 'Full name',
            hint: 'Your name',
            controller: name,
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Enter your name.' : null,
          ),
          if (!awaitingCode) const SizedBox(height: 18),
          if (!awaitingCode) AuthField(
            label: 'Email address',
            hint: 'farmer@example.com',
            controller: email,
            keyboardType: TextInputType.emailAddress,
            validator: validateEmail,
            onChanged: (_) => setState(() => emailEdited = true),
          ),
          if (!awaitingCode) const SizedBox(height: 7),
          if (!awaitingCode) Text(
            AuthService.isOffline
                ? 'Email is used to sign in on this phone. Email verification requires internet and is unavailable offline.'
                : emailEdited && validateEmail(email.text) == null
                    ? 'Address format looks valid. Inbox ownership is confirmed by code before the account is created.'
                    : 'Use an inbox you can access. We confirm ownership with a six-digit code before creating the account.',
            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          if (!awaitingCode) const SizedBox(height: 18),
          if (!awaitingCode) AuthField(
            label: 'Password',
            hint: 'Create a strong password',
            controller: password,
            obscureText: true,
            validator: validateRegistrationPassword,
          ),
          if (!awaitingCode) const SizedBox(height: 7),
          if (!awaitingCode) Text(
            'At least 12 characters with uppercase, lowercase, a number, and a symbol.',
            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          if (!awaitingCode) const SizedBox(height: 18),
          if (awaitingCode) AuthField(
            label: 'Email code',
            hint: 'Six-digit code',
            controller: code,
            keyboardType: TextInputType.number,
            validator: (v) => v != null && RegExp(r'^[0-9]{6}$').hasMatch(v.trim())
                ? null : 'Enter the six-digit code from your email.',
          ),
          if (awaitingCode) const SizedBox(height: 8),
          if (awaitingCode) TextButton(
            onPressed: loading ? null : () => setState(() { awaitingCode = false; code.clear(); error = null; }),
            child: const Text('Change details or request another code'),
          ),
          if (!awaitingCode && !widget.offlineAdminSetup) const Text(
            'Account type',
            style: TextStyle(
              color: Color(0xFF52675A),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (!awaitingCode && !widget.offlineAdminSetup) const SizedBox(height: 7),
          if (!awaitingCode && !widget.offlineAdminSetup) DropdownButtonFormField<String>(
            initialValue: selectedRole,
            decoration: InputDecoration(
              filled: true,
              fillColor: Theme.of(context).colorScheme.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
            items: const [
              DropdownMenuItem(value: 'farmer', child: Text('Farmer')),
              DropdownMenuItem(value: 'buyer', child: Text('Buyer')),
              DropdownMenuItem(value: 'hauler', child: Text('Hauling provider')),
            ],
            onChanged: loading
                ? null
                : (value) {
                    if (value != null) setState(() => selectedRole = value);
                  },
          ),
          if (error != null) AuthError(message: error!),
          const SizedBox(height: 16),
          AuthButton(
            label: awaitingCode ? 'Confirm email and create account' : widget.offlineAdminSetup ? 'Create device administrator' : AuthService.isOffline ? 'Create account' : 'Send verification code',
            loading: loading,
            onPressed: submit,
          ),
          const SizedBox(height: 24),
          TextButton(
            onPressed: loading ? null : () => Navigator.of(context).pop(),
            child: const Text(
              'Already have an account? Sign in',
              style: TextStyle(color: leaf),
            ),
          ),
        ],
      ),
    ),
  );
}
