import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../../catalog/models/outlet_model.dart';

/// Confirmation dialog enforcing single-outlet cart (`1 keranjang = 1 outlet`).
Future<bool> showOutletSwitchConfirmDialog(
  BuildContext context, {
  required OutletModel currentOutlet,
  required OutletModel targetOutlet,
  required int currentItemCount,
  required String menuName,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      final statusColors = theme.extension<KopiKitaStatusColors>()!;
      final style = statusColors.menunggu;

      return AlertDialog(
        key: const Key('outlet_switch_confirm_dialog'),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        icon: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: style.background,
            shape: BoxShape.circle,
            border: Border.all(color: style.border),
          ),
          child: ExcludeSemantics(
            child: Icon(
              PhosphorIconsRegular.storefront,
              color: style.foreground,
              size: 24,
            ),
          ),
        ),
        title: Text(
          'Ganti outlet dan kosongkan keranjang sebelumnya?',
          style: theme.textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        content: Text(
          'Keranjang Anda saat ini berisi $currentItemCount item dari '
          '${currentOutlet.name}. Menambahkan "$menuName" dari '
          '${targetOutlet.name} akan mengosongkan keranjang sebelumnya.',
          style: theme.textTheme.bodyMedium,
        ),
        actions: <Widget>[
          OutlinedButton(
            key: const Key('outlet_switch_cancel_button'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('outlet_switch_confirm_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Kosongkan & Tambah'),
          ),
        ],
      );
    },
  );

  return result ?? false;
}
