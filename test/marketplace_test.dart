import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/marketplace/screens/live_listings_page.dart';
import 'package:copramart/features/marketplace/screens/price_tools_page.dart';
import 'package:copramart/features/marketplace/screens/locations_page.dart';
import 'package:copramart/features/marketplace/models/map_math.dart';
import 'package:copramart/features/marketplace/widgets/map_canvas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _MarketAuth extends AuthService {
  _MarketAuth(String role) {
    accountRole = role;
    currentUser = AuthUser(name: 'Ana', email: 'ana@example.com', role: role);
  }
  String accountRole = 'farmer';
  Map<String, dynamic>? lastBody;
  String? lastMethod;
  @override
  Future<Map<String, dynamic>> request(String path, {Map<String, dynamic>? body, bool authorized = false, String method = 'POST'}) async {
    if (body != null) { lastBody = body; lastMethod = method; }
    if (path.startsWith('/api/nearby')) { return {'total': 2, 'results': <Map<String, dynamic>>[
      {'id': 'a', 'profile_id': 'a', 'role': 'farmer', 'name': 'Ana', 'title': 'Copra',
       'listing_id': 'a', 'latitude': 12.35, 'longitude': 123.46,
       'distance_km': 0.0, 'visibility': 'approximate',
       'verification_status': 'unverified'},
      {'id': 'b', 'profile_id': 'b', 'role': 'farmer', 'name': 'Ben', 'title': 'Coconut',
       'listing_id': 'b', 'latitude': 12.36, 'longitude': 123.47,
       'distance_km': 1.55, 'visibility': 'approximate',
       'verification_status': 'verified'},
    ]}; }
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

class _EmptyMarketAuth extends _MarketAuth {
  _EmptyMarketAuth() : super('farmer');
  @override
  Future<Map<String, dynamic>> request(String path, {Map<String, dynamic>? body,
    bool authorized = false, String method = 'POST'}) async {
    if (path.startsWith('/api/nearby')) {
      lastBody = body;
      return {'total': 0, 'results': <Map<String, dynamic>>[]};
    }
    return super.request(path, body: body, authorized: authorized, method: method);
  }
}

class _CrudAuth extends AuthService {
  _CrudAuth(this.kind, String role) {
    currentUser = AuthUser(name: 'Owner', email: 'owner@example.com', role: role);
    records = [
      {'id': 'owned', 'type': kind, 'title': 'My listing', 'owner_name': 'Owner',
       'location': 'Barangay A', 'status': kind == 'demand' ? 'open' : 'available',
       'quantity': '10', 'unit': 'kg', 'price': '45', 'capacity': '500',
       'rate': '100', 'rate_basis': 'trip', 'is_owner': true,
       'updated_at': '2026-12-06T00:00:00Z'},
      {'id': 'other', 'type': kind, 'title': 'Other listing', 'owner_name': 'Other',
       'location': 'Barangay B', 'status': kind == 'demand' ? 'open' : 'available',
       'quantity': '20', 'unit': 'kg', 'price': '50', 'capacity': '800',
       'rate': '120', 'rate_basis': 'trip', 'is_owner': false,
       'updated_at': '2026-12-06T00:00:00Z'},
    ];
  }
  final String kind;
  late List<Map<String, dynamic>> records;
  final writes = <String>[];

  @override
  Future<Map<String, dynamic>> request(String path, {Map<String, dynamic>? body,
    bool authorized = false, String method = 'POST'}) async {
    if (path.startsWith('/api/listings?')) return {'listings': records};
    if (path == '/api/listings/owned' && method == 'PATCH') {
      writes.add('PATCH');
      records[0] = {...records[0], ...?body};
      return {'listing': records[0]};
    }
    if (path == '/api/listings/owned' && method == 'DELETE') {
      writes.add('DELETE');
      records.removeWhere((item) => item['id'] == 'owned');
      return {'message': 'Listing removed.'};
    }
    throw const AuthException('Unexpected request.');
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

  for (final (kind, role) in [
    ('product', 'farmer'), ('demand', 'buyer'), ('hauling', 'hauler')]) {
    testWidgets('$role can edit own listing and delete only after Yes', (tester) async {
      tester.view.physicalSize = const Size(900, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(() { tester.view.resetPhysicalSize(); tester.view.resetDevicePixelRatio(); });
      final auth = _CrudAuth(kind, role);
      await tester.pumpWidget(MaterialApp(home: LiveListingsPage(auth: auth, type: kind)));
      await tester.pumpAndSettle();
      expect(find.text('My listing'), findsOneWidget);
      expect(find.text('Other listing'), findsOneWidget);
      await tester.tap(find.text('My listings'));
      await tester.pumpAndSettle();
      expect(find.text('Other listing'), findsNothing);
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextFormField,
        kind == 'hauling' ? 'Vehicle / service name' : 'Product name'), 'Updated listing');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(auth.writes, ['PATCH']);
      expect(find.text('Updated listing'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Are you sure you want to delete this listing?'), findsOneWidget);
      await tester.tap(find.text('No, keep it'));
      await tester.pumpAndSettle();
      expect(auth.writes, ['PATCH']);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yes, delete'));
      await tester.pumpAndSettle();
      expect(auth.writes, ['PATCH', 'DELETE']);
      expect(find.text('Updated listing'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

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

  testWidgets('map shows server results after manual location search', (tester) async {
    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() { tester.view.resetPhysicalSize(); tester.view.resetDevicePixelRatio(); });
    await tester.pumpWidget(MaterialApp(home: LocationsPage(auth: _MarketAuth('farmer'))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose on map instead'));
    await tester.pumpAndSettle();
    expect(find.text('Explore Nearby'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Choose on map').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Advanced coordinates'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Latitude'), '12.35');
    await tester.enterText(find.widgetWithText(TextField, 'Longitude'), '123.46');
    await tester.ensureVisible(find.text('Set point from coordinates'));
    await tester.tap(find.text('Set point from coordinates'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Search this location'));
    await tester.tap(find.text('Search this location'));
    await tester.pumpAndSettle();
    expect(find.text('2 results'), findsOneWidget);
    expect(find.textContaining('0 m'), findsWidgets);
    await tester.drag(find.byType(MapCanvas).first, const Offset(80, 40));
    await tester.pumpAndSettle();
    expect(find.text('Search this area'), findsOneWidget);
    await tester.tap(find.text('Search this area'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('nearby filters send real values and empty results offer recovery', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() { tester.view.resetPhysicalSize(); tester.view.resetDevicePixelRatio(); });
    final auth = _EmptyMarketAuth();
    await tester.pumpWidget(MaterialApp(home: LocationsPage(auth: auth)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'initial desktop layout');
    await tester.tap(find.text('Choose on map instead'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'after location prompt');
    expect(find.text('Explore your local market'), findsOneWidget);
    expect(find.text('Farmer marketplace'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Choose on map').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Advanced coordinates'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Latitude'), '12.35');
    await tester.enterText(find.widgetWithText(TextField, 'Longitude'), '123.46');
    await tester.ensureVisible(find.text('Set point from coordinates'));
    await tester.tap(find.text('Set point from coordinates'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Search this location'));
    await tester.tap(find.text('Search this location'));
    await tester.pumpAndSettle();
    expect(find.text('No nearby listings yet.'), findsOneWidget);
    await tester.tap(find.text('Farmers / Sellers').first);
    await tester.pumpAndSettle();
    expect(auth.lastBody?['category'], 'farmer');
    await tester.tap(find.text('Expand search radius'));
    await tester.pumpAndSettle();
    expect(auth.lastBody?['radius_km'], '20');
    await tester.tap(find.text('Clear filters').last);
    await tester.pumpAndSettle();
    expect(auth.lastBody?['category'], 'all');
    expect(auth.lastBody?['radius_km'], '10');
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
    await tester.tap(find.text('Choose on map instead'));
    await tester.pumpAndSettle();
    expect(find.text('Explore Nearby'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
