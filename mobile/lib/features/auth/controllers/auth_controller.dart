import 'package:flutter/material.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/token_storage.dart';
import '../models/user_model.dart';

/// Manages customer authentication state, theme mode, and Mock/Live API toggle.
class AuthController extends ChangeNotifier {
  AuthController({
    required this._config,
    required this._apiClient,
    required this._tokenStorage,
    this._beforeLogout,
  });

  final AppConfig _config;
  final ApiClient _apiClient;
  final TokenStorage _tokenStorage;
  Future<void> Function(String activeToken)? _beforeLogout;

  UserModel? _currentUser;
  String? _token;
  String? _serverTime;
  bool _isInitializing = true;
  bool _isLoading = false;
  String? _errorMessage;
  ThemeMode _themeMode = ThemeMode.system;

  UserModel? get currentUser => _currentUser;
  String? get token => _token;
  String? get serverTime => _serverTime;
  bool get isInitializing => _isInitializing;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _currentUser != null && _token != null;
  bool get useMockApi => _config.useMockApi;
  String get apiBaseUrl => _config.apiBaseUrl;
  ApiClient get apiClient => _apiClient;
  AppConfig get config => _config;
  ThemeMode get themeMode => _themeMode;

  void setBeforeLogoutHook(
    Future<void> Function(String activeToken)? hook,
  ) {
    _beforeLogout = hook;
  }

  /// Validates mandatory Indonesian mobile numbers (`08...`, `+628...`, or `628...`).
  static String? validateIndonesianPhone(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Nomor HP wajib diisi agar barista dapat menghubungi Anda.';
    }

    final cleaned = trimmed.replaceAll(RegExp(r'[\s\-]'), '');
    final isValid =
        RegExp(r'^(?:\+62|62|0)8[1-9][0-9]{6,11}$').hasMatch(cleaned);
    if (!isValid) {
      return 'Gunakan nomor HP Indonesia yang valid (mis. 081234567890 atau +6281234567890).';
    }
    return null;
  }

  static String? validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Email wajib diisi.';
    }
    if (trimmed.length > 150) {
      return 'Email maksimal 150 karakter.';
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmed)) {
      return 'Format email tidak valid.';
    }
    return null;
  }

  static String? validateName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Nama lengkap wajib diisi.';
    }
    if (trimmed.length < 2) {
      return 'Nama lengkap minimal 2 karakter.';
    }
    if (trimmed.length > 100) {
      return 'Nama lengkap maksimal 100 karakter.';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    final raw = value ?? '';
    if (raw.isEmpty) {
      return 'Kata sandi wajib diisi.';
    }
    if (raw.length < 6) {
      return 'Kata sandi minimal 6 karakter.';
    }
    return null;
  }

  /// Validates password length on registration (`API_SPECS.md`: min 8).
  static String? validateRegistrationPassword(String? value) {
    final raw = value ?? '';
    if (raw.isEmpty) {
      return 'Kata sandi wajib diisi.';
    }
    if (raw.length < 8) {
      return 'Kata sandi minimal 8 karakter.';
    }
    return null;
  }

  /// Validates new passwords on reset/change password screens (`API_SPECS.md`: min 8).
  static String? validateNewPassword(String? value) {
    final raw = value ?? '';
    if (raw.isEmpty) {
      return 'Kata sandi baru wajib diisi.';
    }
    if (raw.length < 8) {
      return 'Kata sandi baru minimal 8 karakter.';
    }
    return null;
  }

  static String? validatePasswordConfirmation(
    String? value,
    String newPassword,
  ) {
    final raw = value ?? '';
    if (raw.isEmpty) {
      return 'Konfirmasi kata sandi wajib diisi.';
    }
    if (raw != newPassword) {
      return 'Konfirmasi kata sandi tidak cocok.';
    }
    return null;
  }

  static String? validateOtp(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Kode OTP wajib diisi.';
    }
    if (!RegExp(r'^\d{6}$').hasMatch(trimmed)) {
      return 'Kode OTP harus terdiri dari 6 digit angka.';
    }
    return null;
  }

  Future<void> restoreSession() async {
    _isInitializing = true;
    notifyListeners();

    try {
      final storedToken = await _tokenStorage.readToken();
      final storedUser = await _tokenStorage.readUser();

      if (storedToken == null || storedToken.isEmpty || storedUser == null) {
        _currentUser = null;
        _token = null;
        return;
      }

      if (!storedUser.isCustomer) {
        await _tokenStorage.clearSession();
        _currentUser = null;
        _token = null;
        return;
      }

      _token = storedToken;
      _currentUser = storedUser;

      try {
        final meResponse = await _apiClient.getMe(storedToken);
        _currentUser = meResponse.data;
        _serverTime = meResponse.rawServerTime;
        await _tokenStorage.saveSession(token: storedToken, user: meResponse.data);
      } on ApiException catch (e) {
        if (e.statusCode == 401 || e.statusCode == 403) {
          await _tokenStorage.clearSession();
          _currentUser = null;
          _token = null;
        }
      }
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      final response = await _apiClient.login(email: email, password: password);
      _token = response.data.token;
      _currentUser = response.data.user;
      _serverTime = response.rawServerTime;

      await _tokenStorage.saveSession(
        token: response.data.token,
        user: response.data.user,
      );
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Terjadi kesalahan yang tidak terduga saat masuk.';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String phoneNumber,
    required String password,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      final cleanedPhone =
          phoneNumber.trim().replaceAll(RegExp(r'[\s\-]'), '');
      final response = await _apiClient.register(
        name: name,
        email: email,
        phoneNumber: cleanedPhone,
        password: password,
      );
      _token = response.data.token;
      _currentUser = response.data.user;
      _serverTime = response.rawServerTime;

      await _tokenStorage.saveSession(
        token: response.data.token,
        user: response.data.user,
      );
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Terjadi kesalahan saat mendaftarkan akun.';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> logout() async {
    _setLoading(true);
    _errorMessage = null;

    try {
      final activeToken = _token;
      if (activeToken != null && activeToken.isNotEmpty) {
        final beforeLogout = _beforeLogout;
        if (beforeLogout != null) {
          try {
            await beforeLogout(activeToken);
          } catch (_) {
            // Best-effort cleanup (e.g. FCM unregister) must never block logout.
          }
        }
        try {
          await _apiClient.logout(activeToken);
        } on ApiException {
          // Always clear local session even if server token already expired.
        }
      }
      await _tokenStorage.clearSession();
      _currentUser = null;
      _token = null;
    } finally {
      _setLoading(false);
    }
  }

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) {
      return;
    }
    _themeMode = mode;
    notifyListeners();
  }

  void toggleThemeMode(Brightness currentPlatformBrightness) {
    final isCurrentlyDark = _themeMode == ThemeMode.dark ||
        (_themeMode == ThemeMode.system &&
            currentPlatformBrightness == Brightness.dark);
    _themeMode = isCurrentlyDark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
  }

  void setUseMockApi(bool value) {
    if (_config.useMockApi == value) {
      return;
    }
    _config.useMockApi = value;
    _errorMessage = null;
    notifyListeners();
  }

  void clearError() {
    if (_errorMessage == null) {
      return;
    }
    _errorMessage = null;
    notifyListeners();
  }

  /// Clears expired/unauthorized session state and surfaces a login prompt.
  Future<void> handleUnauthorized([String? message]) async {
    await _tokenStorage.clearSession();
    _currentUser = null;
    _token = null;
    _errorMessage =
        message ?? 'Sesi Anda telah berakhir. Silakan masuk kembali.';
    notifyListeners();
  }

  void updateServerTime(String? rawServerTime) {
    if (rawServerTime == null ||
        rawServerTime.isEmpty ||
        rawServerTime == _serverTime) {
      return;
    }
    _serverTime = rawServerTime;
    notifyListeners();
  }

  /// Syncs an updated user profile from `AccountController` and persists it locally.
  Future<void> updateCurrentUser(UserModel updatedUser) async {
    _currentUser = updatedUser;
    final activeToken = _token;
    if (activeToken != null && activeToken.isNotEmpty) {
      await _tokenStorage.saveSession(token: activeToken, user: updatedUser);
    }
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }
}
