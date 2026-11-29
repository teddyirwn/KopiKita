import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../auth/models/user_model.dart';
import '../../auth/widgets/inline_status_banner.dart';
import '../controllers/account_controller.dart';

/// Form card for updating customer name, email, and mandatory phone number.
class ProfileInfoFormCard extends StatefulWidget {
  const ProfileInfoFormCard({
    super.key,
    required this.user,
    required this.controller,
    required this.onProfileSaved,
  });

  final UserModel user;
  final AccountController controller;
  final VoidCallback onProfileSaved;

  @override
  State<ProfileInfoFormCard> createState() => _ProfileInfoFormCardState();
}

class _ProfileInfoFormCardState extends State<ProfileInfoFormCard> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user.name);
    _emailController = TextEditingController(text: widget.user.email);
    _phoneController =
        TextEditingController(text: widget.user.phoneNumber ?? '');
  }

  @override
  void didUpdateWidget(covariant ProfileInfoFormCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user != widget.user && !widget.controller.isSavingProfile) {
      if (_nameController.text != widget.user.name) {
        _nameController.text = widget.user.name;
      }
      if (_emailController.text != widget.user.email) {
        _emailController.text = widget.user.email;
      }
      final updatedPhone = widget.user.phoneNumber ?? '';
      if (_phoneController.text != updatedPhone) {
        _phoneController.text = updatedPhone;
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final success = await widget.controller.saveProfile(
      name: _nameController.text,
      email: _emailController.text,
      phoneNumber: _phoneController.text,
    );
    if (success && mounted) {
      widget.onProfileSaved();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;
    final fieldErrors = widget.controller.profileFieldErrors;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('Informasi Profil', style: theme.textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(
                'Perbarui nama, email, dan nomor HP aktif Anda.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              if (widget.controller.profileError != null) ...<Widget>[
                InlineStatusBanner(
                  message: widget.controller.profileError!,
                  style: statusColors.dibatalkan,
                ),
                const SizedBox(height: 16),
              ],
              TextFormField(
                key: const Key('profile_name_field'),
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                onChanged: (_) =>
                    widget.controller.clearProfileFieldError('name'),
                style: theme.textTheme.bodyLarge,
                validator: AuthController.validateName,
                decoration: InputDecoration(
                  labelText: 'Nama Lengkap',
                  errorText: fieldErrors['name'],
                  prefixIcon: const ExcludeSemantics(
                    child: Icon(PhosphorIconsRegular.user),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('profile_email_field'),
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                onChanged: (_) =>
                    widget.controller.clearProfileFieldError('email'),
                style: theme.textTheme.bodyLarge,
                validator: AuthController.validateEmail,
                decoration: InputDecoration(
                  labelText: 'Email',
                  errorText: fieldErrors['email'],
                  prefixIcon: const ExcludeSemantics(
                    child: Icon(PhosphorIconsRegular.envelopeSimple),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('profile_phone_field'),
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                onChanged: (_) =>
                    widget.controller.clearProfileFieldError('phone_number'),
                onFieldSubmitted: (_) => _submit(),
                style: KopiKitaTypography.tabular(theme.textTheme.bodyLarge),
                validator: AuthController.validateIndonesianPhone,
                decoration: InputDecoration(
                  labelText: 'Nomor HP',
                  hintText: '081234567890',
                  helperText:
                      'Nomor ini dipakai barista untuk menghubungi Anda jika ada kendala pesanan',
                  helperMaxLines: 2,
                  errorText: fieldErrors['phone_number'],
                  prefixIcon: const ExcludeSemantics(
                    child: Icon(PhosphorIconsRegular.phone),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('save_profile_button'),
                onPressed: widget.controller.isSavingProfile ? null : _submit,
                child: widget.controller.isSavingProfile
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: colorScheme.onPrimary,
                        ),
                      )
                    : const Text('Simpan Perubahan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
