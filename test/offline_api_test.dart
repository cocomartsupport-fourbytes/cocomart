import 'package:copramart/features/auth/services/offline_api.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('copramart/offline_store');
  late Map<String, String> records;

  setUp(() {
    records = {};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      final args = (call.arguments as Map).cast<String, dynamic>();
      final bucket = args['bucket'] as String?;
      final key = args['key'] as String?;
      final recordKey = '$bucket:$key';
      switch (call.method) {
        case 'get': return records[recordKey];
        case 'all': return records.entries.where((entry) =>
            entry.key.startsWith('$bucket:')).map((entry) => entry.value).toList();
        case 'put': records[recordKey] = args['value'] as String; return null;
        case 'delete': records.remove(recordKey); return null;
        case 'hashPassword': return 'test-hash-${args['password']}';
        case 'verifyPassword': return args['stored'] == 'test-hash-${args['password']}';
      }
      throw PlatformException(code: 'UNHANDLED');
    });
  });

  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null));

  test('local account and listing remain available in a fresh session', () async {
    final api = OfflineApi();
    expect(await api.canSetupAdmin(), isTrue);
    await expectLater(api.request('/api/register', body: {
      'name': 'Ana', 'email': 'ana@example.com', 'password': 'weak', 'role': 'farmer',
    }), throwsA(isA<OfflineApiException>()));
    await api.request('/api/register', body: {
      'name': 'Ana', 'email': 'ana@example.com',
      'password': 'StrongPassword123!', 'role': 'farmer',
    });
    expect(await api.canSetupAdmin(), isFalse);
    await api.request('/api/login', body: {
      'email': 'ana@example.com', 'password': 'StrongPassword123!',
    });
    final listing = await api.request('/api/listings', authorized: true, body: {
      'type': 'product', 'title': 'Copra', 'quantity': '10', 'unit': 'kg',
      'price': '100', 'location': 'Poblacion', 'status': 'available',
    });
    expect((listing['listing'] as Map)['title'], 'Copra');
    api.logout();

    final reopened = OfflineApi();
    await reopened.request('/api/login', body: {
      'email': 'ana@example.com', 'password': 'StrongPassword123!',
    });
    final response = await reopened.request('/api/listings?type=product',
      authorized: true, method: 'GET');
    expect((response['listings'] as List).single['is_owner'], isTrue);
    expect((response['listings'] as List).single['title'], 'Copra');
  });

  test('device admin is provisioned once and role limits local posting', () async {
    final admin = OfflineApi();
    await admin.request('/api/offline/admin/setup', body: {
      'name': 'Admin', 'email': 'admin@example.com',
      'password': 'StrongPassword123!',
    });
    await expectLater(admin.request('/api/offline/admin/setup', body: {
      'name': 'Second', 'email': 'second@example.com',
      'password': 'StrongPassword123!',
    }), throwsA(isA<OfflineApiException>()));
    await admin.request('/api/register', body: {
      'name': 'Buyer', 'email': 'buyer@example.com',
      'password': 'StrongPassword123!', 'role': 'buyer',
    });
    await admin.request('/api/login', body: {
      'email': 'buyer@example.com', 'password': 'StrongPassword123!',
    });
    await expectLater(admin.request('/api/admin/users', authorized: true,
      method: 'GET'), throwsA(isA<OfflineApiException>()));
    await expectLater(admin.request('/api/listings', authorized: true, body: {
      'type': 'product', 'title': 'Copra', 'quantity': '10',
      'unit': 'kg', 'price': '100', 'location': 'Poblacion',
    }), throwsA(isA<OfflineApiException>()));
  });
}
