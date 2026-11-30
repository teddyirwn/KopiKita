import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/kopikita_theme.dart';
import '../../auth/models/user_model.dart';
import '../../auth/widgets/inline_status_banner.dart';
import '../controllers/account_controller.dart';
import 'user_avatar.dart';

/// Profile photo card supporting camera/gallery picking, local preview before
/// upload (`FR-M08`), and confirmed photo removal.
class ProfilePhotoSection extends StatelessWidget {
  const ProfilePhotoSection({
    super.key,
    required this.user,
    required this.appConfig,
    required this.controller,
    required this.onPhotoUploaded,
    required this.onPhotoDeleted,
  });

  final UserModel user;
  final AppConfig appConfig;
  final AccountController controller;
  final VoidCallback onPhotoUploaded;
  final VoidCallback onPhotoDeleted;

  Future<void> _confirmAndDeletePhoto(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('delete_photo_confirm_dialog'),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('Hapus Foto Profil?'),
          content: const Text(
            'Avatar akan kembali menampilkan inisial nama Anda.',
          ),
          actions: <Widget>[
            OutlinedButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              key: const Key('delete_photo_confirm_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      final success = await controller.deletePhoto();
      if (success) {
        onPhotoDeleted();
      }
    }
  }

  Future<void> _uploadPending() async {
    final success = await controller.uploadPendingPhoto();
    if (success) {
      onPhotoUploaded();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;
    final pending = controller.pendingPhoto;
    final hasRemotePhoto =
        user.profilePhotoUrl != null && user.profilePhotoUrl!.isNotEmpty;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Foto Profil', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Format JPG, PNG, atau WebP dengan ukuran maksimal 2 MB.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                UserAvatar(
                  key: const Key('settings_user_avatar'),
                  user: user,
                  appConfig: appConfig,
                  size: 72,
                  previewBytes: pending?.bytes,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        user.name,
                        style: theme.textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        pending != null
                            ? 'Pratinjau: ${pending.filename}'
                            : (hasRemotePhoto
                                ? 'Foto profil aktif'
                                : 'Menggunakan avatar inisial'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: pending != null
                              ? colorScheme.secondary
                              : colorScheme.onSurfaceVariant,
                          fontWeight: pending != null
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (controller.photoError != null) ...<Widget>[
              const SizedBox(height: 14),
              InlineStatusBanner(
                key: const Key('photo_error_banner'),
                message: controller.photoError!,
                style: statusColors.dibatalkan,
              ),
            ],
            const SizedBox(height: 16),
            if (pending != null)
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('cancel_pending_photo_button'),
                      onPressed: controller.isBusyWithPhoto
                          ? null
                          : controller.cancelPendingPhoto,
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('upload_photo_confirm_button'),
                      onPressed: controller.isBusyWithPhoto ||
                              controller.isPhotoRateLimited
                          ? null
                          : _uploadPending,
                      icon: controller.isUploadingPhoto
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colorScheme.onPrimary,
                              ),
                            )
                          : const ExcludeSemantics(
                              child: Icon(
                                PhosphorIconsBold.checkCircle,
                                size: 18,
                              ),
                            ),
                      label: Text(
                        controller.isPhotoRateLimited
                            ? 'Tunggu ${controller.photoRateLimitSeconds} detik'
                            : 'Simpan Foto',
                        style: controller.isPhotoRateLimited
                            ? KopiKitaTypography.tabular(null)
                            : null,
                      ),
                    ),
                  ),
                ],
              )
            else
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  OutlinedButton.icon(
                    key: const Key('pick_photo_camera_button'),
                    onPressed: controller.isBusyWithPhoto
                        ? null
                        : () => controller.pickPhoto(fromCamera: true),
                    icon: const ExcludeSemantics(
                      child: Icon(PhosphorIconsRegular.camera, size: 18),
                    ),
                    label: const Text('Kamera'),
                  ),
                  OutlinedButton.icon(
                    key: const Key('pick_photo_gallery_button'),
                    onPressed: controller.isBusyWithPhoto
                        ? null
                        : () => controller.pickPhoto(fromCamera: false),
                    icon: const ExcludeSemantics(
                      child: Icon(PhosphorIconsRegular.images, size: 18),
                    ),
                    label: const Text('Galeri'),
                  ),
                  if (hasRemotePhoto)
                    TextButton.icon(
                      key: const Key('delete_photo_button'),
                      onPressed: controller.isBusyWithPhoto
                          ? null
                          : () => _confirmAndDeletePhoto(context),
                      style: TextButton.styleFrom(
                        foregroundColor: statusColors.dibatalkan.foreground,
                      ),
                      icon: controller.isDeletingPhoto
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const ExcludeSemantics(
                              child: Icon(PhosphorIconsRegular.trash, size: 18),
                            ),
                      label: const Text('Hapus Foto'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
