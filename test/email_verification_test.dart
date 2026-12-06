import 'dart:async';

import 'package:copramart/core/theme/app_theme.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/dashboard/widgets/email_verification_dialog.dart';
import 'package:copramart/features/dashboard/screens/account_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _EmailAuth extends AuthService {
  _EmailAuth() {
    currentUser = const AuthUser(name: 'Ana', email: 'ana@example.com', role: 'farmer');
  }
  bool verified = false;
  int sends = 0;

  @override
  Future<Map<String, dynamic>> request(String path, {Map<String, dynamic>? body,
    bool authorized = false, String method = 'POST'}) async {
    if (path == '/api/reports/mine') return {'reports': <Map<String, dynamic>>[]};
    if (path.endsWith('/request') || path.endsWith('/resend')) {
      sends++;
      return {'resend_after': 60};
    }
    if (body?['code'] != '123456') throw const AuthException('Incorrect verification code.');
    verified = true;
    return {'email_verified': true, 'email_verified_at': '2026-12-03T00:00:00Z'};
  }

  @override
  Future<AuthUser> getMe() async {
    currentUser = AuthUser(name: 'Ana', email: 'ana@example.com', role: 'farmer',
      emailVerified: verified, emailVerifiedAt: verified ? '2026-12-03T00:00:00Z' : '');
    return currentUser!;
  }
}

class _DelayedEmailAuth extends _EmailAuth {
  final pendingSend = Completer<Map<String, dynamic>>();

  @override
  Future<Map<String, dynamic>> request(String path, {Map<String, dynamic>? body,
    bool authorized = false, String method = 'POST'}) {
    if (path.endsWith('/request')) return pendingSend.future;
    return super.request(path, body: body, authorized: authorized, method: method);
  }
}

class _PreferencesAuth extends _EmailAuth {
  _PreferencesAuth() {
    currentUser = const AuthUser(name: 'Ana', email: 'ana@example.com',
      role: 'farmer', profile: {'notify_marketplace': 'false',
        'notify_reports': 'true', 'farm_name': 'Ana Farm'});
  }
  Map<String, String>? savedPreferences;

  @override
  Future<void> updateProfile(Map<String, String> profile) async {
    savedPreferences = profile;
    currentUser = AuthUser(name: 'Ana', email: 'ana@example.com',
      role: 'farmer', profile: {...currentUser!.profile, ...profile});
  }
}

void main() {
  testWidgets('verification dialog shows sending progress until request completes', (tester) async {
    final auth = _DelayedEmailAuth();
    await tester.pumpWidget(MaterialApp(theme: buildAppTheme(), home: Scaffold(
      body: Builder(builder: (context) => FilledButton(
        onPressed: () => showDialog<bool>(context: context,
          builder: (_) => EmailVerificationDialog(auth: auth, email: 'ana@example.com')),
        child: const Text('Open verification'))))));
    await tester.tap(find.text('Open verification'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.textContaining('Sending a code'), findsOneWidget);
    auth.pendingSend.complete({'resend_after': 60});
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('Enter the six-digit code'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets('email OTP dialog handles errors and success on ${dark ? 'dark' : 'light'} phone', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(() { tester.view.resetPhysicalSize(); tester.view.resetDevicePixelRatio(); });
      final auth = _EmailAuth();
      await tester.pumpWidget(MaterialApp(theme: buildAppTheme(), darkTheme: buildDarkTheme(),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        home: Scaffold(body: Builder(builder: (context) => FilledButton(
          onPressed: () => showDialog<bool>(context: context,
            builder: (_) => EmailVerificationDialog(auth: auth, email: 'ana@example.com')),
          child: const Text('Open verification'))))));
      await tester.tap(find.text('Open verification'));
      await tester.pumpAndSettle();
      expect(find.text('Verify your email address'), findsOneWidget);
      expect(find.textContaining('a•'), findsOneWidget);
      expect(auth.sends, 1);
      expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Resend code in 60s')).onPressed, isNull);
      await tester.enterText(find.byType(TextField), '000000');
      await tester.pump();
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Verify code')).onPressed, isNotNull);
      await tester.tap(find.text('Verify code'));
      await tester.pumpAndSettle();
      expect(find.text('Incorrect verification code.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '123456');
      await tester.pump();
      await tester.tap(find.text('Verify code'));
      await tester.pumpAndSettle();
      expect(auth.verified, isTrue);
      expect(find.text('Verify your email address'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('profile keeps email and identity verification separate', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    try {
    final auth = _EmailAuth();
    await tester.pumpWidget(MaterialApp(theme: buildAppTheme(),
      home: AccountPage(auth: auth, onLogout: () {})));
    await tester.pumpAndSettle();
    expect(find.text('Email not verified'), findsOneWidget);
    await tester.ensureVisible(find.text('Identity or business verification'));
    expect(find.text('Identity or business verification'), findsOneWidget);
    await tester.ensureVisible(find.text('Verify email'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verify email'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pump();
    await tester.tap(find.text('Verify code'));
    await tester.pumpAndSettle();
    expect(find.text('Email verified'), findsWidgets);
    expect(find.text('Identity or business verification'), findsOneWidget);
    expect(tester.takeException(), isNull);
    } finally {
      debugDefaultTargetPlatformOverride = null;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
  });

  testWidgets('notification preferences opens its own screen and saves only switches',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize(); tester.view.resetDevicePixelRatio();
    });
    final auth = _PreferencesAuth();
    await tester.pumpWidget(MaterialApp(theme: buildAppTheme(),
      home: AccountPage(auth: auth, onLogout: () {})));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Notification preferences'));
    await tester.tap(find.text('Notification preferences'));
    await tester.pumpAndSettle();
    expect(find.text('Choose the updates you want'), findsOneWidget);
    expect(find.text('Edit profile'), findsNothing);
    final switches = find.byType(SwitchListTile);
    expect(tester.widget<SwitchListTile>(switches.first).value, isFalse);
    expect(tester.widget<SwitchListTile>(switches.last).value, isTrue);
    await tester.tap(find.text('Marketplace updates'));
    await tester.pump();
    await tester.tap(find.text('Save preferences'));
    await tester.pumpAndSettle();
    expect(auth.savedPreferences, {
      'notify_marketplace': 'true', 'notify_reports': 'true'});
    expect(auth.currentUser!.profile['farm_name'], 'Ana Farm');
    expect(find.text('Notification preferences saved.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

