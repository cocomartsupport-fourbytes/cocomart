import 'package:flutter/material.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/auth/widgets/auth_components.dart';
import 'package:copramart/features/auth/utils/auth_validation.dart';
import 'package:copramart/features/auth/widgets/social_auth_options.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.auth});
  final AuthService auth;
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  bool loading = false;
  String? error;

  @override
  void dispose() {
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
      await widget.auth.login(email.text, password.text);
      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          widget.auth.currentUser?.role == 'admin' ? '/admin' : '/home',
          (_) => false,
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
    heading: 'Sign in',
    title: 'Welcome back',
    subtitle: AuthService.isOffline
        ? 'Sign in to an account stored on this phone.'
        : 'Sign in to your CocoMart account.',
    onBack: () => Navigator.of(context).maybePop(),
    child: Form(
      key: form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
            hint: 'Enter your password',
            controller: password,
            obscureText: true,
            onSubmitted: submit,
            validator: (v) =>
                v == null || v.isEmpty ? 'Enter your password.' : null,
          ),
          if (error != null) AuthError(message: error!),
          const SizedBox(height: 16),
          AuthButton(label: 'Sign in', loading: loading, onPressed: submit),
          SocialAuthOptions(auth: widget.auth, onSignedIn: () {
            if (!mounted) return;
            Navigator.of(context).pushNamedAndRemoveUntil(
              widget.auth.currentUser?.role == 'admin' ? '/admin' : '/home',
              (_) => false);
          }),
          const SizedBox(height: 24),
          TextButton(
            onPressed: loading
                ? null
                : () => Navigator.pushNamed(context, '/register'),
            child: Text(
              'New to CocoMart? Create an account',
              style: TextStyle(color: Theme.of(context).colorScheme.primary),
            ),
          ),
          if (!AuthService.isOffline) TextButton(
            onPressed: loading ? null : () => Navigator.pushNamed(context, '/forgot-password'),
            child: const Text('Forgot password?'),
          ),
          if (AuthService.isOffline) FutureBuilder<bool>(
            future: widget.auth.canSetupOfflineAdmin(),
            builder: (context, snapshot) => snapshot.data == true
                ? TextButton(
                    onPressed: loading ? null : () => Navigator.pushNamed(context, '/offline-admin'),
                    child: const Text('Set up this phone as administrator'),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    ),
  );
}
