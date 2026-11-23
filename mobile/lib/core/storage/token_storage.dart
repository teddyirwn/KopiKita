import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../features/auth/models/user_model.dart';

/// Persists authentication tokens and user profiles using `flutter_secure_storage`,
/// falling back to an in-memory map on platforms or tests without plugin bindings.
class TokenStorage {
  TokenStorage({
    FlutterSecureStorage? secureStorage,
    this.useMemoryOnly = false,
  }) : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const _tokenKey = 'kopikita_auth_token';
  static const _userKey = 'kopikita_user_json';

  final FlutterSecureStorage _secureStorage;
  final bool useMemoryOnly;
  final Map<String, String> _memoryFallback = <String, String>{};

  Future<void> saveSession({
    required String token,
    required UserModel user,
  }) async {
    final encodedUser = jsonEncode(user.toJson());
    await _write(_tokenKey, token);
    await _write(_userKey, encodedUser);
  }

  Future<String?> readToken() => _read(_tokenKey);

  Future<UserModel?> readUser() async {
    final raw = await _read(_userKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return UserModel.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearSession() async {
    await _delete(_tokenKey);
    await _delete(_userKey);
  }

  Future<void> _write(String key, String value) async {
    _memoryFallback[key] = value;
    if (useMemoryOnly) {
      return;
    }
    try {
      await _secureStorage.write(key: key, value: value);
    } on MissingPluginException {
      // Fallback already populated in memory for headless/test environments.
    } on PlatformException {
      // Keep in-memory copy when secure storage is unavailable on host.
    }
  }

  Future<String?> _read(String key) async {
    if (useMemoryOnly) {
      return _memoryFallback[key];
    }
    try {
      final stored = await _secureStorage.read(key: key);
      if (stored != null) {
        _memoryFallback[key] = stored;
        return stored;
      }
    } on MissingPluginException {
      // Ignore and read from in-memory fallback.
    } on PlatformException {
      // Ignore and read from in-memory fallback.
    }
    return _memoryFallback[key];
  }

  Future<void> _delete(String key) async {
    _memoryFallback.remove(key);
    if (useMemoryOnly) {
      return;
    }
    try {
      await _secureStorage.delete(key: key);
    } on MissingPluginException {
      // Ignore in test environments.
    } on PlatformException {
      // Ignore if secure storage unavailable.
    }
  }
}
