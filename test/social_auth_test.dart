import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/auth/widgets/social_onboarding_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _SocialAuth extends AuthService {
  Map<String, dynamic>? submitted;
  bool requireCode = false;
  bool verified = false;

  @override
  Future<Map<String, dynamic>> completeSocialRegistration(Map<String, dynamic> body) async {
    submitted = body;
    return requireCode ? {'email_verification_required': true} : {'token': 'session'};
  }

  @override
  Future<void> verifySocialRegistration(String email, String code) async {
    verified = email == 'person@example.com' && code == '123456';
  }
}

void main() {
  testWidgets('social onboarding requires privacy and sends chosen role without password', (tester) async {
    final auth = _SocialAuth();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) =>
      FilledButton(onPressed: () => showDialog<bool>(context: context,
        builder: (_) => SocialOnboardingDialog(auth: auth, pending: {
          'onboarding_token': 'signed-pending-token',
          'profile': {'name': 'Person', 'email': 'person@example.com',
            'email_verified': true}})), child: const Text('Start'))))));
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your name and email, then accept the privacy notice.'), findsOneWidget);
    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(auth.submitted?['role'], 'farmer');
    expect(auth.submitted?['privacy_accepted'], true);
    expect(auth.submitted!.containsKey('password'), false);
  });

  testWidgets('unverified social email waits for OTP before finishing', (tester) async {
    final auth = _SocialAuth()..requireCode = true;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) =>
      FilledButton(onPressed: () => showDialog<bool>(context: context,
        builder: (_) => SocialOnboardingDialog(auth: auth, pending: {
          'onboarding_token': 'signed-pending-token',
          'profile': {'name': 'Person', 'email': 'person@example.com',
            'email_verified': false}})), child: const Text('Start'))))));
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Verify your email'), findsOneWidget);
    expect(auth.verified, false);
    await tester.enterText(find.byType(TextField).last, '123456');
    await tester.tap(find.text('Verify and create account'));
    await tester.pumpAndSettle();
    expect(auth.verified, true);
  });
}
