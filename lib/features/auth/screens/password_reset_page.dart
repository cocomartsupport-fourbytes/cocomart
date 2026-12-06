import 'package:flutter/material.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/auth/utils/auth_validation.dart';
import 'package:copramart/features/auth/widgets/auth_components.dart';

class PasswordResetPage extends StatefulWidget {
  const PasswordResetPage({super.key, required this.auth});
  final AuthService auth;

  @override
  State<PasswordResetPage> createState() => _PasswordResetPageState();
}

class _PasswordResetPageState extends State<PasswordResetPage> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final code = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  bool codeSent = false;
  bool loading = false;
  String? error;

  @override
  void dispose() {
    email.dispose();
    code.dispose();
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (loading || !form.currentState!.validate()) return;
    setState(() { loading = true; error = null; });
    try {
      if (!codeSent) {
        await widget.auth.requestPasswordReset(email.text);
        if (mounted) setState(() => codeSent = true);
      } else {
        await widget.auth.confirmPasswordReset(email.text, code.text, password.text);
        if (!mounted) return;
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(const SnackBar(
          content: Text('Password reset. Sign in with your new password.')));
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthScreen(
    heading: 'Account recovery',
    title: codeSent ? 'Enter recovery code' : 'Reset password',
    subtitle: codeSent
        ? 'If this email has an account, enter the six-digit code sent to it. The code expires in five minutes.'
        : 'Enter your CocoMart email address to request a recovery code.',
    onBack: () => Navigator.of(context).pop(),
    child: Form(key: form, child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuthField(label: 'Email address', hint: 'you@example.com', controller: email,
          keyboardType: TextInputType.emailAddress, validator: validateEmail),
        if (codeSent) ...[
          const SizedBox(height: 16),
          AuthField(label: 'Six-digit code', hint: 'Code from email', controller: code,
            keyboardType: TextInputType.number,
            validator: (value) => value != null && RegExp(r'^[0-9]{6}$').hasMatch(value.trim())
                ? null : 'Enter the six-digit code.'),
          const SizedBox(height: 16),
          AuthField(label: 'New strong password', hint: 'New password',
            controller: password, obscureText: true,
            validator: validateRegistrationPassword),
          const SizedBox(height: 16),
          AuthField(label: 'Confirm new password', hint: 'Repeat password',
            controller: confirmation, obscureText: true,
            validator: (value) => value == password.text ? null : 'Passwords do not match.'),
        ],
        if (error != null) AuthError(message: error!),
        const SizedBox(height: 16),
        AuthButton(label: codeSent ? 'Reset password' : 'Send recovery code',
          loading: loading, onPressed: submit),
        if (codeSent) TextButton(
          onPressed: loading ? null : () => setState(() {
            codeSent = false; code.clear(); password.clear(); confirmation.clear(); error = null;
          }),
          child: const Text('Request another code'),
        ),
      ],
    )),
  );
}
