import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/kopikita_theme.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../auth/models/user_model.dart';
import '../controllers/account_controller.dart';
import '../widgets/user_avatar.dart';
import 'change_password_screen.dart';
import 'edit_profile_screen.dart';

/// Structured settings hub for Tab 3 (`Pengaturan`): profile summary, focused
/// account navigation tiles, 3-option theme mode selector, logout confirmation,
/// and subtle API mode footer.
class SettingsHubScreen extends StatelessWidget {
  const SettingsHubScreen({
    super.key,
    required this.authController,
    required this.accountController,
    this.isEmbeddedTab = true,
  });

  final AuthController authController;
  final AccountController accountController;
  final bool isEmbeddedTab;

  void _openEditProfile(BuildContext context) {
    accountController.clearFormFeedback();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditProfileScreen(
          authController: authController,
          accountController: accountController,
        ),
      ),
    );
  }

  void _openChangePassword(BuildContext context) {
    accountController.clearFormFeedback();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChangePasswordScreen(
          accountController: accountController,
        ),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final statusColors = Theme.of(context).extension<KopiKitaStatusColors>()!;
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('logout_confirm_dialog'),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('Keluar dari KopiKita?'),
          content: const Text(
            'Anda perlu masuk kembali untuk melakukan pre-order.',
          ),
          actions: <Widget>[
            OutlinedButton(
              key: const Key('logout_cancel_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              key: const Key('logout_confirm_button'),
              style: FilledButton.styleFrom(
                backgroundColor: statusColors.dibatalkan.background,
                foregroundColor: statusColors.dibatalkan.foreground,
                side: BorderSide(color: statusColors.dibatalkan.border),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Keluar'),
            ),
          ],
        );
      },
    );

    if (shouldLogout == true) {
      await authController.logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;

    return Scaffold(
      key: const Key('settings_hub_screen'),
      appBar: AppBar(
        automaticallyImplyLeading: !isEmbeddedTab,
        leading: isEmbeddedTab
            ? null
            : IconButton(
                tooltip: 'Kembali',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(LucideIcons.arrowLeft),
              ),
        title: const Text('Pengaturan'),
      ),
      body: SafeArea(
        bottom: !isEmbeddedTab,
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
                      _ProfileSummaryCard(
                        user: user,
                        appConfig: authController.config,
                      ),
                      const SizedBox(height: 20),
                      _SectionLabel(label: 'Akun', colorScheme: colorScheme),
                      const SizedBox(height: 8),
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: <Widget>[
                            _SettingsMenuTile(
                              tileKey: const Key('settings_edit_profile_tile'),
                              icon: LucideIcons.userPen,
                              title: 'Edit Profil & Foto',
                              subtitle: 'Foto profil, nama, email, dan nomor HP',
                              onTap: () => _openEditProfile(context),
                            ),
                            const Divider(height: 1),
                            _SettingsMenuTile(
                              tileKey: const Key(
                                'settings_change_password_tile',
                              ),
                              icon: LucideIcons.keyRound,
                              title: 'Ganti Kata Sandi',
                              subtitle: 'Perbarui kata sandi keamanan akun',
                              onTap: () => _openChangePassword(context),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      _SectionLabel(
                        label: 'Tampilan',
                        colorScheme: colorScheme,
                      ),
                      const SizedBox(height: 8),
                      _ThemeSelectorCard(
                        themeMode: authController.themeMode,
                        onThemeModeChanged: authController.setThemeMode,
                      ),
                      const SizedBox(height: 24),
                      OutlinedButton.icon(
                        key: const Key('logout_button'),
                        onPressed: authController.isLoading
                            ? null
                            : () => _confirmLogout(context),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 48),
                          foregroundColor: statusColors.dibatalkan.foreground,
                          side: BorderSide(
                            color: statusColors.dibatalkan.border,
                          ),
                        ),
                        icon: authController.isLoading
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: statusColors.dibatalkan.foreground,
                                ),
                              )
                            : const ExcludeSemantics(
                                child: Icon(LucideIcons.logOut, size: 18),
                              ),
                        label: Text(
                          authController.isLoading ? 'Keluar...' : 'Keluar',
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'KopiKita Pre-Order • ${authController.useMockApi ? 'Mode Mock API' : 'Mode Live API'}',
                        key: const Key('settings_api_mode_footer'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({
    required this.label,
    required this.colorScheme,
  });

  final String label;
  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        label,
        style: theme.textTheme.bodySmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _ProfileSummaryCard extends StatelessWidget {
  const _ProfileSummaryCard({
    required this.user,
    required this.appConfig,
  });

  final UserModel user;
  final AppConfig appConfig;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final phoneDisplay =
        (user.phoneNumber != null && user.phoneNumber!.trim().isNotEmpty)
            ? user.phoneNumber!.trim()
            : 'Belum diatur';

    return Card(
      key: const Key('settings_profile_summary_card'),
      color: colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            UserAvatar(
              key: const Key('settings_hub_user_avatar'),
              user: user,
              appConfig: appConfig,
              size: 56,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    user.name,
                    key: const Key('settings_profile_name'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user.email,
                    key: const Key('settings_profile_email'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      ExcludeSemantics(
                        child: Icon(
                          LucideIcons.phone,
                          size: 13,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          phoneDisplay,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KopiKitaTypography.tabular(
                            theme.textTheme.bodySmall,
                          ).copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsMenuTile extends StatelessWidget {
  const _SettingsMenuTile({
    required this.tileKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Key tileKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      key: tileKey,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colorScheme.outline),
                ),
                child: ExcludeSemantics(
                  child: Icon(icon, size: 18, color: colorScheme.onSurface),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ExcludeSemantics(
                child: Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeSelectorCard extends StatelessWidget {
  const _ThemeSelectorCard({
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Tema Aplikasi',
              style: theme.textTheme.titleMedium?.copyWith(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Sesuaikan tampilan layar aplikasi.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            SegmentedButton<ThemeMode>(
              key: const Key('settings_theme_selector'),
              showSelectedIcon: false,
              segments: const <ButtonSegment<ThemeMode>>[
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.system,
                  label: _ThemeOptionLabel(
                    key: Key('theme_option_system'),
                    icon: LucideIcons.monitorSmartphone,
                    label: 'Sistem',
                  ),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.light,
                  label: _ThemeOptionLabel(
                    key: Key('theme_option_light'),
                    icon: LucideIcons.sun,
                    label: 'Terang',
                  ),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.dark,
                  label: _ThemeOptionLabel(
                    key: Key('theme_option_dark'),
                    icon: LucideIcons.moon,
                    label: 'Gelap',
                  ),
                ),
              ],
              selected: <ThemeMode>{themeMode},
              onSelectionChanged: (selection) {
                if (selection.isNotEmpty) {
                  onThemeModeChanged(selection.first);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeOptionLabel extends StatelessWidget {
  const _ThemeOptionLabel({
    super.key,
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ExcludeSemantics(child: Icon(icon, size: 15)),
          const SizedBox(width: 5),
          Text(label, maxLines: 1, softWrap: false),
        ],
      ),
    );
  }
}
