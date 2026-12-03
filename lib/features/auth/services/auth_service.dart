import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class AuthException implements Exception {
  const AuthException(this.message, {this.retryAfter = 0});
  final String message;
  final int retryAfter;
}

class AuthUser {
  const AuthUser({required this.name, required this.email, required this.role, this.verificationStatus = 'unverified', this.verificationReason = '', this.emailVerified = false, this.emailVerifiedAt = ''});
  final String name;
  final String email;
  final String role;
  final String verificationStatus;
  final String verificationReason;
  final bool emailVerified;
  final String emailVerifiedAt;
  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    name: json['name'] as String,
    email: json['email'] as String,
    role: json['role'] as String? ?? 'farmer',
    verificationStatus: json['verification_status'] as String? ?? 'unverified',
    verificationReason: json['verification_reason'] as String? ?? '',
    emailVerified: json['email_verified'] as bool? ?? false,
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
  });
  final String name;
  final String email;
  final String role;
  final String verificationStatus;
  final String verificationNote;
  final String accountStatus;
  factory AccountSummary.fromJson(Map<String, dynamic> json) => AccountSummary(
    name: json['name'] as String,
    email: json['email'] as String,
    role: json['role'] as String? ?? 'farmer',
    verificationStatus: json['verification_status'] as String? ?? 'unverified',
    verificationNote: json['verification_note'] as String? ?? '',
    accountStatus: json['account_status'] as String? ?? 'active',
  );
}

class AuthService extends ChangeNotifier {
  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:5000',
  );
  String? _token;
  AuthUser? currentUser;
  bool get isAuthenticated => _token != null;

  Future<Map<String, dynamic>> request(
    String path, {
    Map<String, String>? body,
    bool authorized = false,
    String method = 'POST',
  }) async {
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
              .timeout(Duration(seconds: path.startsWith('/api/email-verification/request') ||
                  path.startsWith('/api/email-verification/resend') ? 25 : 8));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400) {
        if (authorized && (response.statusCode == 401 || (response.statusCode == 403 && data['error'] == 'This account is suspended.'))) logout();
        throw AuthException(
          data['error'] as String? ?? 'Request failed. Please try again.',
          retryAfter: data['retry_after'] as int? ?? 0,
        );
      }
      return data;
    } on AuthException {
      rethrow;
    } on TimeoutException {
      throw const AuthException(
        'The server did not respond. Check Flask and HBase REST.',
      );
    } on FormatException {
      throw const AuthException(
        'Unexpected server response. Please try again.',
      );
    } on TypeError {
      throw const AuthException('Unexpected server response. Please try again.');
    } catch (_) {
      throw const AuthException(
        'Cannot reach the backend. Check Flask on port 5000 and the browser CORS settings.',
      );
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

  Future<void> login(String email, String password) async {
    final data = await request(
      '/api/login',
      body: {'email': email.trim().toLowerCase(), 'password': password},
    );
    _token = data['token'] as String;
    currentUser = AuthUser.fromJson(data['user'] as Map<String, dynamic>);
    notifyListeners();
  }

  Future<AuthUser> getMe() async {
    if (_token == null) throw const AuthException('Please log in.');
    currentUser = AuthUser.fromJson(await request('/api/me', authorized: true));
    notifyListeners();
    return currentUser!;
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
    _token = null;
    currentUser = null;
    notifyListeners();
  }
}
