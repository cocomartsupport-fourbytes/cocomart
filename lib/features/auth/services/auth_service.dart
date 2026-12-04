import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:copramart/features/auth/services/offline_api.dart';

class AuthException implements Exception {
  const AuthException(this.message, {this.retryAfter = 0, this.statusCode});
  final String message;
  final int retryAfter;
  final int? statusCode;
}

class AuthUser {
  const AuthUser({required this.name, required this.email, required this.role, this.verificationStatus = 'unverified', this.verificationReason = '', this.emailVerified = false, this.emailVerifiedAt = ''});
  final String name;
  final String email;
  final String role;
  final String verificationStatus;
  final String verificationReason;
  final bool? emailVerified;
  final String emailVerifiedAt;
  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    name: json['name'] as String,
    email: json['email'] as String,
    role: json['role'] as String? ?? 'farmer',
    verificationStatus: json['verification_status'] as String? ?? 'unverified',
    verificationReason: json['verification_reason'] as String? ?? '',
    emailVerified: json['email_verified'] as bool?,
    emailVerifiedAt: json['email_verified_at'] as String? ?? '',
  );
}

class AccountSummary {
  const AccountSummary({
    required this.name,
    required this.email,
    required this.role,
    this.verificationStatus = 'unverified',
    this.verificationNote = '',
    this.accountStatus = 'active',
    this.emailVerified,
    this.emailVerifiedAt = '',
    this.createdAt = '',
    this.id = '',
  });
  final String name;
  final String email;
  final String role;
  final String verificationStatus;
  final String verificationNote;
  final String accountStatus;
  final bool? emailVerified;
  final String emailVerifiedAt;
  final String createdAt;
  final String id;
  factory AccountSummary.fromJson(Map<String, dynamic> json) => AccountSummary(
    name: json['name'] as String,
    email: json['email'] as String,
    role: json['role'] as String? ?? 'farmer',
    verificationStatus: json['verification_status'] as String? ?? 'unverified',
    verificationNote: json['verification_note'] as String? ?? '',
    accountStatus: json['account_status'] as String? ?? 'active',
    emailVerified: json['email_verified'] as bool?,
    emailVerifiedAt: json['email_verified_at'] as String? ?? '',
    createdAt: json['created_at'] as String? ?? '',
    id: json['id'] as String? ?? '',
  );
}

class AuthService extends ChangeNotifier {
  static const _sessionStorage = FlutterSecureStorage();
  static const _sessionKey = 'cocomart.session.v1';
  static const _phoneOffline = bool.fromEnvironment('PHONE_OFFLINE', defaultValue: false);
  static bool get isOffline => !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android && _phoneOffline;
  final OfflineApi _offline = OfflineApi();
  static const _configuredBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
  );
  static String get baseUrl {
    if (_configuredBaseUrl.isNotEmpty) return _configuredBaseUrl.replaceAll(RegExp(r'/$'), '');
    if (kIsWeb) {
      // The built web app shares an origin with /api. For a separate Flutter
      // dev server, pass API_BASE_URL via --dart-define.
      return Uri.base.origin;
    }
    return 'http://10.0.2.2:5000';
  }
  String? _token;
  AuthUser? currentUser;
  bool get isAuthenticated => _token != null;

  Future<Map<String, dynamic>> request(
    String path, {
    Map<String, String>? body,
    bool authorized = false,
    String method = 'POST',
  }) async {
    if (authorized && _token == null && !isOffline) {
      throw const AuthException('Your session has ended. Please sign in again.', statusCode: 401);
    }
    if (isOffline) {
      try {
        return await _offline.request(path, body: body, authorized: authorized,
          method: method == 'POST' && body == null ? 'GET' : method);
      } on OfflineApiException catch (error) {
        throw AuthException(error.message);
      } on PlatformException {
        throw const AuthException('Phone storage is unavailable. Restart CocoMart and try again.');
      }
    }
    try {
      final headers = <String, String>{'Content-Type': 'application/json'};
      if (authorized) headers['Authorization'] = 'Bearer $_token';
      final uri = Uri.parse('$baseUrl$path');
      final response =
          await (method == 'DELETE'
                  ? http.delete(uri, headers: headers)
                  : method == 'PATCH'
                  ? http.patch(uri, headers: headers, body: jsonEncode(body))
                  : body == null
                  ? http.get(uri, headers: headers)
                  : http.post(uri, headers: headers, body: jsonEncode(body)))
              .timeout(Duration(seconds: path == '/api/register' ||
                  path.startsWith('/api/email-verification/request') ||
                  path.startsWith('/api/email-verification/resend') ? 25 : 8));
      Map<String, dynamic> data;
      try {
        data = jsonDecode(response.body) as Map<String, dynamic>;
      } on FormatException {
        if (response.statusCode == 404) {
          throw const AuthException('This feature is unavailable on the connected server. Check the API address and restart the updated backend.', statusCode: 404);
        }
        throw const AuthException('The server returned an unexpected response. Please try again.');
      }
      if (response.statusCode >= 400) {
        final serverMessage = data['error'] is String ? data['error'] as String : '';
        final invalidSession = response.statusCode == 401 &&
            (serverMessage.toLowerCase().contains('session') || serverMessage.toLowerCase().contains('log in') ||
             serverMessage == 'Account no longer exists.');
        if (authorized && (invalidSession || (response.statusCode == 403 && serverMessage == 'This account is not active.'))) logout();
        throw AuthException(
          response.statusCode == 403 && serverMessage != 'This account is not active.'
              ? 'You do not have permission to access this feature.'
              : response.statusCode >= 500
                  ? 'The server is temporarily unavailable. Please try again.'
                  : serverMessage.isNotEmpty ? serverMessage : 'Request failed. Please try again.',
          retryAfter: data['retry_after'] as int? ?? 0,
          statusCode: response.statusCode,
        );
      }
      return data;
    } on AuthException {
      rethrow;
    } on TimeoutException {
      throw const AuthException(
        'Unable to connect to CocoMart. Check your internet and Tailscale connection; the host server may be offline. Retry connection.',
      );
    } on FormatException {
      throw const AuthException(
        'Unexpected server response. Please try again.',
      );
    } on TypeError {
      throw const AuthException('Unexpected server response. Please try again.');
    } catch (_) {
      throw const AuthException(
        'Unable to connect to CocoMart. Check your internet and Tailscale connection; the host server may be offline. Retry connection.',
      );
    }
  }

  Future<bool> canSetupOfflineAdmin() =>
      isOffline ? _offline.canSetupAdmin() : Future.value(false);

  Future<void> setupOfflineAdmin(String name, String email, String password) async {
    if (!isOffline) throw const AuthException('Device setup is only available offline.');
    try {
      await _offline.request('/api/offline/admin/setup',
        body: {'name': name, 'email': email, 'password': password});
    } on OfflineApiException catch (error) {
      throw AuthException(error.message);
    }
  }

  Future<void> register(
    String name,
    String email,
    String password, {
    String role = 'farmer',
  }) async {
    await request(
      '/api/register',
      body: {
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
        'role': role,
      },
    );
  }

  Future<void> verifyRegistration(String email, String code) async {
    await request('/api/register/verify', body: {
      'email': email.trim().toLowerCase(),
      'code': code.trim(),
    });
  }

  Future<void> login(String email, String password) async {
    final data = await request(
      '/api/login',
      body: {'email': email.trim().toLowerCase(), 'password': password},
    );
    _token = data['token'] as String;
    currentUser = AuthUser.fromJson(data['user'] as Map<String, dynamic>);
    await _saveSession();
    notifyListeners();
  }

  Future<void> _saveSession() async {
    if (isOffline || _token == null) return;
    try {
      await _sessionStorage.write(key: _sessionKey, value: _token);
    } on PlatformException {
      // The current login remains valid in memory if device storage fails.
    }
  }

  Future<void> restoreSession() async {
    if (isOffline) return;
    try {
      final saved = await _sessionStorage.read(key: _sessionKey);
      if (saved == null || saved.isEmpty) return;
      _token = saved;
      await getMe();
    } on AuthException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) logout();
      _token = null;
      currentUser = null;
    } on PlatformException {
      _token = null;
      currentUser = null;
    }
  }

  Future<AuthUser> getMe() async {
    if (_token == null) throw const AuthException('Please log in.');
    currentUser = AuthUser.fromJson(await request('/api/me', authorized: true));
    notifyListeners();
    return currentUser!;
  }

  Future<void> changePassword(String current, String next) async {
    final data = await request('/api/account/password', authorized: true,
      body: {'current_password': current, 'new_password': next});
    _token = data['token'] as String;
    await _saveSession();
    notifyListeners();
  }

  Future<void> updateName(String name) async {
    await request('/api/me', authorized: true, method: 'PATCH', body: {'name': name});
    await getMe();
  }

  Future<List<AccountSummary>> getAdminUsers() async {
    if (_token == null) throw const AuthException('Please log in.');
    final data = await request('/api/admin/users', authorized: true);
    return (data['users'] as List<dynamic>)
        .map((item) => AccountSummary.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> updateUserRole(String email, String role) async {
    if (_token == null) throw const AuthException('Please log in.');
    await request(
      '/api/admin/users/role',
      authorized: true,
      method: 'PATCH',
      body: {'email': email, 'role': role},
    );
  }

  Future<List<AccountSummary>> getPendingVerifications() async {
    final data = await request('/api/admin/verifications', authorized: true);
    return (data['requests'] as List<dynamic>)
        .map((item) => AccountSummary.fromJson(item as Map<String, dynamic>)).toList();
  }

  Future<void> decideVerification(String email, String decision, String reason) async {
    await request('/api/admin/verifications/${Uri.encodeComponent(email)}',
      authorized: true, method: 'PATCH', body: {'decision': decision, 'reason': reason});
  }

  void logout() {
    _offline.logout();
    if (!isOffline) {
      unawaited(_sessionStorage.delete(key: _sessionKey).catchError((Object _) {}));
    }
    _token = null;
    currentUser = null;
    notifyListeners();
  }
}
