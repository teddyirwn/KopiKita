import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../auth/widgets/inline_status_banner.dart';
import '../controllers/account_controller.dart';

/// Form card for changing password while authenticated (`FR-M08`).
/// Keeps the current device session active and invalidates other sessions.
class ChangePasswordFormCard extends StatefulWidget {
  const ChangePasswordFormCard({
    super.key,
    required this.controller,
    required this.onPasswordChanged,
  });

  final AccountController controller;
  final VoidCallback onPasswordChanged;

  @override
  State<ChangePasswordFormCard> createState() => _ChangePasswordFormCardState();
}

class _ChangePasswordFormCardState extends State<ChangePasswordFormCard> {
  final _formKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final success = await widget.controller.changePassword(
      currentPassword: _currentPasswordController.text,
      newPassword: _newPasswordController.text,
      confirmPassword: _confirmPasswordController.text,
    );
    if (success && mounted) {
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      widget.onPasswordChanged();
    }
  }

  String? _validateNewPasswordDifferent(String? value) {
    final baseError = AuthController.validateNewPassword(value);
    if (baseError != null) {
      return baseError;
    }
    if (value == _currentPasswordController.text) {
      return 'Kata sandi baru harus berbeda dari kata sandi lama.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;
    final controller = widget.controller;
    final isDisabled =
        controller.isChangingPassword || controller.isPasswordRateLimited;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('Ganti Kata Sandi', style: theme.textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(
                'Sesi di perangkat lain akan berakhir setelah kata sandi diganti; sesi perangkat ini tetap aktif.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              if (controller.passwordError != null) ...<Widget>[
                InlineStatusBanner(
                  message: controller.passwordError!,
                  style: statusColors.dibatalkan,
                ),
                const SizedBox(height: 16),
              ],
              TextFormField(
                key: const Key('current_password_field'),
                controller: _currentPasswordController,
                obscureText: _obscureCurrent,
                textInputAction: TextInputAction.next,
                onChanged: (_) =>
                    controller.clearPasswordFieldError('current_password'),
                style: theme.textTheme.bodyLarge,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Kata sandi lama wajib diisi.';
                  }
                  return null;
                },
                decoration: InputDecoration(
                  labelText: 'Kata Sandi Lama',
                  errorText: controller.currentPasswordError,
                  prefixIcon: const ExcludeSemantics(
                    child: Icon(PhosphorIconsRegular.lockKey),
                  ),
                  suffixIcon: IconButton(
                    tooltip: _obscureCurrent
                        ? 'Tampilkan kata sandi lama'
                        : 'Sembunyikan kata sandi lama',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscureCurrent = !_obscureCurrent;
                      });
                    },
                    icon: Icon(
                      _obscureCurrent
                          ? PhosphorIconsRegular.eye
                          : PhosphorIconsRegular.eyeSlash,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('new_password_field'),
                controller: _newPasswordController,
                obscureText: _obscureNew,
                textInputAction: TextInputAction.next,
                onChanged: (_) =>
                    controller.clearPasswordFieldError('password'),
                style: theme.textTheme.bodyLarge,
                validator: _validateNewPasswordDifferent,
                decoration: InputDecoration(
                  labelText: 'Kata Sandi Baru',
                  hintText: 'Minimal 8 karakter',
                  errorText: controller.passwordFieldErrors['password'],
                  prefixIcon: const ExcludeSemantics(
                    child: Icon(PhosphorIconsRegular.lockKey),
                  ),
                  suffixIcon: IconButton(
                    tooltip: _obscureNew
                        ? 'Tampilkan kata sandi baru'
                        : 'Sembunyikan kata sandi baru',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscureNew = !_obscureNew;
                      });
                    },
                    icon: Icon(
                      _obscureNew
                          ? PhosphorIconsRegular.eye
                          : PhosphorIconsRegular.eyeSlash,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('confirm_new_password_field'),
                controller: _confirmPasswordController,
                obscureText: _obscureConfirm,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => isDisabled ? null : _submit(),
                style: theme.textTheme.bodyLarge,
                validator: (value) =>
                    AuthController.validatePasswordConfirmation(
                  value,
                  _newPasswordController.text,
                ),
                decoration: InputDecoration(
                  labelText: 'Konfirmasi Kata Sandi Baru',
                  prefixIcon: const ExcludeSemantics(
                    child: Icon(PhosphorIconsRegular.lockKey),
                  ),
                  suffixIcon: IconButton(
                    tooltip: _obscureConfirm
                        ? 'Tampilkan konfirmasi kata sandi'
                        : 'Sembunyikan konfirmasi kata sandi',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscureConfirm = !_obscureConfirm;
                      });
                    },
                    icon: Icon(
                      _obscureConfirm
                          ? PhosphorIconsRegular.eye
                          : PhosphorIconsRegular.eyeSlash,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('change_password_submit_button'),
                onPressed: isDisabled ? null : _submit,
                child: controller.isChangingPassword
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: colorScheme.onPrimary,
                        ),
                      )
                    : Text(
                        controller.isPasswordRateLimited
                            ? 'Tunggu ${controller.passwordRateLimitSeconds} detik'
                            : 'Ganti Kata Sandi',
                        style: controller.isPasswordRateLimited
                            ? KopiKitaTypography.tabular(null)
                            : null,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
