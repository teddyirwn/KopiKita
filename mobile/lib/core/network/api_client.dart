import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../features/auth/models/user_model.dart';
import '../config/app_config.dart';
import 'api_exception.dart';
import 'api_response.dart';

class AuthSessionData {
  const AuthSessionData({
    required this.token,
    required this.user,
  });

  factory AuthSessionData.fromJson(Map<String, dynamic> json) {
    final userJson = json['user'];
    if (userJson is! Map<String, dynamic>) {
      throw const ApiException(
        statusCode: 500,
        code: 'INVALID_RESPONSE',
        message: 'Data pengguna tidak valid pada respons server.',
      );
    }
    return AuthSessionData(
      token: json['token'] as String? ?? '',
      user: UserModel.fromJson(userJson),
    );
  }

  final String token;
  final UserModel user;
}

class _MockUserRecord {
  const _MockUserRecord({
    required this.user,
    required this.password,
  });

  final UserModel user;
  final String password;
}

/// Central HTTP + In-App Mock API client for KopiKita `/api/v1`.
class ApiClient {
  ApiClient({
    required this.config,
    http.Client? httpClient,
    DateTime Function()? nowProvider,
  })  : _httpClient = httpClient ?? http.Client(),
        _nowProvider = nowProvider ?? DateTime.now;

  final AppConfig config;
  final http.Client _httpClient;
  final DateTime Function() _nowProvider;

  // In-memory mock store synced with `mock-api/server.php` and PRD §7.4.
  final List<_MockUserRecord> _mockUsers = <_MockUserRecord>[
    const _MockUserRecord(
      user: UserModel(
        id: 1,
        name: 'Budi Santoso',
        email: 'customer1@kopikita.test',
        phoneNumber: '081234567890',
        role: 'customer',
      ),
      password: 'password',
    ),
    const _MockUserRecord(
      user: UserModel(
        id: 2,
        name: 'Barista Sudirman',
        email: 'barista.sudirman@kopikita.test',
        phoneNumber: null,
        role: 'barista',
        outletId: 1,
      ),
      password: 'password',
    ),
    const _MockUserRecord(
      user: UserModel(
        id: 3,
        name: 'Barista Kuningan',
        email: 'barista.kuningan@kopikita.test',
        phoneNumber: null,
        role: 'barista',
        outletId: 2,
      ),
      password: 'password',
    ),
    const _MockUserRecord(
      user: UserModel(
        id: 4,
        name: 'Admin KopiKita',
        email: 'admin@kopikita.test',
        phoneNumber: null,
        role: 'admin',
      ),
      password: 'password',
    ),
  ];

  final Map<String, int> _mockTokens = <String, int>{};
  int _nextMockUserId = 15;
  int _mockTokenCounter = 1;

  Future<ApiResponse<AuthSessionData>> register({
    required String name,
    required String email,
    required String phoneNumber,
    required String password,
  }) async {
    if (config.useMockApi) {
      return _mockRegister(
        name: name,
        email: email,
        phoneNumber: phoneNumber,
        password: password,
      );
    }

    final json = await _sendJson(
      method: 'POST',
      path: '/auth/register',
      body: <String, dynamic>{
        'name': name.trim(),
        'email': email.trim(),
        'phone_number': phoneNumber.trim(),
        'password': password,
      },
    );

    return ApiResponse.fromEnvelope<AuthSessionData>(
      json,
      (data) => AuthSessionData.fromJson(data as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<AuthSessionData>> login({
    required String email,
    required String password,
  }) async {
    if (config.useMockApi) {
      return _mockLogin(email: email, password: password);
    }

    final json = await _sendJson(
      method: 'POST',
      path: '/auth/login',
      body: <String, dynamic>{
        'email': email.trim(),
        'password': password,
      },
    );

    final response = ApiResponse.fromEnvelope<AuthSessionData>(
      json,
      (data) => AuthSessionData.fromJson(data as Map<String, dynamic>),
    );

    if (!response.data.user.isCustomer) {
      throw const ApiException(
        statusCode: 403,
        code: 'FORBIDDEN',
        message:
            'Akun staf (barista/admin) hanya dapat masuk melalui Dashboard Web KopiKita.',
      );
    }

    return response;
  }

  Future<ApiResponse<void>> logout(String token) async {
    if (config.useMockApi) {
      _mockTokens.remove(token);
      return ApiResponse<void>(
        success: true,
        message: 'Logout berhasil',
        rawServerTime: _currentWibIso(),
        data: null,
      );
    }

    final json = await _sendJson(
      method: 'POST',
      path: '/auth/logout',
      token: token,
    );

    return ApiResponse.fromEnvelope<void>(json, (_) {});
  }

  Future<ApiResponse<UserModel>> getMe(String token) async {
    if (config.useMockApi) {
      return _mockGetMe(token);
    }

    final json = await _sendJson(
      method: 'GET',
      path: '/auth/me',
      token: token,
    );

    final response = ApiResponse.fromEnvelope<UserModel>(
      json,
      (data) => UserModel.fromJson(data as Map<String, dynamic>),
    );

    if (!response.data.isCustomer) {
      throw const ApiException(
        statusCode: 403,
        code: 'FORBIDDEN',
        message:
            'Akun staf (barista/admin) hanya dapat mengakses Dashboard Web KopiKita.',
      );
    }

    return response;
  }

  Future<Map<String, dynamic>> _sendJson({
    required String method,
    required String path,
    String? token,
    Map<String, dynamic>? body,
    Map<String, String>? queryParameters,
  }) async {
    final uri = config.buildUri(path, queryParameters);
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      if (config.mockScenario != null && config.mockScenario!.isNotEmpty)
        'X-Mock-Scenario': config.mockScenario!,
    };

    late http.Response response;
    try {
      final encodedBody = body != null ? jsonEncode(body) : null;
      switch (method.toUpperCase()) {
        case 'GET':
          response = await _httpClient
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 15));
        case 'POST':
          response = await _httpClient
              .post(uri, headers: headers, body: encodedBody)
              .timeout(const Duration(seconds: 15));
        case 'PATCH':
          response = await _httpClient
              .patch(uri, headers: headers, body: encodedBody)
              .timeout(const Duration(seconds: 15));
        case 'PUT':
          response = await _httpClient
              .put(uri, headers: headers, body: encodedBody)
              .timeout(const Duration(seconds: 15));
        case 'DELETE':
          response = await _httpClient
              .delete(uri, headers: headers, body: encodedBody)
              .timeout(const Duration(seconds: 15));
        default:
          throw UnsupportedError('HTTP method $method tidak didukung.');
      }
    } catch (error) {
      throw ApiException(
        statusCode: 0,
        code: 'NETWORK_ERROR',
        message:
            'Tidak dapat terhubung ke server API (${config.apiBaseUrl}). '
            'Aktifkan Mode Mock atau pastikan server berjalan.',
        details: error.toString(),
      );
    }

    Map<String, dynamic> decoded;
    try {
      final raw = jsonDecode(response.body);
      if (raw is! Map<String, dynamic>) {
        throw const FormatException('Root JSON bukan objek.');
      }
      decoded = raw;
    } catch (_) {
      throw ApiException(
        statusCode: response.statusCode,
        code: 'INVALID_JSON',
        message: 'Respons server tidak sesuai format JSON yang diharapkan.',
      );
    }

    final isSuccessFlag = decoded['success'] as bool?;
    if (response.statusCode >= 400 || isSuccessFlag == false) {
      throw ApiException.fromResponseMap(
        statusCode: response.statusCode,
        body: decoded,
      );
    }

    return decoded;
  }

  Future<ApiResponse<AuthSessionData>> _mockRegister({
    required String name,
    required String email,
    required String phoneNumber,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final cleanedPhone = phoneNumber.trim().replaceAll(RegExp(r'[\s\-]'), '');

    if (name.trim().isEmpty) {
      throw const ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Nama lengkap wajib diisi.',
        details: <String, dynamic>{'field': 'name'},
      );
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalizedEmail)) {
      throw const ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Format email tidak valid.',
        details: <String, dynamic>{'field': 'email'},
      );
    }
    if (!RegExp(r'^(?:\+62|62|0)8[1-9][0-9]{7,11}$').hasMatch(cleanedPhone)) {
      throw const ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message:
            'Nomor HP harus format Indonesia yang valid (mis. 081234567890).',
        details: <String, dynamic>{'field': 'phone_number'},
      );
    }
    if (password.length < 6) {
      throw const ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Kata sandi minimal 6 karakter.',
        details: <String, dynamic>{'field': 'password'},
      );
    }

    final emailTaken = _mockUsers.any(
      (record) => record.user.email.toLowerCase() == normalizedEmail,
    );
    if (emailTaken) {
      throw const ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Email sudah terdaftar. Silakan masuk dengan akun Anda.',
        details: <String, dynamic>{'field': 'email'},
      );
    }

    final newUser = UserModel(
      id: _nextMockUserId++,
      name: name.trim(),
      email: normalizedEmail,
      phoneNumber: cleanedPhone,
      role: 'customer',
    );
    _mockUsers.add(_MockUserRecord(user: newUser, password: password));

    final token = '${_mockTokenCounter++}|kopikita_mock_token_${newUser.id}';
    _mockTokens[token] = newUser.id;

    return ApiResponse<AuthSessionData>(
      success: true,
      message: 'Registrasi berhasil',
      rawServerTime: _currentWibIso(),
      data: AuthSessionData(token: token, user: newUser),
    );
  }

  Future<ApiResponse<AuthSessionData>> _mockLogin({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final matched = _mockUsers.where(
      (record) =>
          record.user.email.toLowerCase() == normalizedEmail &&
          record.password == password,
    );

    if (matched.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        code: 'UNAUTHENTICATED',
        message: 'Email atau kata sandi salah.',
      );
    }

    final user = matched.first.user;
    if (!user.isCustomer) {
      throw const ApiException(
        statusCode: 403,
        code: 'FORBIDDEN',
        message:
            'Akun staf (barista/admin) hanya dapat masuk melalui Dashboard Web KopiKita.',
      );
    }

    final token = '${_mockTokenCounter++}|kopikita_mock_token_${user.id}';
    _mockTokens[token] = user.id;

    return ApiResponse<AuthSessionData>(
      success: true,
      message: 'Login berhasil',
      rawServerTime: _currentWibIso(),
      data: AuthSessionData(token: token, user: user),
    );
  }

  Future<ApiResponse<UserModel>> _mockGetMe(String token) async {
    final userId = _mockTokens[token];
    if (userId == null) {
      // Allow persisted mock tokens after hot restart when matching seeded pattern.
      if (token.contains('kopikita_mock_token_')) {
        final idPart = int.tryParse(token.split('kopikita_mock_token_').last);
        final fallbackUser =
            _mockUsers.where((record) => record.user.id == idPart).firstOrNull;
        if (fallbackUser != null && fallbackUser.user.isCustomer) {
          _mockTokens[token] = fallbackUser.user.id;
          return ApiResponse<UserModel>(
            success: true,
            message: 'Profil berhasil dimuat',
            rawServerTime: _currentWibIso(),
            data: fallbackUser.user,
          );
        }
      }
      throw const ApiException(
        statusCode: 401,
        code: 'UNAUTHENTICATED',
        message: 'Sesi telah berakhir. Silakan login kembali.',
      );
    }

    final matched = _mockUsers.firstWhere((record) => record.user.id == userId);
    return ApiResponse<UserModel>(
      success: true,
      message: 'Profil berhasil dimuat',
      rawServerTime: _currentWibIso(),
      data: matched.user,
    );
  }

  String _currentWibIso() {
    final wib = _nowProvider().toUtc().add(const Duration(hours: 7));
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${wib.year}-${twoDigits(wib.month)}-${twoDigits(wib.day)}'
        'T${twoDigits(wib.hour)}:${twoDigits(wib.minute)}:${twoDigits(wib.second)}+07:00';
  }
}
