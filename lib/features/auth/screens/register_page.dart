import 'package:flutter/material.dart';
import 'package:copramart/core/theme/app_theme.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/auth/widgets/auth_components.dart';
import 'package:copramart/features/auth/utils/auth_validation.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, required this.auth});
  final AuthService auth;
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  String selectedRole = 'farmer';
  bool loading = false;
  String? error;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (loading || !form.currentState!.validate()) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      await widget.auth.register(
        name.text,
        email.text,
        password.text,
        role: selectedRole,
      );
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(
          const SnackBar(content: Text('Account created. Please log in.')),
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
    heading: 'Create account',
    title: 'Join CocoMart',
    subtitle: 'Create your market account.',
    onBack: () => Navigator.of(context).pop(),
    child: Form(
      key: form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthField(
            label: 'Full name',
            hint: 'Your name',
            controller: name,
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Enter your name.' : null,
          ),
          const SizedBox(height: 18),
          AuthField(
            label: 'Email address',
            hint: 'farmer@example.com',
            controller: email,
            keyboardType: TextInputType.emailAddress,
            validator: validateEmail,
          ),
          const SizedBox(height: 18),
          AuthField(
            label: 'Password',
            hint: 'At least 8 characters',
            controller: password,
            obscureText: true,
            validator: (v) =>
                v == null || v.length < 8 ? 'Use at least 8 characters.' : null,
          ),
          const SizedBox(height: 18),
          const Text(
            'Account type',
            style: TextStyle(
              color: Color(0xFF52675A),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 7),
          DropdownButtonFormField<String>(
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
            label: 'Create account',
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
