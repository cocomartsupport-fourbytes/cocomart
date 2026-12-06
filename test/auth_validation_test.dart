import 'package:copramart/features/auth/utils/auth_validation.dart';
import 'package:copramart/features/auth/screens/register_page.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRegistrationAuth extends AuthService {
  int codesSent = 0;
  int accountsCreated = 0;
  String? submittedRole;
  Map<String, String>? submittedProfile;

  @override
  Future<void> register(String name, String email, String password,
      {String role = 'farmer', Map<String, String> profile = const {},
       Map<String, dynamic>? location}) async {
    codesSent++;
    submittedRole = role;
    submittedProfile = profile;
  }

  @override
  Future<void> verifyRegistration(String email, String code) async {
    if (code != '123456') throw const AuthException('Incorrect verification code.');
    accountsCreated++;
  }
}

void main() {
  test('local Flutter Web development port uses the running CocoMart API', () {
    expect(AuthService.webApiBaseUrl(Uri.parse('http://localhost:59011/login')),
      'http://127.0.0.1:5002');
    expect(AuthService.webApiBaseUrl(Uri.parse('http://127.0.0.1:5150/')),
      'http://127.0.0.1:5002');
    expect(AuthService.webApiBaseUrl(Uri.parse('http://127.0.0.1:5002/')),
      'http://127.0.0.1:5002');
    expect(AuthService.webApiBaseUrl(Uri.parse('https://katrinabaculi.tail3c2206.ts.net/')),
      'https://katrinabaculi.tail3c2206.ts.net');
  });

  test('registration requires every password strength rule', () {
    expect(validateRegistrationPassword('StrongPassword123!'), isNull);
    expect(validateRegistrationPassword('short1!A'), isNotNull);
    expect(validateRegistrationPassword('lowercaseonly123!'), isNotNull);
    expect(validateRegistrationPassword('UPPERCASEONLY123!'), isNotNull);
    expect(validateRegistrationPassword('NoNumberHere!'), isNotNull);
    expect(validateRegistrationPassword('NoSymbolHere123'), isNotNull);
    expect(validateRegistrationPassword('Contains Space123!'), isNotNull);
    expect(validateRegistrationPassword(List.filled(33, 'Aa1!').join()), isNotNull);
  });

  testWidgets('signup explains email status and blocks a weak password', (tester) async {
    await tester.pumpWidget(MaterialApp(home: RegisterPage(auth: AuthService())));
    await tester.enterText(find.byType(TextFormField).at(0), 'Ana');
    await tester.enterText(find.byType(TextFormField).at(1), 'Farmer');
    await tester.enterText(find.byType(TextFormField).at(2), 'ana@example.com');
    await tester.enterText(find.byType(TextFormField).at(3), 'weakpassword');
    await tester.enterText(find.byType(TextFormField).at(4), 'weakpassword');
    await tester.pump();
    expect(find.textContaining('We confirm it before creating'), findsOneWidget);
    final continueButton = find.widgetWithText(ElevatedButton, 'Continue');
    await tester.ensureVisible(continueButton);
    await tester.tap(continueButton);
    await tester.pump();
    expect(find.text('Add an uppercase letter.'), findsOneWidget);
  });

  testWidgets('online signup waits for the emailed code before completing', (tester) async {
    final auth = _FakeRegistrationAuth();
    await tester.pumpWidget(MaterialApp(home: RegisterPage(auth: auth)));
    await tester.enterText(find.byType(TextFormField).at(0), 'Ana');
    await tester.enterText(find.byType(TextFormField).at(1), 'Farmer');
    await tester.enterText(find.byType(TextFormField).at(2), 'ana@example.com');
    await tester.enterText(find.byType(TextFormField).at(3), 'StrongPassword123!');
    await tester.enterText(find.byType(TextFormField).at(4), 'StrongPassword123!');
    final continueButton = find.widgetWithText(ElevatedButton, 'Continue');
    for (var step = 0; step < 4; step++) {
      await tester.ensureVisible(continueButton);
      await tester.tap(continueButton);
      await tester.pumpAndSettle();
    }
    final send = find.widgetWithText(ElevatedButton, 'Send verification code');
    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(auth.codesSent, 0);
    expect(find.text('Read and acknowledge the privacy and account safety notice.'), findsOneWidget);
    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(auth.codesSent, 1);
    expect(auth.submittedRole, 'farmer');
    expect(auth.submittedProfile?['first_name'], 'Ana');
    expect(auth.accountsCreated, 0);
    expect(find.text('Check your email'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, '123456');
    final confirm = find.widgetWithText(ElevatedButton, 'Confirm email and create account');
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(auth.accountsCreated, 1);
  });
}
