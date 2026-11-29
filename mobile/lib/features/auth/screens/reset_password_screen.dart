import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/kopikita_theme.dart';
import '../controllers/auth_controller.dart';
import '../controllers/password_reset_controller.dart';
import '../widgets/inline_status_banner.dart';

/// `[MOB-06]` Step 2 of 2-step OTP password reset (`FR-M09`, `BR-09`):
/// 6-digit OTP + new password + confirmation on a single screen, with a 10-min
/// expiry timer and 60-sec resend cooldown that preserves typed password fields.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({
    super.key,
    required this.apiClient,
    required this.email,
    this.initialExpiresIn = 600,
    this.initialResendAfter = 60,
    this.tickDuration = const Duration(seconds: 1),
  });

  final ApiClient apiClient;
  final String email;
  final int initialExpiresIn;
  final int initialResendAfter;
  final Duration tickDuration;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _otpController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  late final PasswordResetController _controller;

  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void initState() {
    super.initState();
    _controller = PasswordResetController(
      apiClient: widget.apiClient,
      tickDuration: widget.tickDuration,
    )..startOtpTimers(
        expiresIn: widget.initialExpiresIn,
        resendAfter: widget.initialResendAfter,
      );
  }

  @override
  void dispose() {
    _otpController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submitReset() async {
    FocusScope.of(context).unfocus();
    _controller.clearErrors();
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final success = await _controller.submitResetPassword(
      email: widget.email,
      otp: _otpController.text.trim(),
      password: _newPasswordController.text,
      passwordConfirmation: _confirmPasswordController.text,
    );
    if (success && mounted) {
      Navigator.of(context).pop(widget.email);
    }
  }

  Future<void> _resendOtp() async {
    FocusScope.of(context).unfocus();
    // Request a fresh OTP without clearing _newPasswordController or _confirmPasswordController.
    final result = await _controller.requestOtp(widget.email);
    if (result == null || !mounted) {
      return;
    }
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Jika email terdaftar, kode OTP baru telah dikirim.'),
      ),
    );
  }

  String _formatCountdown(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(PhosphorIconsRegular.arrowLeft),
        ),
        title: const Text('Atur Kata Sandi Baru'),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            final isSubmitDisabled =
                _controller.isSubmittingReset || _controller.isRateLimited;
            final expiryStyle = _controller.otpExpirySeconds > 0
                ? statusColors.diproses
                : statusColors.dibatalkan;

            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text(
                              'Verifikasi OTP & Password Baru',
                              style: theme.textTheme.titleLarge,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Kode OTP dikirim ke ${widget.email}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _OtpExpiryChip(
                              secondsRemaining: _controller.otpExpirySeconds,
                              formattedTime: _formatCountdown(
                                _controller.otpExpirySeconds,
                              ),
                              style: expiryStyle,
                            ),
                            const SizedBox(height: 16),
                            if (_controller.errorMessage != null) ...<Widget>[
                              InlineStatusBanner(
                                message: _controller.errorMessage!,
                                style: statusColors.dibatalkan,
                              ),
                              const SizedBox(height: 16),
                            ],
                            TextFormField(
                              key: const Key('reset_otp_field'),
                              controller: _otpController,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.next,
                              maxLength: 6,
                              inputFormatters: <TextInputFormatter>[
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              onChanged: (_) =>
                                  _controller.clearFieldError('otp'),
                              style: KopiKitaTypography.pickupCode(
                                fontSize: 20,
                                color: colorScheme.onSurface,
                              ),
                              validator: AuthController.validateOtp,
                              decoration: InputDecoration(
                                labelText: 'Kode OTP (6 Digit)',
                                hintText: '123456',
                                counterText: '',
                                errorText: _controller.otpFieldError,
                                prefixIcon: const ExcludeSemantics(
                                  child: Icon(PhosphorIconsRegular.key),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              key: const Key('reset_new_password_field'),
                              controller: _newPasswordController,
                              obscureText: _obscureNewPassword,
                              textInputAction: TextInputAction.next,
                              onChanged: (_) =>
                                  _controller.clearFieldError('password'),
                              style: theme.textTheme.bodyLarge,
                              validator: AuthController.validateNewPassword,
                              decoration: InputDecoration(
                                labelText: 'Kata Sandi Baru',
                                hintText: 'Minimal 8 karakter',
                                errorText: _controller.fieldErrors['password'],
                                prefixIcon: const ExcludeSemantics(
                                  child: Icon(PhosphorIconsRegular.lockKey),
                                ),
                                suffixIcon: IconButton(
                                  tooltip: _obscureNewPassword
                                      ? 'Tampilkan kata sandi'
                                      : 'Sembunyikan kata sandi',
                                  constraints: const BoxConstraints(
                                    minWidth: 48,
                                    minHeight: 48,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscureNewPassword =
                                          !_obscureNewPassword;
                                    });
                                  },
                                  icon: Icon(
                                    _obscureNewPassword
                                        ? PhosphorIconsRegular.eye
                                        : PhosphorIconsRegular.eyeSlash,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              key: const Key('reset_confirm_password_field'),
                              controller: _confirmPasswordController,
                              obscureText: _obscureConfirmPassword,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) =>
                                  isSubmitDisabled ? null : _submitReset(),
                              style: theme.textTheme.bodyLarge,
                              validator: (value) =>
                                  AuthController.validatePasswordConfirmation(
                                value,
                                _newPasswordController.text,
                              ),
                              decoration: InputDecoration(
                                labelText: 'Konfirmasi Kata Sandi Baru',
                                hintText: 'Ulangi kata sandi baru',
                                prefixIcon: const ExcludeSemantics(
                                  child: Icon(PhosphorIconsRegular.lockKey),
                                ),
                                suffixIcon: IconButton(
                                  tooltip: _obscureConfirmPassword
                                      ? 'Tampilkan konfirmasi'
                                      : 'Sembunyikan konfirmasi',
                                  constraints: const BoxConstraints(
                                    minWidth: 48,
                                    minHeight: 48,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscureConfirmPassword =
                                          !_obscureConfirmPassword;
                                    });
                                  },
                                  icon: Icon(
                                    _obscureConfirmPassword
                                        ? PhosphorIconsRegular.eye
                                        : PhosphorIconsRegular.eyeSlash,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            FilledButton(
                              key: const Key('reset_password_submit_button'),
                              onPressed: isSubmitDisabled ? null : _submitReset,
                              child: _controller.isSubmittingReset
                                  ? SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: colorScheme.onPrimary,
                                      ),
                                    )
                                  : Text(
                                      _controller.isRateLimited
                                          ? 'Tunggu ${_controller.rateLimitSeconds} detik'
                                          : 'Simpan Kata Sandi Baru',
                                      style: _controller.isRateLimited
                                          ? KopiKitaTypography.tabular(null)
                                          : null,
                                    ),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              key: const Key('reset_resend_otp_button'),
                              onPressed:
                                  _controller.canResendOtp ? _resendOtp : null,
                              icon: _controller.isSendingOtp
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const ExcludeSemantics(
                                      child: Icon(
                                        PhosphorIconsRegular.arrowClockwise,
                                        size: 18,
                                      ),
                                    ),
                              label: Text(
                                _buildResendLabel(),
                                style: KopiKitaTypography.tabular(null),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  String _buildResendLabel() {
    if (_controller.isRateLimited) {
      return 'Kirim Ulang (${_controller.rateLimitSeconds}d)';
    }
    if (_controller.resendCooldownSeconds > 0) {
      return 'Kirim Ulang OTP (${_controller.resendCooldownSeconds}d)';
    }
    return 'Kirim Ulang OTP';
  }
}

class _OtpExpiryChip extends StatelessWidget {
  const _OtpExpiryChip({
    required this.secondsRemaining,
    required this.formattedTime,
    required this.style,
  });

  final int secondsRemaining;
  final String formattedTime;
  final KopiKitaStatusStyle style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = secondsRemaining > 0
        ? 'Berlaku selama $formattedTime'
        : 'Kode OTP kedaluwarsa — silakan kirim ulang';

    return Container(
      key: const Key('reset_otp_expiry_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: style.border),
      ),
      child: Row(
        children: <Widget>[
          ExcludeSemantics(
            child: Icon(
              PhosphorIconsRegular.timer,
              size: 18,
              color: style.foreground,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: KopiKitaTypography.tabular(theme.textTheme.bodySmall)
                  .copyWith(
                color: style.foreground,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
