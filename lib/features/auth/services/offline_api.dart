import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:copramart/features/auth/utils/auth_validation.dart';

class OfflineApiException implements Exception {
  const OfflineApiException(this.message);
  final String message;
}

class OfflineApi {
  static const _channel = MethodChannel('copramart/offline_store');
  String? _sessionEmail;

  void logout() => _sessionEmail = null;

  Future<Map<String, dynamic>?> _get(String bucket, String key) async {
    final value = await _channel.invokeMethod<String>('get', {
      'bucket': bucket, 'key': key,
    });
    return value == null ? null : (jsonDecode(value) as Map).cast<String, dynamic>();
  }

  Future<List<Map<String, dynamic>>> _all(String bucket) async {
    final values = await _channel.invokeListMethod<String>('all', {'bucket': bucket}) ?? [];
    return values.map((value) => (jsonDecode(value) as Map).cast<String, dynamic>()).toList();
  }

  Future<void> _put(String bucket, String key, Map<String, dynamic> value) =>
      _channel.invokeMethod<void>('put', {
        'bucket': bucket, 'key': key, 'value': jsonEncode(value),
      });

  Future<void> _delete(String bucket, String key) =>
      _channel.invokeMethod<void>('delete', {'bucket': bucket, 'key': key});

  Future<String> _hash(String password) async =>
      (await _channel.invokeMethod<String>('hashPassword', {'password': password}))!;

  Future<bool> _verify(String password, String stored) async =>
      await _channel.invokeMethod<bool>('verifyPassword', {
        'password': password, 'stored': stored,
      }) ?? false;

  String _id() {
    final random = Random.secure();
    final values = List<int>.generate(16, (_) => random.nextInt(256));
    return values.map((value) => value.toRadixString(16).padLeft(2, '0')).join();
  }

  String get _now => DateTime.now().toUtc().toIso8601String();

  Map<String, dynamic> _publicUser(Map<String, dynamic> user) {
    return {
      'name': user['name'], 'email': user['email'], 'role': user['role'],
      'verification_status': user['verification_status'] ?? 'unverified',
      'verification_note': user['verification_note'] ?? '',
      'verification_reason': user['verification_reason'] ?? '',
      'account_status': user['account_status'] ?? 'active',
      'email_verified': user['email_verified'] == true,
      'email_verified_at': user['email_verified_at'] ?? '',
    };
  }

  Future<bool> canSetupAdmin() async => (await _all('users')).isEmpty;

  Future<Map<String, dynamic>> _register(Map<String, String> body, {bool admin = false}) async {
    final name = (body['name'] ?? '').trim();
    final email = (body['email'] ?? '').trim().toLowerCase();
    final password = body['password'] ?? '';
    final role = admin ? 'admin' : body['role'] ?? 'farmer';
    if (name.isEmpty || name.length > 100 || validateEmail(email) != null) {
      throw const OfflineApiException('Enter a valid name and email address.');
    }
    if (validateRegistrationPassword(password) != null) {
      throw const OfflineApiException('Use 12-128 characters with uppercase and lowercase letters, a number, a symbol, and no spaces.');
    }
    if (!admin && !{'farmer', 'buyer', 'hauler'}.contains(role)) {
      throw const OfflineApiException('Choose Farmer, Buyer, or Hauling Provider.');
    }
    if (admin && !await canSetupAdmin()) {
      throw const OfflineApiException('Device administrator setup is only available before the first account.');
    }
    if (await _get('users', email) != null) {
      throw const OfflineApiException('Email is already registered on this phone.');
    }
    await _put('users', email, {
      'name': name, 'email': email, 'role': role,
      'password_hash': await _hash(password),
      'account_status': 'active', 'verification_status': 'unverified',
      'verification_note': '', 'verification_reason': '',
      'email_verified': false, 'email_verified_at': '',
    });
    return {'message': 'Account created on this phone. Please log in.'};
  }

  Future<Map<String, dynamic>> _login(Map<String, String> body) async {
    final email = (body['email'] ?? '').trim().toLowerCase();
    final user = await _get('users', email);
    if (user == null || !await _verify(body['password'] ?? '', user['password_hash'] as String)) {
      throw const OfflineApiException('Incorrect email or password.');
    }
    if (user['account_status'] == 'suspended') {
      throw const OfflineApiException('This account is suspended.');
    }
    _sessionEmail = email;
    return {'token': 'device-session', 'user': _publicUser(user)};
  }

  Future<Map<String, dynamic>> _currentUser() async {
    final email = _sessionEmail;
    if (email == null) throw const OfflineApiException('Please log in.');
    final user = await _get('users', email);
    if (user == null || user['account_status'] == 'suspended') {
      _sessionEmail = null;
      throw const OfflineApiException('This account is unavailable.');
    }
    return user;
  }

  Future<Map<String, dynamic>> _admin() async {
    final user = await _currentUser();
    if (user['role'] != 'admin') throw const OfflineApiException('Admin access required.');
    return user;
  }

  Future<Map<String, dynamic>> request(String path, {
    Map<String, String>? body, bool authorized = false, String method = 'POST',
  }) async {
    final input = body ?? <String, String>{};
    if (path == '/api/register' && method == 'POST') return _register(input);
    if (path == '/api/offline/admin/setup' && method == 'POST') {
      return _register(input, admin: true);
    }
    if (path == '/api/login' && method == 'POST') return _login(input);
    if (!authorized) throw const OfflineApiException('Please log in.');
    final user = await _currentUser();
    if (path == '/api/me' && method == 'PATCH') {
      final name = (input['name'] ?? '').trim();
      if (name.isEmpty || name.length > 100) {
        throw const OfflineApiException('Enter a name of 1 to 100 characters.');
      }
      user['name'] = name;
      await _put('users', user['email'] as String, user);
      return {'name': name};
    }
    if (path == '/api/me') return _publicUser(user);
    if (path == '/api/account/password' && method == 'POST') {
      final current = input['current_password'] ?? '';
      final next = input['new_password'] ?? '';
      if (!await _verify(current, user['password_hash'] as String)) {
        throw const OfflineApiException('Current password is incorrect.');
      }
      if (validateRegistrationPassword(next) != null || next == current) {
        throw const OfflineApiException('Choose a different strong password.');
      }
      user['password_hash'] = await _hash(next);
      await _put('users', user['email'] as String, user);
      return {'message': 'Password changed.', 'token': 'device-session'};
    }
    if (path.startsWith('/api/email-verification/')) {
      throw const OfflineApiException('Email verification requires internet and is unavailable in offline mode.');
    }
    if (path == '/api/verification' && method == 'POST') {
      final note = (input['note'] ?? '').trim();
      if (user['role'] == 'admin' || note.length < 10 || note.length > 500) {
        throw const OfflineApiException('Enter a verification note of 10 to 500 characters.');
      }
      user['verification_status'] = 'pending';
      user['verification_note'] = note;
      user['verification_reason'] = '';
      await _put('users', user['email'] as String, user);
      return {'verification_status': 'pending'};
    }
    if (path.startsWith('/api/listings')) {
      return _listings(path, method, input, user);
    }
    if (path == '/api/reports' && method == 'POST') {
      final listing = await _get('listings', input['listing_id'] ?? '');
      final description = (input['description'] ?? '').trim();
      const categories = {'fake_account', 'suspicious_buyer', 'misleading_price',
        'incorrect_product', 'incorrect_purchasing_requirements', 'false_transport',
        'incorrect_location', 'inappropriate_listing', 'suspicious_activity',
        'general_feedback', 'other'};
      if (listing == null || !categories.contains(input['category']) ||
          description.length < 10 || description.length > 1000) {
        throw const OfflineApiException('Choose a listing and describe the concern in 10 to 1000 characters.');
      }
      final item = <String, dynamic>{
        'id': _id(), 'reporter_email': user['email'],
        'listing_id': listing['id'], 'reported_email': listing['owner_email'],
        'listing_title': listing['title'], 'category': input['category'] ?? 'other',
        'description': description, 'status': 'pending', 'admin_note': '',
        'created_at': _now, 'updated_at': _now,
      };
      await _put('reports', item['id'] as String, item);
      return {'id': item['id'], 'status': 'pending'};
    }
    if (path == '/api/reports/mine') {
      return {'reports': (await _all('reports')).where((r) => r['reporter_email'] == user['email'])
          .map((r) => Map<String, dynamic>.from(r)..remove('admin_note')..remove('reported_email')).toList()};
    }
    if (path.startsWith('/api/admin/')) return _adminRequest(path, method, input);
    throw const OfflineApiException('This feature is unavailable in offline mode.');
  }

  Future<Map<String, dynamic>> _listings(String path, String method,
      Map<String, String> body, Map<String, dynamic> user) async {
    final uri = Uri.parse(path);
    if (uri.path == '/api/listings' && method == 'GET') {
      final kind = uri.queryParameters['type'];
      final users = {for (final account in await _all('users')) account['email']: account};
      final records = await _all('listings');
      final visible = records.where((item) =>
          (kind == null || item['type'] == kind) &&
          (user['role'] == 'admin' || users[item['owner_email']]?['account_status'] == 'active'))
          .map((item) {
        final copy = Map<String, dynamic>.from(item);
        copy['is_owner'] = item['owner_email'] == user['email'];
        copy['owner_verified'] = users[item['owner_email']]?['verification_status'] == 'verified';
        if (copy['is_owner'] != true && user['role'] != 'admin') copy.remove('owner_email');
        return copy;
      }).toList()..sort((a, b) => (b['updated_at'] as String).compareTo(a['updated_at'] as String));
      return {'listings': visible};
    }
    if (uri.path == '/api/listings' && method == 'POST') {
      final kind = body['type'];
      const roles = {'product': 'farmer', 'demand': 'buyer', 'hauling': 'hauler'};
      if (roles[kind] != user['role']) {
        throw const OfflineApiException('Your account cannot create this listing type.');
      }
      final fields = _listingFields(body, kind!);
      final item = <String, dynamic>{
        ...fields, 'id': _id(), 'type': kind,
        'owner_email': user['email'], 'owner_name': user['name'],
        'created_at': _now, 'updated_at': _now,
      };
      await _put('listings', item['id'] as String, item);
      return {'listing': item};
    }
    if (uri.pathSegments.length == 3 && uri.pathSegments[0] == 'api' &&
        uri.pathSegments[1] == 'listings') {
      final id = uri.pathSegments[2];
      final item = await _get('listings', id);
      if (item == null) throw const OfflineApiException('Listing not found.');
      if (item['owner_email'] != user['email'] && user['role'] != 'admin') {
        throw const OfflineApiException('You cannot change this listing.');
      }
      if (method == 'DELETE') {
        await _delete('listings', id);
        return {'message': 'Listing removed.'};
      }
      if (method == 'PATCH') {
        item.addAll(_listingFields(body, item['type'] as String));
        item['updated_at'] = _now;
        await _put('listings', id, item);
        return {'listing': item};
      }
    }
    throw const OfflineApiException('Unknown listing request.');
  }

  Map<String, String> _listingFields(Map<String, String> body, String kind) {
    const required = {
      'product': ['title', 'quantity', 'unit', 'price', 'location'],
      'demand': ['title', 'quantity', 'unit', 'location'],
      'hauling': ['title', 'capacity', 'rate_basis', 'location'],
    };
    final fields = required[kind];
    if (fields == null) throw const OfflineApiException('Choose a listing type.');
    for (final field in fields) {
      final value = (body[field] ?? '').trim();
      if (value.isEmpty || value.length > 160) {
        throw OfflineApiException('Enter a valid ${field.replaceAll('_', ' ')}.');
      }
    }
    for (final field in ['quantity', 'price', 'capacity', 'rate', 'sack_weight_kg']) {
      final value = (body[field] ?? '').trim();
      if (value.isNotEmpty && (double.tryParse(value) == null ||
          !double.parse(value).isFinite || double.parse(value) <= 0)) {
        throw OfflineApiException('Enter a positive ${field.replaceAll('_', ' ')}.');
      }
    }
    for (final field in ['description', 'contact']) {
      if ((body[field] ?? '').length > 1000) {
        throw OfflineApiException('Enter a shorter $field.');
      }
    }
    if (kind != 'hauling' && !{'kg', 'sack'}.contains(body['unit'])) {
      throw const OfflineApiException('Choose kg or sack.');
    }
    if (kind == 'hauling' &&
        !{'trip', 'km', 'kg', 'negotiable'}.contains(body['rate_basis'])) {
      throw const OfflineApiException('Choose a valid rate basis.');
    }
    if (kind == 'hauling' && body['rate_basis'] != 'negotiable' &&
        (body['rate'] ?? '').trim().isEmpty) {
      throw const OfflineApiException('Enter a transportation rate.');
    }
    final allowed = switch (kind) {
      'product' => {'available', 'reserved', 'sold'},
      'demand' => {'open', 'fulfilled', 'closed'},
      _ => {'available', 'unavailable'},
    };
    final status = body['status'] ?? allowed.first;
    if (!allowed.contains(status)) throw const OfflineApiException('Choose a valid status.');
    final lat = (body['latitude'] ?? '').trim();
    final lon = (body['longitude'] ?? '').trim();
    if (lat.isEmpty != lon.isEmpty ||
        (lat.isNotEmpty && (double.tryParse(lat) == null || double.tryParse(lon) == null ||
            !double.parse(lat).isFinite || !double.parse(lon).isFinite ||
            double.parse(lat).abs() > 85 || double.parse(lon).abs() > 180))) {
      throw const OfflineApiException('Enter valid approximate coordinates.');
    }
    return {
      for (final key in ['title', 'quantity', 'unit', 'price', 'capacity', 'rate',
        'rate_basis', 'location', 'description', 'contact', 'sack_weight_kg'])
        key: (body[key] ?? '').trim(),
      'latitude': lat.isEmpty ? '' : double.parse(lat).toStringAsFixed(2),
      'longitude': lon.isEmpty ? '' : double.parse(lon).toStringAsFixed(2),
      'status': status,
    };
  }

  Future<Map<String, dynamic>> _adminRequest(String path, String method,
      Map<String, String> body) async {
    final admin = await _admin();
    final users = await _all('users');
    if (path == '/api/admin/users') {
      return {'users': users.map(_publicUser).toList()};
    }
    if (path == '/api/admin/verifications' && method == 'GET') {
      return {'requests': users.where((u) => u['verification_status'] == 'pending')
          .map(_publicUser).toList()};
    }
    if (path.startsWith('/api/admin/verifications/') && method == 'PATCH') {
      final email = Uri.decodeComponent(path.substring('/api/admin/verifications/'.length));
      final target = await _get('users', email);
      if (target == null || target['verification_status'] != 'pending') {
        throw const OfflineApiException('No pending request for this account.');
      }
      if (!{'verified', 'rejected'}.contains(body['decision']) ||
          (body['decision'] == 'rejected' && (body['reason'] ?? '').trim().isEmpty)) {
        throw const OfflineApiException('Choose approve or reject and provide a reason.');
      }
      target['verification_status'] = body['decision'];
      target['verification_reason'] = (body['reason'] ?? '').trim();
      target['verification_note'] = '';
      await _put('users', email, target);
      return {'email': email, 'verification_status': body['decision']};
    }
    if (path == '/api/admin/users/status' && method == 'PATCH') {
      final email = (body['email'] ?? '').toLowerCase();
      final target = await _get('users', email);
      if (target == null || !{'active', 'suspended'}.contains(body['status']) ||
          (email == admin['email'] && body['status'] == 'suspended')) {
        throw const OfflineApiException('Invalid account status change.');
      }
      target['account_status'] = body['status'];
      await _put('users', email, target);
      return {'email': email, 'account_status': body['status']};
    }
    if (path == '/api/admin/users/role' && method == 'PATCH') {
      final email = (body['email'] ?? '').toLowerCase();
      final target = await _get('users', email);
      if (target == null || target['role'] == 'admin' ||
          !{'farmer', 'buyer', 'hauler'}.contains(body['role']) ||
          (email == admin['email'] && body['role'] != 'admin')) {
        throw const OfflineApiException('Invalid account role change.');
      }
      target['role'] = body['role'];
      await _put('users', email, target);
      return {'email': email, 'role': body['role']};
    }
    final reports = await _all('reports');
    if (path == '/api/admin/reports' && method == 'GET') {
      return {'reports': reports};
    }
    if (path.startsWith('/api/admin/reports/') && method == 'PATCH') {
      final id = path.substring('/api/admin/reports/'.length);
      final report = await _get('reports', id);
      if (report == null || !{'under_review', 'resolved', 'dismissed'}.contains(body['status']) ||
          (body['note'] ?? '').trim().length < 5) {
        throw const OfflineApiException('Choose a status and enter an administrative note.');
      }
      report['status'] = body['status'];
      report['admin_note'] = body['note']!.trim();
      report['updated_at'] = _now;
      await _put('reports', id, report);
      return {'id': id, 'status': body['status']};
    }
    if (path == '/api/admin/summary') {
      final listings = await _all('listings');
      return {
        'users_by_role': {for (final role in ['admin', 'farmer', 'buyer', 'hauler'])
          role: users.where((u) => u['role'] == role).length},
        'listings_by_type': {for (final kind in ['product', 'demand', 'hauling'])
          kind: listings.where((i) => i['type'] == kind).length},
        'reports_by_status': {for (final status in ['pending', 'under_review', 'resolved', 'dismissed'])
          status: reports.where((r) => r['status'] == status).length},
        'total_users': users.length, 'total_listings': listings.length,
        'total_reports': reports.length,
      };
    }
    throw const OfflineApiException('Unknown administrator request.');
  }
}
