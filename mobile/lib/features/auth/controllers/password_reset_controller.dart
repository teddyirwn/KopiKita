import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

/// Manages the 2-step OTP password reset flow (`FR-M09`, `BR-09`), including
/// OTP expiry countdown (10 min), resend cooldown (60 s), and `429` throttling.
class PasswordResetController extends ChangeNotifier {
  PasswordResetController({
    required this._apiClient,
    this._tickDuration = const Duration(seconds: 1),
  });

  final ApiClient _apiClient;
  final Duration _tickDuration;

  bool _isSendingOtp = false;
  bool _isSubmittingReset = false;
  String? _errorMessage;
  String? _errorCode;
  String? _otpFieldError;
  Map<String, String> _fieldErrors = const <String, String>{};

  int _otpExpirySeconds = 0;
  int _resendCooldownSeconds = 0;
  int _rateLimitSeconds = 0;

  Timer? _otpExpiryTimer;
  Timer? _resendCooldownTimer;
  Timer? _rateLimitTimer;

  bool get isSendingOtp => _isSendingOtp;
  bool get isSubmittingReset => _isSubmittingReset;
  String? get errorMessage => _errorMessage;
  String? get errorCode => _errorCode;
  String? get otpFieldError => _otpFieldError;
  Map<String, String> get fieldErrors => _fieldErrors;

  int get otpExpirySeconds => _otpExpirySeconds;
  int get resendCooldownSeconds => _resendCooldownSeconds;
  int get rateLimitSeconds => _rateLimitSeconds;

  bool get isRateLimited => _rateLimitSeconds > 0;
  bool get canResendOtp =>
      !_isSendingOtp && _resendCooldownSeconds == 0 && !isRateLimited;
  bool get requiresNewOtp =>
      _errorCode == 'OTP_EXPIRED' || _errorCode == 'OTP_ATTEMPTS_EXCEEDED';

  /// Initializes timers on Screen 2 using values returned by `forgot-password`.
  void startOtpTimers({int expiresIn = 600, int resendAfter = 60}) {
    _startOtpExpiryCountdown(expiresIn);
    _startResendCooldown(resendAfter);
  }

  Future<ForgotPasswordData?> requestOtp(String email) async {
    if (_isSendingOtp || isRateLimited) {
      return null;
    }
    _isSendingOtp = true;
    clearErrors(notify: false);
    notifyListeners();

    try {
      final response = await _apiClient.forgotPassword(email: email);
      startOtpTimers(
        expiresIn: response.data.expiresIn,
        resendAfter: response.data.resendAfter,
      );
      return response.data;
    } on ApiException catch (e) {
      _handleApiError(e);
      return null;
    } catch (_) {
      _errorMessage = 'Gagal mengirim permintaan kode OTP. Silakan coba lagi.';
      return null;
    } finally {
      _isSendingOtp = false;
      notifyListeners();
    }
  }

  Future<bool> submitResetPassword({
    required String email,
    required String otp,
    required String password,
    required String passwordConfirmation,
  }) async {
    if (_isSubmittingReset || isRateLimited) {
      return false;
    }
    _isSubmittingReset = true;
    clearErrors(notify: false);
    notifyListeners();

    try {
      await _apiClient.resetPassword(
        email: email,
        otp: otp,
        password: password,
        passwordConfirmation: passwordConfirmation,
      );
      return true;
    } on ApiException catch (e) {
      _handleApiError(e);
      return false;
    } catch (_) {
      _errorMessage = 'Gagal mereset kata sandi. Silakan coba lagi.';
      return false;
    } finally {
      _isSubmittingReset = false;
      notifyListeners();
    }
  }

  void clearErrors({bool notify = true}) {
    _errorMessage = null;
    _errorCode = null;
    _otpFieldError = null;
    _fieldErrors = const <String, String>{};
    if (notify) {
      notifyListeners();
    }
  }

  void clearFieldError(String field) {
    var changed = false;
    if (field == 'otp' && _otpFieldError != null) {
      _otpFieldError = null;
      changed = true;
    }
    if (_fieldErrors.containsKey(field)) {
      final copy = Map<String, String>.from(_fieldErrors)..remove(field);
      _fieldErrors = Map<String, String>.unmodifiable(copy);
      changed = true;
    }
    if (changed) {
      notifyListeners();
    }
  }

  void _handleApiError(ApiException error) {
    _errorCode = error.code;
    _fieldErrors = error.fieldErrors;

    if (error.statusCode == 429 || error.code == 'TOO_MANY_REQUESTS') {
      final retryAfter = error.retryAfterSeconds ?? 60;
      _startRateLimitCountdown(retryAfter);
      _errorMessage = error.message;
      return;
    }

    if (error.code == 'OTP_INVALID') {
      final remaining = error.details is Map<String, dynamic>
          ? (error.details['remaining_attempts'] as num?)?.toInt()
          : null;
      _otpFieldError = remaining != null
          ? '${error.message} (Sisa percobaan: $remaining)'
          : error.message;
      _errorMessage = _otpFieldError;
      return;
    }

    if (error.code == 'OTP_EXPIRED' || error.code == 'OTP_ATTEMPTS_EXCEEDED') {
      _otpFieldError = error.message;
      _errorMessage = '${error.message} Silakan minta kode OTP baru di bawah.';
      if (error.code == 'OTP_EXPIRED') {
        _otpExpiryTimer?.cancel();
        _otpExpirySeconds = 0;
      }
      return;
    }

    if (_fieldErrors.containsKey('otp')) {
      _otpFieldError = _fieldErrors['otp'];
    }
    _errorMessage = error.message;
  }

  void _startOtpExpiryCountdown(int seconds) {
    _otpExpiryTimer?.cancel();
    _otpExpirySeconds = seconds > 0 ? seconds : 0;
    if (_otpExpirySeconds == 0) {
      return;
    }
    _otpExpiryTimer = Timer.periodic(_tickDuration, (timer) {
      if (_otpExpirySeconds <= 1) {
        _otpExpirySeconds = 0;
        timer.cancel();
      } else {
        _otpExpirySeconds -= 1;
      }
      notifyListeners();
    });
  }

  void _startResendCooldown(int seconds) {
    _resendCooldownTimer?.cancel();
    _resendCooldownSeconds = seconds > 0 ? seconds : 0;
    if (_resendCooldownSeconds == 0) {
      return;
    }
    _resendCooldownTimer = Timer.periodic(_tickDuration, (timer) {
      if (_resendCooldownSeconds <= 1) {
        _resendCooldownSeconds = 0;
        timer.cancel();
      } else {
        _resendCooldownSeconds -= 1;
      }
      notifyListeners();
    });
  }

  void _startRateLimitCountdown(int seconds) {
    _rateLimitTimer?.cancel();
    _rateLimitSeconds = seconds > 0 ? seconds : 0;
    if (_rateLimitSeconds == 0) {
      return;
    }
    _rateLimitTimer = Timer.periodic(_tickDuration, (timer) {
      if (_rateLimitSeconds <= 1) {
        _rateLimitSeconds = 0;
        timer.cancel();
      } else {
        _rateLimitSeconds -= 1;
      }
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _otpExpiryTimer?.cancel();
    _resendCooldownTimer?.cancel();
    _rateLimitTimer?.cancel();
    super.dispose();
  }
}
