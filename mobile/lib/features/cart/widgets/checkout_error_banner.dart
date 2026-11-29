import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../../orders/models/checkout_error.dart';

/// Friendly inline error banner displayed in [CartScreen] when `POST /orders`
/// rejects checkout without clearing valid cart items.
class CheckoutErrorBanner extends StatelessWidget {
  const CheckoutErrorBanner({
    super.key,
    required this.error,
    required this.onDismiss,
    this.onRetry,
    this.onOpenAccountSettings,
  });

  final CheckoutError error;
  final VoidCallback onDismiss;
  final VoidCallback? onRetry;
  final VoidCallback? onOpenAccountSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColors = theme.extension<KopiKitaStatusColors>()!;
    final style = statusColors.dibatalkan;

    return Card(
      key: const Key('cart_checkout_error_banner'),
      color: style.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: style.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: ExcludeSemantics(
                    child: Icon(
                      PhosphorIconsRegular.warningCircle,
                      color: style.foreground,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          error.title,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: style.foreground,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          error.message,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: style.foreground,
                          ),
                        ),
                        if (error.unavailableMenuNames.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 6),
                          Text(
                            'Menu habis: ${error.unavailableMenuNames.join(', ')}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: style.foreground,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('cart_checkout_error_dismiss_button'),
                  tooltip: 'Tutup pesan error',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: onDismiss,
                  icon: Icon(
                    PhosphorIconsRegular.xCircle,
                    size: 20,
                    color: style.foreground,
                  ),
                ),
              ],
            ),
            if (error.isRetryable && onRetry != null) ...<Widget>[
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: OutlinedButton.icon(
                  key: const Key('cart_checkout_retry_button'),
                  onPressed: onRetry,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                    foregroundColor: style.foreground,
                    side: BorderSide(color: style.border),
                  ),
                  icon: const ExcludeSemantics(
                    child: Icon(PhosphorIconsRegular.arrowClockwise, size: 18),
                  ),
                  label: const Text('Coba Lagi'),
                ),
              ),
            ] else if (error.kind ==
                    CheckoutFailureKind.phoneNumberRequired &&
                onOpenAccountSettings != null) ...<Widget>[
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: OutlinedButton.icon(
                  key: const Key('cart_checkout_open_settings_button'),
                  onPressed: onOpenAccountSettings,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                    foregroundColor: style.foreground,
                    side: BorderSide(color: style.border),
                  ),
                  icon: const ExcludeSemantics(
                    child: Icon(PhosphorIconsRegular.userGear, size: 18),
                  ),
                  label: const Text('Lengkapi Nomor HP'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
