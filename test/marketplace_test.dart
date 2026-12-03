import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/marketplace/screens/live_listings_page.dart';
import 'package:copramart/features/marketplace/screens/price_tools_page.dart';
import 'package:copramart/features/marketplace/screens/locations_page.dart';
import 'package:copramart/features/marketplace/models/map_math.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _MarketAuth extends AuthService {
  _MarketAuth(String role) {
    accountRole = role;
    currentUser = AuthUser(name: 'Ana', email: 'ana@example.com', role: role);
  }
  String accountRole = 'farmer';
  Map<String, String>? lastBody;
  String? lastMethod;
  @override
  Future<Map<String, dynamic>> request(String path, {Map<String, String>? body, bool authorized = false, String method = 'POST'}) async {
    if (body != null) { lastBody = body; lastMethod = method; }
    return {
    'listings': <Map<String, dynamic>>[
      {'id': List.filled(32, 'a').join(), 'type': 'product', 'title': 'Copra', 'owner_name': 'Ana', 'location': 'Barangay A',
       'quantity': '40', 'unit': 'kg', 'price': '45', 'status': 'available', 'updated_at': '2026-12-02T00:00:00Z',
       'is_owner': accountRole == 'farmer', 'owner_verified': false, 'latitude': '12.35', 'longitude': '123.46'},
      {'id': List.filled(32, 'b').join(), 'type': 'product', 'title': 'Coconut', 'owner_name': 'Ben', 'location': 'Barangay B',
       'quantity': '10', 'unit': 'sack', 'price': '350', 'status': 'available', 'updated_at': '2026-12-02T00:00:00Z',
       'is_owner': false, 'owner_verified': true, 'latitude': '12.36', 'longitude': '123.47'},
    ],
    };
  }
}

void main() {
  test('straight line distance uses actual coordinates', () {
    expect(straightLineKm(const MapPoint(12.35, 123.46), const MapPoint(12.35, 123.46)), closeTo(0, 0.001));
    expect(straightLineKm(const MapPoint(12.35, 123.46), const MapPoint(12.36, 123.47)), greaterThan(1));
  });

  testWidgets('live marketplace filters server records and shows owner actions', (tester) async {
    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() { tester.view.resetPhysicalSize(); tester.view.resetDevicePixelRatio(); });
    await tester.pumpWidget(MaterialApp(home: LiveListingsPage(auth: _MarketAuth('farmer'), type: 'product')));
    await tester.pumpAndSettle();
    expect(find.text('Copra'), findsOneWidget);
    expect(find.text('Coconut'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Report'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Barangay B');
    await tester.pump();
    expect(find.text('Copra'), findsNothing);
    expect(find.text('Coconut'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('buyer cannot post farmer products', (tester) async {
    await tester.pumpWidget(MaterialApp(home: LiveListingsPage(auth: _MarketAuth('buyer'), type: 'product')));
    await tester.pumpAndSettle();
    expect(find.text('Post listing'), findsNothing);
  });

  testWidgets('listing report validates description and submits selected listing', (tester) async {
    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() { tester.view.resetPhysicalSize(); tester.view.resetDevicePixelRatio(); });
    final auth = _MarketAuth('buyer');
    await tester.pumpWidget(MaterialApp(home: LiveListingsPage(auth: auth, type: 'product')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report').last);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Submit report')).onPressed, isNull);
    await tester.enterText(find.widgetWithText(TextField, 'Describe the concern'), 'This listing has a misleading price.');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Submit report'));
    await tester.pumpAndSettle();
    expect(auth.lastBody?['category'], 'misleading_price');
    expect(auth.lastBody?['listing_id'], List.filled(32, 'b').join());
    expect(tester.takeException(), isNull);
  });

  testWidgets('price summary uses selected product and kg only', (tester) async {
    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() { tester.view.resetPhysicalSize(); tester.view.resetDevicePixelRatio(); });
    await tester.pumpWidget(MaterialApp(home: PriceToolsPage(auth: _MarketAuth('farmer'))));
    await tester.pumpAndSettle();
    expect(find.text('Choose a product to compare asking prices.'), findsOneWidget);
    await tester.tap(find.text('Select product'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copra').last);
    await tester.pumpAndSettle();
    expect(find.text('Lowest: ₱45.00 / kg'), findsOneWidget);
    expect(find.text('Highest: ₱45.00 / kg'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('map shows real coordinate markers and manual distance', (tester) async {
    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() { tester.view.resetPhysicalSize(); tester.view.resetDevicePixelRatio(); });
    await tester.pumpWidget(MaterialApp(home: LocationsPage(auth: _MarketAuth('farmer'))));
    await tester.pumpAndSettle();
    expect(find.text('Nearby opportunities'), findsOneWidget);
    expect(find.byTooltip('Copra · Barangay A'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Your approximate latitude'), '12.35');
    await tester.enterText(find.widgetWithText(TextField, 'Your approximate longitude'), '123.46');
    await tester.tap(find.text('Find nearby'));
    await tester.pumpAndSettle();
    expect(find.textContaining('0.0 km straight-line'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('farmer listing form validates and submits approximate coordinates', (tester) async {
    tester.view.physicalSize = const Size(900, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(() { tester.view.resetPhysicalSize(); tester.view.resetDevicePixelRatio(); });
    final auth = _MarketAuth('farmer');
    await tester.pumpWidget(MaterialApp(home: LiveListingsPage(auth: auth, type: 'product')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Post listing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Enter Product name'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Product name'), 'Copra');
    await tester.enterText(find.widgetWithText(TextFormField, 'Quantity'), '30');
    await tester.enterText(find.widgetWithText(TextFormField, 'Asking price (₱ per unit)'), '45');
    await tester.enterText(find.widgetWithText(TextFormField, 'Approximate area / barangay'), 'Barangay A');
    await tester.enterText(find.widgetWithText(TextFormField, 'Approximate latitude'), '12.35');
    await tester.enterText(find.widgetWithText(TextFormField, 'Approximate longitude'), '123.46');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(auth.lastBody?['latitude'], '12.35');
    expect(auth.lastBody?['type'], 'product');
    expect(tester.takeException(), isNull);
  });

  testWidgets('map fits a phone viewport', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() { tester.view.resetPhysicalSize(); tester.view.resetDevicePixelRatio(); });
    await tester.pumpWidget(MaterialApp(home: LocationsPage(auth: _MarketAuth('farmer'))));
    await tester.pumpAndSettle();
    expect(find.text('Nearby opportunities'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
