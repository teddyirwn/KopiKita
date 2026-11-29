import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../auth/controllers/auth_controller.dart';
import '../controllers/account_controller.dart';
import '../widgets/change_password_form_card.dart';
import '../widgets/profile_info_form_card.dart';
import '../widgets/profile_photo_section.dart';

/// `[MOB-06]` Customer account settings screen (`FR-M08`):
/// profile photo (camera/gallery/preview/delete), profile details, and password change.
class AccountSettingsScreen extends StatelessWidget {
  const AccountSettingsScreen({
    super.key,
    required this.authController,
    required this.accountController,
  });

  final AuthController authController;
  final AccountController accountController;

  void _showFeedback(BuildContext context, String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(PhosphorIconsRegular.arrowLeft),
        ),
        title: const Text('Pengaturan Akun'),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge(<Listenable>[
            authController,
            accountController,
          ]),
          builder: (context, _) {
            final user = authController.currentUser;
            if (user == null) {
              return const SizedBox.shrink();
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      ProfilePhotoSection(
                        user: user,
                        appConfig: authController.config,
                        controller: accountController,
                        onPhotoUploaded: () => _showFeedback(
                          context,
                          'Foto profil berhasil diperbarui.',
                        ),
                        onPhotoDeleted: () => _showFeedback(
                          context,
                          'Foto profil berhasil dihapus.',
                        ),
                      ),
                      const SizedBox(height: 16),
                      ProfileInfoFormCard(
                        user: user,
                        controller: accountController,
                        onProfileSaved: () => _showFeedback(
                          context,
                          'Profil berhasil diperbarui.',
                        ),
                      ),
                      const SizedBox(height: 16),
                      ChangePasswordFormCard(
                        controller: accountController,
                        onPasswordChanged: () => _showFeedback(
                          context,
                          'Kata sandi berhasil diperbarui. Sesi di perangkat ini tetap aktif.',
                        ),
                      ),
                    ],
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
