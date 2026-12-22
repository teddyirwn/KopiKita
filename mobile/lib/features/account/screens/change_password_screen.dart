import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../controllers/account_controller.dart';
import '../widgets/change_password_form_card.dart';

/// Focused authenticated password change screen (`FR-M08`).
class ChangePasswordScreen extends StatelessWidget {
  const ChangePasswordScreen({
    super.key,
    required this.accountController,
  });

  final AccountController accountController;

  void _showFeedback(BuildContext context, String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('change_password_screen'),
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(LucideIcons.arrowLeft),
        ),
        title: const Text('Ganti Kata Sandi'),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: accountController,
          builder: (context, _) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: ChangePasswordFormCard(
                    controller: accountController,
                    onPasswordChanged: () => _showFeedback(
                      context,
                      'Kata sandi berhasil diperbarui. Sesi di perangkat ini tetap aktif.',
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
