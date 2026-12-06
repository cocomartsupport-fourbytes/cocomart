import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/auth/widgets/social_onboarding_dialog.dart';
import 'google_button_stub.dart' if (dart.library.js_interop) 'google_button_web.dart' as google_button;

const googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
const facebookAppId = String.fromEnvironment('FACEBOOK_APP_ID');
const facebookClientToken = String.fromEnvironment('FACEBOOK_CLIENT_TOKEN');

class SocialAuthOptions extends StatefulWidget {
  const SocialAuthOptions({super.key, required this.auth, this.onSignedIn,
    this.linkExisting = false});
  final AuthService auth;
  final VoidCallback? onSignedIn;
  final bool linkExisting;

  @override
  State<SocialAuthOptions> createState() => _SocialAuthOptionsState();
}

class _SocialAuthOptionsState extends State<SocialAuthOptions> {
  static Future<void>? googleInitialization;
  StreamSubscription<GoogleSignInAuthenticationEvent>? googleEvents;
  bool busy = false;
  String? error;
  bool get facebookReady => facebookAppId.isNotEmpty &&
    (kIsWeb || facebookClientToken.isNotEmpty);

  Future<void> ensureGoogle() => googleInitialization ??= GoogleSignIn.instance
      .initialize(clientId: googleClientId, serverClientId: googleClientId);

  @override
  void initState() {
    super.initState();
    if (kIsWeb && googleClientId.isNotEmpty && !AuthService.isOffline) {
      unawaited(ensureGoogle().then((_) {
        if (!mounted) return;
        googleEvents = GoogleSignIn.instance.authenticationEvents.listen((event) {
          if (event is GoogleSignInAuthenticationEventSignIn) {
            final token = event.user.authentication.idToken;
            if (token != null) unawaited(acceptToken('google', token));
          }
        }, onError: (_) {
          if (mounted) setState(() => error = 'Google sign-in failed. Try again.');
        });
        setState(() {});
      }).catchError((_) {
        if (mounted) setState(() => error = 'Google sign-in is unavailable. Check its configuration.');
      }));
    }
  }

  @override
  void dispose() {
    googleEvents?.cancel();
    super.dispose();
  }

  Future<String?> confirmPassword() async {
    final methods = await widget.auth.socialMethods();
    if (methods['password'] != true) {
      throw const AuthException('Set a CocoMart password through Forgot Password before connecting another account.');
    }
    if (!mounted) return null;
    final controller = TextEditingController();
    try {
      return await showDialog<String>(context: context,
        builder: (dialog) => AlertDialog(title: const Text('Confirm your CocoMart password'),
          content: TextField(controller: controller, obscureText: true,
            decoration: const InputDecoration(labelText: 'Current password')),
          actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialog, controller.text),
              child: const Text('Connect account'))]));
    } finally { controller.dispose(); }
  }

  Future<void> acceptToken(String provider, String token) async {
    if (busy || !mounted) { return; }
    setState(() { busy = true; error = null; });
    try {
      if (widget.linkExisting) {
        final password = await confirmPassword();
        if (password == null || password.isEmpty) return;
        await widget.auth.linkSocial(provider, token, password);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('${provider == 'google' ? 'Google' : 'Facebook'} account connected.')));
          widget.onSignedIn?.call();
        }
      } else {
        final pending = await widget.auth.loginWithSocial(provider, token);
        if (pending != null) {
          if (!mounted) return;
          final created = await showDialog<bool>(context: context,
            barrierDismissible: false,
            builder: (_) => SocialOnboardingDialog(auth: widget.auth, pending: pending));
          if (created != true) return;
        }
        if (mounted) widget.onSignedIn?.call();
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = 'Could not connect this social account. Try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> signInGoogle() async {
    if (googleClientId.isEmpty) return;
    try {
      await ensureGoogle();
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null) throw StateError('Missing Google ID token');
      await acceptToken('google', token);
    } on GoogleSignInException catch (e) {
      if (e.code != GoogleSignInExceptionCode.canceled && mounted) {
        setState(() => error = 'Google sign-in failed. Check app setup and try again.');
      }
    } catch (_) {
      if (mounted) setState(() => error = 'Google sign-in is unavailable. Check app setup.');
    }
  }

  Future<void> signInFacebook() async {
    if (!facebookReady) return;
    try {
      final result = await FacebookAuth.instance.login(
        permissions: const ['email', 'public_profile']);
      if (result.status == LoginStatus.cancelled) return;
      if (result.status != LoginStatus.success || result.accessToken == null) {
        if (mounted) setState(() => error = 'Facebook sign-in failed. Try again.');
        return;
      }
      await acceptToken('facebook', result.accessToken!.tokenString);
    } catch (_) {
      if (mounted) setState(() => error = 'Facebook sign-in is unavailable. Check app setup.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (AuthService.isOffline) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 12),
      Text(widget.linkExisting ? 'Connect another way to sign in' :
        'or continue with', textAlign: TextAlign.center),
      const SizedBox(height: 10),
      if (kIsWeb && googleClientId.isNotEmpty && googleEvents != null)
        Center(child: google_button.googleWebButton())
      else OutlinedButton.icon(onPressed: busy || googleClientId.isEmpty || kIsWeb
          ? null : signInGoogle,
        icon: const Icon(Icons.account_circle_outlined),
        label: const Text('Continue with Google')),
      const SizedBox(height: 8),
      OutlinedButton.icon(onPressed: busy || !facebookReady ? null : signInFacebook,
        icon: const Icon(Icons.facebook), label: const Text('Continue with Facebook')),
      if (googleClientId.isEmpty || !facebookReady)
        const Padding(padding: EdgeInsets.only(top: 6), child: Text(
          'Social sign-in is temporarily unavailable. You can still use email and password.',
          textAlign: TextAlign.center, style: TextStyle(fontSize: 12))),
      if (busy) const LinearProgressIndicator(),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 8),
        child: Text(error!, textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).colorScheme.error))),
    ]);
  }
}
