import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/kopikita_theme.dart';
import '../controllers/auth_controller.dart';
import '../controllers/password_reset_controller.dart';
import '../widgets/inline_status_banner.dart';
import 'reset_password_screen.dart';

/// `[MOB-06]` Step 1 of 2-step OTP password reset (`FR-M09`, `BR-09`).
/// Always displays a generic confirmation and navigates to [ResetPasswordScreen]
/// without leaking whether the submitted email exists.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    required this.apiClient,
    this.initialEmail,
    this.tickDuration = const Duration(seconds: 1),
  });

  final ApiClient apiClient;
  final String? initialEmail;
  final Duration tickDuration;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  late final PasswordResetController _controller;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(
      text: widget.initialEmail?.trim() ?? '',
    );
    _controller = PasswordResetController(
      apiClient: widget.apiClient,
      tickDuration: widget.tickDuration,
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    _controller.clearErrors();
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final email = _emailController.text.trim();
    final result = await _controller.requestOtp(email);
    if (result == null || !mounted) {
      return;
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Jika email terdaftar, kode OTP telah dikirim.'),
      ),
    );

    final resetEmail = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => ResetPasswordScreen(
          apiClient: widget.apiClient,
          email: email,
          initialExpiresIn: result.expiresIn,
          initialResendAfter: result.resendAfter,
          tickDuration: widget.tickDuration,
        ),
      ),
    );

    if (resetEmail != null && mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop(resetEmail);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali ke halaman masuk',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(PhosphorIconsRegular.arrowLeft),
        ),
        title: const Text('Lupa Kata Sandi'),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            final isDisabled =
                _controller.isSendingOtp || _controller.isRateLimited;
            final emailServerError = _controller.fieldErrors['email'];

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
                              'Reset Kata Sandi via OTP Email',
                              style: theme.textTheme.titleLarge,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Masukkan email akun Anda. Kami akan mengirimkan kode OTP 6 digit yang berlaku selama 10 menit.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 20),
                            if (_controller.errorMessage != null) ...<Widget>[
                              InlineStatusBanner(
                                message: _controller.errorMessage!,
                                style: statusColors.dibatalkan,
                              ),
                              const SizedBox(height: 16),
                            ],
                            TextFormField(
                              key: const Key('forgot_password_email_field'),
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.done,
                              autocorrect: false,
                              onChanged: (_) =>
                                  _controller.clearFieldError('email'),
                              onFieldSubmitted: (_) =>
                                  isDisabled ? null : _submit(),
                              style: theme.textTheme.bodyLarge,
                              validator: AuthController.validateEmail,
                              decoration: InputDecoration(
                                labelText: 'Email',
                                hintText: 'nama@perkantoran.id',
                                errorText: emailServerError,
                                prefixIcon: const ExcludeSemantics(
                                  child: Icon(
                                    PhosphorIconsRegular.envelopeSimple,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            FilledButton(
                              key: const Key('forgot_password_submit_button'),
                              onPressed: isDisabled ? null : _submit,
                              child: _controller.isSendingOtp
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
                                          : 'Kirim Kode OTP',
                                      style: _controller.isRateLimited
                                          ? KopiKitaTypography.tabular(null)
                                          : null,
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
}
