import 'dart:async';

import 'package:copramart/features/admin/screens/admin_page.dart';
import 'package:copramart/features/auth/screens/login_page.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/dashboard/screens/dashboard_view.dart';
import 'package:copramart/main.dart';
import 'package:copramart/core/theme/theme_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('theme toggle changes app brightness', (tester) async {
    themeMode.value = ThemeMode.light;
    addTearDown(() => themeMode.value = ThemeMode.system);
    await tester.pumpWidget(const MyApp());
    expect(Theme.of(tester.element(find.text('Welcome back'))).brightness, Brightness.light);
    toggleTheme();
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.text('Welcome back'))).brightness, Brightness.dark);
  });
  testWidgets('buyer dashboard shows buyer actions without admin controls', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DashboardView(
          role: 'buyer',
          onLogout: () {},
          onOpenFarmers: () {},
        ),
      ),
    );
    expect(find.text('GOOD DAY, BUYER'), findsOneWidget);
    expect(find.text('Explore products'), findsOneWidget);
    expect(find.text('Registered accounts'), findsNothing);
  });
  testWidgets('login form validates and opens registration', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
    await tester.pump();
    expect(find.text('Enter your email.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
    final registerLink = find.text('New to CocoMart? Create an account');
    await tester.ensureVisible(registerLink);
    await tester.tap(registerLink);
    await tester.pumpAndSettle();
    expect(find.text('Create account'), findsWidgets);
  });

  testWidgets('password visibility toggles without clearing login or registration input', (tester) async {
    bool isObscured(Finder field) => tester.widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText))).obscureText;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const MyApp());
    final loginPassword = find.byType(TextFormField).last;
    await tester.enterText(loginPassword, 'correct-horse');
    expect(isObscured(loginPassword), isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(isObscured(loginPassword), isFalse);
    expect(tester.widget<TextFormField>(loginPassword).controller!.text, 'correct-horse');
    await tester.tap(find.byTooltip('Hide password'));
    await tester.pump();
    expect(isObscured(loginPassword), isTrue);
    await tester.ensureVisible(find.text('New to CocoMart? Create an account'));
    await tester.tap(find.text('New to CocoMart? Create an account'));
    await tester.pumpAndSettle();
    final registrationPassword = find.byType(TextFormField).at(3);
    await tester.enterText(registrationPassword, 'new-password');
    expect(isObscured(registrationPassword), isTrue);
    await tester.tap(find.byTooltip('Show password').first);
    await tester.pump();
    expect(isObscured(registrationPassword), isFalse);
    expect(tester.widget<TextFormField>(registrationPassword).controller!.text, 'new-password');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Enter in password signs in once and never toggles visibility', (tester) async {
    final fakeAuth = _DelayedLoginAuth();
    await tester.pumpWidget(MaterialApp(
      home: LoginPage(auth: fakeAuth),
      routes: {'/home': (_) => const Scaffold(body: Text('Signed in'))},
    ));
    final passwordField = find.byType(TextFormField).last;
    await tester.enterText(passwordField, 'correct-password');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('Enter your email.'), findsOneWidget);
    expect(find.byTooltip('Show password'), findsOneWidget);
    expect(tester.widget<EditableText>(
      find.descendant(of: passwordField, matching: find.byType(EditableText))).obscureText, isTrue);

    await tester.enterText(find.byType(TextFormField).first, 'ana@example.com');
    await tester.tap(passwordField);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(fakeAuth.loginCalls, 1);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(fakeAuth.loginCalls, 1);
    fakeAuth.complete();
    await tester.pumpAndSettle();
    expect(find.text('Signed in'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dashboard fits a phone viewport', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(home: DashboardView(onLogout: () {})));
    expect(find.text('Market overview'), findsOneWidget);
    expect(find.text('Quick actions'), findsOneWidget);
    expect(find.text('Buyer demands'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dashboard counts and recent sections use listing API records', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() { tester.view.resetPhysicalSize(); tester.view.resetDevicePixelRatio(); });
    await tester.pumpWidget(MaterialApp(home: DashboardView(auth: _FakeMarketAuth(),
      role: 'farmer', onLogout: () {})));
    await tester.pumpAndSettle();
    expect(find.text('My active listings'), findsOneWidget);
    final myListingsCard = find.ancestor(of: find.text('My active listings'), matching: find.byType(Card));
    expect(find.descendant(of: myListingsCard, matching: find.text('1')), findsOneWidget);
    expect(find.text('Open buyer demands'), findsOneWidget);
    expect(find.text('Dried copra'), findsOneWidget);
    expect(find.text('Need mature coconuts'), findsOneWidget);
    expect(find.text('Truck service'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('live dashboard fits a phone viewport', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() { tester.view.resetPhysicalSize(); tester.view.resetDevicePixelRatio(); });
    await tester.pumpWidget(MaterialApp(home: DashboardView(auth: _FakeMarketAuth(),
      role: 'farmer', onLogout: () {})));
    await tester.pumpAndSettle();
    expect(find.text('My active listings'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Farmers navigation opens the marketplace', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: DashboardView(
          onLogout: () {},
          onOpenFarmers: () => opened = true,
        ),
      ),
    );
    await tester.tap(find.text('Products'));
    expect(opened, isTrue);
  });

  testWidgets('dashboard expands across a desktop viewport', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(home: DashboardView(onLogout: () {})));
    expect(find.text('CocoMart'), findsWidgets);
    expect(find.text('Market overview'), findsOneWidget);
    expect(find.text('Logout'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dashboard fits the desktop breakpoint', (tester) async {
    tester.view.physicalSize = const Size(800, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(home: DashboardView(onLogout: () {})));
    expect(find.text('CocoMart'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sign in uses a desktop layout', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const MyApp());
    expect(find.text('A better market for\nyour harvest.'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin page shows account names and emails', (tester) async {
    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final fakeAuth = _FakeAdminAuth();
    await tester.pumpWidget(
      MaterialApp(
        home: AdminPage(auth: fakeAuth, onLogout: () {}),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Users'));
    await tester.pumpAndSettle();
    expect(find.text('Registered accounts'), findsOneWidget);
    expect(find.text('Farmer'), findsWidgets);
    expect(find.text('farmer@example.com'), findsOneWidget);
    await tester.tap(find.byTooltip('Actions for Farmer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change role'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buyer').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change role'));
    await tester.pumpAndSettle();
    expect(fakeAuth.updatedRole, 'buyer');
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin navigation fits a phone and opens management sections', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(home: AdminPage(auth: _FakeAdminAuth(), onLogout: () {})));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Initial dashboard');
    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.tap(find.text('Users'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Users section');
    expect(find.text('Registered accounts'), findsOneWidget);
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.text('Marketplace listings'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('System health'), 180);
    await tester.tap(find.text('System health'));
    await tester.pumpAndSettle();
    expect(find.text('System health'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin desktop sidebar opens the full-width user table and collapses', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() { tester.view.resetPhysicalSize(); tester.view.resetDevicePixelRatio(); });
    await tester.pumpWidget(MaterialApp(home: AdminPage(auth: _FakeAdminAuth(), onLogout: () {})));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsNothing);
    await tester.tap(find.text('All users'));
    await tester.pumpAndSettle();
    expect(find.byType(DataTable), findsOneWidget);
    expect(find.text('Email status'), findsOneWidget);
    await tester.tap(find.byTooltip('Collapse sidebar'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Expand sidebar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin retry replaces an API error with an honest empty state', (tester) async {
    final auth = _FailingAdminAuth();
    await tester.pumpWidget(MaterialApp(home: AdminPage(auth: auth, onLogout: () {})));
    await tester.pumpAndSettle();
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Farmer listings'));
    await tester.pumpAndSettle();
    expect(find.text('This feature is unavailable on the connected server.'), findsOneWidget);
    expect(find.textContaining('Instance of'), findsNothing);
    auth.fail = false;
    await tester.tap(find.text('Retry').first);
    await tester.pumpAndSettle();
    expect(find.text('No Farmer listings found'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin review dialogs validate reasons and submit decisions', (tester) async {
    tester.view.physicalSize = const Size(1000, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(() { tester.view.resetPhysicalSize(); tester.view.resetDevicePixelRatio(); });
    final fake = _FakeReviewAuth();
    await tester.pumpWidget(MaterialApp(home: AdminPage(auth: fake, onLogout: () {})));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Reject')).onPressed, isNull);
    await tester.enterText(find.widgetWithText(TextField, 'Rejection reason'), 'Insufficient information');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Reject'));
    await tester.pumpAndSettle();
    expect(fake.verificationDecision, 'rejected');
    await tester.tap(find.text('Reports'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resolve'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save')).onPressed, isNull);
    await tester.enterText(find.widgetWithText(TextField, 'Private administrative findings'), 'Checked the listing');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(fake.reportStatus, 'resolved');
    expect(tester.takeException(), isNull);
  });
}

class _FakeAdminAuth extends AuthService {
  String? updatedRole;
  @override
  Future<AuthUser> getMe() async => const AuthUser(
    name: 'Admin',
    email: 'copramart@gmail.com',
    role: 'admin',
  );

  @override
  Future<List<AccountSummary>> getAdminUsers() async => const [
    AccountSummary(name: 'Farmer', email: 'farmer@example.com', role: 'farmer'),
  ];

  @override
  Future<List<AccountSummary>> getPendingVerifications() async => const [];

  @override
  Future<Map<String, dynamic>> request(String path, {Map<String, dynamic>? body, bool authorized = false, String method = 'POST'}) async =>
      path == '/api/admin/reports' ? {'reports': <Map<String, dynamic>>[]} :
      {'total_users': 1, 'total_listings': 0, 'listings_by_type': <String, dynamic>{}};

  @override
  Future<void> updateUserRole(String email, String role) async {
    updatedRole = role;
  }
}

class _FailingAdminAuth extends _FakeAdminAuth {
  bool fail = true;

  @override
  Future<Map<String, dynamic>> request(String path, {Map<String, dynamic>? body,
    bool authorized = false, String method = 'POST'}) async {
    if (path == '/api/admin/listings' && fail) {
      throw const AuthException('This feature is unavailable on the connected server.', statusCode: 404);
    }
    return super.request(path, body: body, authorized: authorized, method: method);
  }
}

class _FakeReviewAuth extends _FakeAdminAuth {
  String? verificationDecision;
  String? reportStatus;

  _FakeReviewAuth() { currentUser = const AuthUser(name: 'Admin', email: 'admin@example.com', role: 'admin'); }

  @override
  Future<List<AccountSummary>> getPendingVerifications() async => const [
    AccountSummary(name: 'Applicant', email: 'applicant@example.com', role: 'farmer', verificationStatus: 'pending', verificationNote: 'I sell coconut harvests.'),
  ];

  @override
  Future<void> decideVerification(String email, String decision, String reason) async {
    verificationDecision = decision;
  }

  @override
  Future<Map<String, dynamic>> request(String path, {Map<String, dynamic>? body, bool authorized = false, String method = 'POST'}) async {
    if (path == '/api/admin/reports') {
      return {'reports': <Map<String, dynamic>>[
        {'id': 'abc', 'listing_title': 'Copra', 'category': 'misleading_price', 'description': 'The price is incorrect.', 'status': 'pending'},
      ]};
    }
    if (path.startsWith('/api/admin/reports/') && body != null) { reportStatus = body['status']; return {}; }
    return {'total_users': 2, 'total_listings': 1, 'total_reports': 1, 'listings_by_type': <String, dynamic>{'product': 1}};
  }
}

class _FakeMarketAuth extends AuthService {
  _FakeMarketAuth() {
    currentUser = const AuthUser(name: 'Farmer', email: 'farmer@example.com',
      role: 'farmer', verificationStatus: 'verified');
  }

  @override
  Future<Map<String, dynamic>> request(String path, {Map<String, dynamic>? body,
    bool authorized = false, String method = 'POST'}) async {
    final rows = <String, List<Map<String, dynamic>>>{
      'product': [
        {'title': 'Dried copra', 'status': 'available', 'is_owner': true,
          'quantity': '100', 'unit': 'kg', 'price': '55', 'location': 'San Isidro'},
        {'title': 'Old listing', 'status': 'sold', 'is_owner': true,
          'quantity': '10', 'unit': 'kg', 'price': '50', 'location': 'San Isidro'},
      ],
      'demand': [{'title': 'Need mature coconuts', 'status': 'open',
        'quantity': '20', 'unit': 'sack', 'location': 'Poblacion'}],
      'hauling': [{'title': 'Truck service', 'status': 'available',
        'capacity': '500', 'rate_basis': 'negotiable', 'location': 'Poblacion'}],
    };
    return {'listings': rows[Uri.parse(path).queryParameters['type']]!};
  }
}

class _DelayedLoginAuth extends AuthService {
  final Completer<void> pending = Completer<void>();
  int loginCalls = 0;

  @override
  Future<void> login(String email, String password) async {
    loginCalls++;
    await pending.future;
    currentUser = const AuthUser(name: 'Ana', email: 'ana@example.com', role: 'farmer');
  }

  void complete() => pending.complete();
}
