import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:copramart/features/auth/services/auth_service.dart';

class EmailVerificationDialog extends StatefulWidget {
  const EmailVerificationDialog({super.key, required this.auth, required this.email});
  final AuthService auth;
  final String email;

  @override
  State<EmailVerificationDialog> createState() => _EmailVerificationDialogState();
}

class _EmailVerificationDialogState extends State<EmailVerificationDialog> {
  final code = TextEditingController();
  final codeFocus = FocusNode();
  Timer? timer;
  DateTime? resendAt;
  bool sending = false;
  bool verifying = false;
  bool sent = false;
  String? error;

  int get waitSeconds {
    if (resendAt == null) return 0;
    final remaining = resendAt!.difference(DateTime.now()).inSeconds + 1;
    return remaining > 0 ? remaining : 0;
  }

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) { if (mounted) setState(() {}); });
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) sendCode(false); });
  }

  @override
  void dispose() {
    timer?.cancel();
    codeFocus.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> sendCode(bool resend) async {
    if (sending || verifying || (resend && waitSeconds > 0)) return;
    setState(() { sending = true; error = null; });
    try {
      final result = await widget.auth.request(
        resend ? '/api/email-verification/resend' : '/api/email-verification/request',
        authorized: true, body: <String, String>{});
      if (!mounted) return;
      code.clear();
      setState(() {
        sent = true;
        resendAt = DateTime.now().add(Duration(seconds: result['resend_after'] as int? ?? 60));
      });
      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) codeFocus.requestFocus(); });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        error = e.message;
        if (e.retryAfter > 0) resendAt = DateTime.now().add(Duration(seconds: e.retryAfter));
      });
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> verify() async {
    if (verifying || sending || code.text.length != 6) return;
    setState(() { verifying = true; error = null; });
    try {
      await widget.auth.request('/api/email-verification/verify',
        authorized: true, body: {'code': code.text});
      await widget.auth.getMe();
      if (mounted) Navigator.of(context).pop(true);
    } on AuthException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => verifying = false);
    }
  }

  String get maskedEmail {
    final parts = widget.email.split('@');
    if (parts.length != 2 || parts[0].isEmpty) return widget.email;
    final local = parts[0];
    return '${local.substring(0, 1)}${'•' * (local.length > 2 ? local.length - 2 : 2)}${local.length > 2 ? local.substring(local.length - 1) : ''}@${parts[1]}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Verify your email address'),
      content: SizedBox(width: 420, child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(child: CircleAvatar(radius: 28,
            backgroundColor: theme.colorScheme.primaryContainer,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: sending
                  ? SizedBox(key: const ValueKey('sending'), width: 24, height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5,
                        color: theme.colorScheme.primary))
                  : Icon(Icons.mark_email_unread_outlined,
                      key: const ValueKey('ready'), color: theme.colorScheme.primary, size: 28),
            ))),
          const SizedBox(height: 18),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: Text(sent ? 'Enter the six-digit code sent to $maskedEmail.'
                : sending ? 'Sending a code to $maskedEmail…'
                : 'No code was sent to $maskedEmail. Try again.',
              key: ValueKey('$sent-$sending'), textAlign: TextAlign.center),
          ),
          const SizedBox(height: 8),
          Text('The code expires in 5 minutes.',
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 20),
          TextField(controller: code, focusNode: codeFocus, autofocus: true,
            enabled: sent && !verifying,
            keyboardType: TextInputType.number, textInputAction: TextInputAction.done,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            onSubmitted: (_) => verify(), onChanged: (_) => setState(() {}),
            autofillHints: const [AutofillHints.oneTimeCode],
            decoration: const InputDecoration(labelText: 'Verification code', hintText: '000000',
              prefixIcon: Icon(Icons.password_outlined), counterText: '')),
          if (sending || verifying) const Padding(padding: EdgeInsets.only(top: 14),
            child: LinearProgressIndicator()),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 12),
            child: Text(error!, style: TextStyle(color: theme.colorScheme.error))),
          const SizedBox(height: 12),
          TextButton.icon(onPressed: waitSeconds == 0 && !sending && !verifying ? () => sendCode(true) : null,
            icon: const Icon(Icons.refresh),
            label: Text(waitSeconds > 0 ? 'Resend code in ${waitSeconds}s' : sent ? 'Resend code' : 'Try sending code')),
        ],
      ))),
      actions: [
        TextButton(onPressed: verifying ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel')),
        FilledButton(onPressed: sent && code.text.length == 6 && !sending && !verifying ? verify : null,
          child: const Text('Verify code')),
      ],
    );
  }
}
