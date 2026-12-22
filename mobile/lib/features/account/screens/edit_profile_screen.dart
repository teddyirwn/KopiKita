import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../auth/controllers/auth_controller.dart';
import '../controllers/account_controller.dart';
import '../widgets/profile_info_form_card.dart';
import '../widgets/profile_photo_section.dart';

/// Focused customer profile editing screen (`FR-M08`): profile photo upload/delete
/// and profile info form (name, email, mandatory Indonesian phone number).
class EditProfileScreen extends StatelessWidget {
  const EditProfileScreen({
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
      key: const Key('edit_profile_screen'),
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(LucideIcons.arrowLeft),
        ),
        title: const Text('Edit Profil & Foto'),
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
