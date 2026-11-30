import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../auth/models/user_model.dart';
import '../data/account_repository.dart';
import '../data/profile_photo_picker.dart';

/// Manages profile editing, profile photo preview/upload/delete, and password
/// changes (`FR-M08`) without invalidating the active session on this device.
class AccountController extends ChangeNotifier {
  AccountController({
    required this._repository,
    required this._tokenProvider,
    required this._onUserUpdated,
    required this._onUnauthorized,
    required this._onServerTimeUpdated,
    ProfilePhotoPicker? photoPicker,
    this._tickDuration = const Duration(seconds: 1),
  }) : _photoPicker = photoPicker ?? ImagePickerProfilePhotoPicker();

  final AccountRepository _repository;
  final String? Function() _tokenProvider;
  final Future<void> Function(UserModel updatedUser) _onUserUpdated;
  final Future<void> Function([String? message]) _onUnauthorized;
  final void Function(String? rawServerTime) _onServerTimeUpdated;
  final ProfilePhotoPicker _photoPicker;
  final Duration _tickDuration;

  bool _isSavingProfile = false;
  String? _profileError;
  Map<String, String> _profileFieldErrors = const <String, String>{};

  PickedProfilePhoto? _pendingPhoto;
  bool _isUploadingPhoto = false;
  bool _isDeletingPhoto = false;
  String? _photoError;
  int _photoRateLimitSeconds = 0;
  Timer? _photoRateLimitTimer;

  bool _isChangingPassword = false;
  String? _currentPasswordError;
  String? _passwordError;
  Map<String, String> _passwordFieldErrors = const <String, String>{};
  int _passwordRateLimitSeconds = 0;
  Timer? _passwordRateLimitTimer;

  bool get isSavingProfile => _isSavingProfile;
  String? get profileError => _profileError;
  Map<String, String> get profileFieldErrors => _profileFieldErrors;

  PickedProfilePhoto? get pendingPhoto => _pendingPhoto;
  bool get isUploadingPhoto => _isUploadingPhoto;
  bool get isDeletingPhoto => _isDeletingPhoto;
  bool get isBusyWithPhoto => _isUploadingPhoto || _isDeletingPhoto;
  String? get photoError => _photoError;
  int get photoRateLimitSeconds => _photoRateLimitSeconds;
  bool get isPhotoRateLimited => _photoRateLimitSeconds > 0;

  bool get isChangingPassword => _isChangingPassword;
  String? get currentPasswordError => _currentPasswordError;
  String? get passwordError => _passwordError;
  Map<String, String> get passwordFieldErrors => _passwordFieldErrors;
  int get passwordRateLimitSeconds => _passwordRateLimitSeconds;
  bool get isPasswordRateLimited => _passwordRateLimitSeconds > 0;

  Future<bool> saveProfile({
    required String name,
    required String email,
    required String phoneNumber,
  }) async {
    final token = _requireToken();
    if (token == null || _isSavingProfile) {
      return false;
    }

    _isSavingProfile = true;
    _profileError = null;
    _profileFieldErrors = const <String, String>{};
    notifyListeners();

    try {
      final cleanedPhone =
          phoneNumber.trim().replaceAll(RegExp(r'[\s\-]'), '');
      final response = await _repository.updateProfile(
        token: token,
        name: name,
        email: email,
        phoneNumber: cleanedPhone,
      );
      _onServerTimeUpdated(response.rawServerTime);
      await _onUserUpdated(response.data);
      return true;
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await _onUnauthorized(e.message);
        return false;
      }
      _profileFieldErrors = e.fieldErrors;
      _profileError = _profileFieldErrors.isEmpty ? e.message : null;
      return false;
    } catch (_) {
      _profileError = 'Gagal menyimpan perubahan profil. Silakan coba lagi.';
      return false;
    } finally {
      _isSavingProfile = false;
      notifyListeners();
    }
  }

  Future<void> pickPhoto({required bool fromCamera}) async {
    if (isBusyWithPhoto) {
      return;
    }
    _photoError = null;
    notifyListeners();

    try {
      final picked = fromCamera
          ? await _photoPicker.pickFromCamera()
          : await _photoPicker.pickFromGallery();
      if (picked == null) {
        return;
      }
      final validationError = ProfilePhotoValidation.validate(picked);
      if (validationError != null) {
        _pendingPhoto = null;
        _photoError = validationError;
      } else {
        _pendingPhoto = picked;
      }
    } catch (_) {
      _photoError = 'Tidak dapat mengakses foto dari perangkat.';
    }
    notifyListeners();
  }

  void cancelPendingPhoto() {
    if (_pendingPhoto == null && _photoError == null) {
      return;
    }
    _pendingPhoto = null;
    _photoError = null;
    notifyListeners();
  }

  Future<bool> uploadPendingPhoto() async {
    final token = _requireToken();
    final photo = _pendingPhoto;
    if (token == null ||
        photo == null ||
        isBusyWithPhoto ||
        isPhotoRateLimited) {
      return false;
    }

    _isUploadingPhoto = true;
    _photoError = null;
    notifyListeners();

    try {
      final response = await _repository.uploadProfilePhoto(
        token: token,
        bytes: photo.bytes,
        filename: photo.filename,
      );
      _onServerTimeUpdated(response.rawServerTime);
      _pendingPhoto = null;
      await _onUserUpdated(response.data);
      return true;
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await _onUnauthorized(e.message);
        return false;
      }
      if (e.statusCode == 429 || e.code == 'TOO_MANY_REQUESTS') {
        _startPhotoRateLimit(e.retryAfterSeconds ?? 60);
        _photoError = e.message;
        return false;
      }
      _photoError = e.fieldErrors['photo'] ?? e.message;
      return false;
    } catch (_) {
      _photoError = 'Gagal mengunggah foto profil. Silakan coba lagi.';
      return false;
    } finally {
      _isUploadingPhoto = false;
      notifyListeners();
    }
  }

  Future<bool> deletePhoto() async {
    final token = _requireToken();
    if (token == null || isBusyWithPhoto) {
      return false;
    }

    _isDeletingPhoto = true;
    _photoError = null;
    notifyListeners();

    try {
      final response = await _repository.deleteProfilePhoto(token: token);
      _onServerTimeUpdated(response.rawServerTime);
      _pendingPhoto = null;
      await _onUserUpdated(response.data);
      return true;
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await _onUnauthorized(e.message);
        return false;
      }
      _photoError = e.message;
      return false;
    } catch (_) {
      _photoError = 'Gagal menghapus foto profil. Silakan coba lagi.';
      return false;
    } finally {
      _isDeletingPhoto = false;
      notifyListeners();
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final token = _requireToken();
    if (token == null || _isChangingPassword || isPasswordRateLimited) {
      return false;
    }

    _isChangingPassword = true;
    _currentPasswordError = null;
    _passwordError = null;
    _passwordFieldErrors = const <String, String>{};
    notifyListeners();

    try {
      final response = await _repository.changePassword(
        token: token,
        currentPassword: currentPassword,
        password: newPassword,
        passwordConfirmation: confirmPassword,
      );
      _onServerTimeUpdated(response.rawServerTime);
      return true;
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await _onUnauthorized(e.message);
        return false;
      }
      if (e.statusCode == 429 || e.code == 'TOO_MANY_REQUESTS') {
        _startPasswordRateLimit(e.retryAfterSeconds ?? 60);
        _passwordError = e.message;
        return false;
      }
      if (e.code == 'CURRENT_PASSWORD_INVALID') {
        _currentPasswordError = e.message;
        return false;
      }
      _passwordFieldErrors = e.fieldErrors;
      _currentPasswordError = _passwordFieldErrors['current_password'];
      if (_passwordFieldErrors.isEmpty) {
        _passwordError = e.message;
      }
      return false;
    } catch (_) {
      _passwordError = 'Gagal mengganti kata sandi. Silakan coba lagi.';
      return false;
    } finally {
      _isChangingPassword = false;
      notifyListeners();
    }
  }

  void clearProfileFieldError(String field) {
    if (_profileFieldErrors.containsKey(field)) {
      final copy = Map<String, String>.from(_profileFieldErrors)..remove(field);
      _profileFieldErrors = Map<String, String>.unmodifiable(copy);
      notifyListeners();
    }
  }

  void clearPasswordFieldError(String field) {
    var changed = false;
    if (field == 'current_password' && _currentPasswordError != null) {
      _currentPasswordError = null;
      changed = true;
    }
    if (_passwordFieldErrors.containsKey(field)) {
      final copy = Map<String, String>.from(_passwordFieldErrors)..remove(field);
      _passwordFieldErrors = Map<String, String>.unmodifiable(copy);
      changed = true;
    }
    if (changed) {
      notifyListeners();
    }
  }

  /// Clears transient form errors and unsaved photo previews when reopening
  /// settings while preserving active rate-limit cooldown timers.
  void clearFormFeedback() {
    _profileError = null;
    _profileFieldErrors = const <String, String>{};
    _pendingPhoto = null;
    _photoError = null;
    _currentPasswordError = null;
    _passwordError = null;
    _passwordFieldErrors = const <String, String>{};
    notifyListeners();
  }

  void reset() {
    _isSavingProfile = false;
    _profileError = null;
    _profileFieldErrors = const <String, String>{};
    _pendingPhoto = null;
    _isUploadingPhoto = false;
    _isDeletingPhoto = false;
    _photoError = null;
    _photoRateLimitTimer?.cancel();
    _photoRateLimitSeconds = 0;
    _isChangingPassword = false;
    _currentPasswordError = null;
    _passwordError = null;
    _passwordFieldErrors = const <String, String>{};
    _passwordRateLimitTimer?.cancel();
    _passwordRateLimitSeconds = 0;
    notifyListeners();
  }

  String? _requireToken() {
    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      unawaited(_onUnauthorized());
      return null;
    }
    return token;
  }

  void _startPhotoRateLimit(int seconds) {
    _photoRateLimitTimer?.cancel();
    if (seconds <= 0) {
      _photoRateLimitSeconds = 0;
      return;
    }
    _photoRateLimitTimer = _startCountdown(
      initialSeconds: seconds,
      readSeconds: () => _photoRateLimitSeconds,
      writeSeconds: (value) => _photoRateLimitSeconds = value,
    );
  }

  void _startPasswordRateLimit(int seconds) {
    _passwordRateLimitTimer?.cancel();
    if (seconds <= 0) {
      _passwordRateLimitSeconds = 0;
      return;
    }
    _passwordRateLimitTimer = _startCountdown(
      initialSeconds: seconds,
      readSeconds: () => _passwordRateLimitSeconds,
      writeSeconds: (value) => _passwordRateLimitSeconds = value,
    );
  }

  Timer _startCountdown({
    required int initialSeconds,
    required int Function() readSeconds,
    required void Function(int) writeSeconds,
  }) {
    writeSeconds(initialSeconds);
    return Timer.periodic(_tickDuration, (timer) {
      final current = readSeconds();
      if (current <= 1) {
        writeSeconds(0);
        timer.cancel();
      } else {
        writeSeconds(current - 1);
      }
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _photoRateLimitTimer?.cancel();
    _passwordRateLimitTimer?.cancel();
    super.dispose();
  }
}
