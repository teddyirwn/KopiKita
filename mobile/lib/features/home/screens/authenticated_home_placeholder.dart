import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../../auth/controllers/auth_controller.dart';

/// `[MOB-01]` Authenticated home placeholder before `[MOB-02]` (outlets & menu catalog).
class AuthenticatedHomePlaceholder extends StatelessWidget {
  const AuthenticatedHomePlaceholder({
    super.key,
    required this.authController,
  });

  final AuthController authController;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;
    final isDark = theme.brightness == Brightness.dark;
    final platformBrightness = MediaQuery.platformBrightnessOf(context);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: colorScheme.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: ExcludeSemantics(
                child: Icon(
                  PhosphorIconsBold.coffee,
                  color: colorScheme.onPrimary,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Text('KopiKita'),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip:
                isDark ? 'Beralih ke Mode Terang' : 'Beralih ke Mode Gelap',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () =>
                authController.toggleThemeMode(platformBrightness),
            icon: Icon(
              isDark ? PhosphorIconsRegular.sun : PhosphorIconsRegular.moon,
            ),
          ),
          IconButton(
            key: const Key('logout_button'),
            tooltip: 'Keluar',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: authController.isLoading ? null : authController.logout,
            icon: const Icon(PhosphorIconsRegular.signOut),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: authController,
          builder: (context, _) {
            final user = authController.currentUser;
            if (user == null) {
              return const SizedBox.shrink();
            }

            final siapStyle = statusColors.siapDiambil;
            final prosesStyle = statusColors.diproses;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: colorScheme.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: ExcludeSemantics(
                                      child: Icon(
                                        PhosphorIconsRegular.user,
                                        color: colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          user.name,
                                          style: theme.textTheme.titleLarge,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          user.email,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            color:
                                                colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: siapStyle.background,
                                      borderRadius: BorderRadius.circular(9999),
                                      border: Border.all(
                                        color: siapStyle.border,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        ExcludeSemantics(
                                          child: Icon(
                                            PhosphorIconsRegular.checkCircle,
                                            size: 14,
                                            color: siapStyle.foreground,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          user.role.toUpperCase(),
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: siapStyle.foreground,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              const Divider(height: 1),
                              const SizedBox(height: 16),
                              _InfoRow(
                                icon: PhosphorIconsRegular.phone,
                                label: 'Nomor HP Terdaftar',
                                value: user.phoneNumber ?? '-',
                                isTabular: true,
                              ),
                              const SizedBox(height: 10),
                              _InfoRow(
                                icon: PhosphorIconsRegular.clock,
                                label: 'Server Time (WIB)',
                                value: authController.serverTime ??
                                    'Sinkronisasi saat request berikutnya',
                                isTabular: true,
                              ),
                              const SizedBox(height: 10),
                              _InfoRow(
                                icon: PhosphorIconsRegular.plugsConnected,
                                label: 'Koneksi API',
                                value: authController.useMockApi
                                    ? 'In-App Mock API (Siap Offline/Dev)'
                                    : authController.apiBaseUrl,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Card(
                        color: colorScheme.surfaceContainerHighest,
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: prosesStyle.background,
                                  borderRadius: BorderRadius.circular(9999),
                                  border: Border.all(color: prosesStyle.border),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    ExcludeSemantics(
                                      child: Icon(
                                        PhosphorIconsRegular.storefront,
                                        size: 14,
                                        color: prosesStyle.foreground,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Fondasi MOB-01 Aktif',
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: prosesStyle.foreground,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Sesi Pelanggan & Tema DESIGN.md Siap',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Langkah selanjutnya pada tahap [MOB-02] akan menambahkan pemilihan 3 outlet perkantoran (07.00–17.00 WIB) dan katalog 12 menu dalam 4 kategori.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 16),
                              OutlinedButton.icon(
                                key: const Key('logout_cta_button'),
                                onPressed: authController.isLoading
                                    ? null
                                    : authController.logout,
                                icon: const ExcludeSemantics(
                                  child: Icon(PhosphorIconsRegular.signOut),
                                ),
                                label: const Text('Keluar dari Akun'),
                              ),
                            ],
                          ),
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

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isTabular = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool isTabular;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final valueStyle = isTabular
        ? KopiKitaTypography.tabular(theme.textTheme.bodyMedium)
        : theme.textTheme.bodyMedium;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ExcludeSemantics(
          child: Icon(icon, size: 18, color: colorScheme.onSurfaceVariant),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(label, style: theme.textTheme.bodySmall),
              const SizedBox(height: 2),
              Text(
                value,
                style: valueStyle?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
