import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';

/// Displays a confirmation dialog collecting a mandatory `cancel_reason`
/// (minimum 5 characters, max 255) matching `CancelOrderRequest` (`FR-M07`, `BR-01`).
Future<String?> showCancelOrderDialog(
  BuildContext context, {
  required String pickupCode,
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _CancelOrderDialog(pickupCode: pickupCode),
  );
}

class _CancelOrderDialog extends StatefulWidget {
  const _CancelOrderDialog({required this.pickupCode});

  final String pickupCode;

  @override
  State<_CancelOrderDialog> createState() => _CancelOrderDialogState();
}

class _CancelOrderDialogState extends State<_CancelOrderDialog> {
  static const int _minReasonLength = 5;
  static const int _maxReasonLength = 255;
  static const List<String> _quickReasons = <String>[
    'Salah pilih outlet',
    'Salah pilih menu',
    'Berubah pikiran',
    'Waktu tunggu terlalu lama',
  ];

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  void _selectQuickReason(String reason) {
    _reasonController.value = TextEditingValue(
      text: reason,
      selection: TextSelection.collapsed(offset: reason.length),
    );
    setState(() {});
  }

  void _submit() {
    if (_formKey.currentState?.validate() != true) {
      return;
    }
    Navigator.of(context).pop(_reasonController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;
    final trimmedLength = _reasonController.text.trim().length;

    return AlertDialog(
      key: const Key('cancel_order_dialog'),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: <Widget>[
          ExcludeSemantics(
            child: Icon(
              PhosphorIconsRegular.warningCircle,
              color: statusColors.dibatalkan.foreground,
              size: 22,
            ),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text('Batalkan Pesanan?'),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Pesanan dengan kode ${widget.pickupCode} akan dibatalkan dan tidak diproses oleh barista.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Pilih alasan cepat atau tulis alasan Anda:',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (int i = 0; i < _quickReasons.length; i++)
                      ChoiceChip(
                        key: Key('cancel_reason_chip_$i'),
                        label: Text(_quickReasons[i]),
                        selected:
                            _reasonController.text.trim() == _quickReasons[i],
                        onSelected: (_) => _selectQuickReason(_quickReasons[i]),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('cancel_reason_field'),
                  controller: _reasonController,
                  maxLength: _maxReasonLength,
                  minLines: 2,
                  maxLines: 3,
                  textInputAction: TextInputAction.done,
                  style: theme.textTheme.bodyLarge,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Alasan pembatalan',
                    hintText: 'Minimal 5 karakter (mis. Salah pilih outlet)',
                    counterText: '',
                  ),
                  validator: (value) {
                    final trimmed = (value ?? '').trim();
                    if (trimmed.isEmpty) {
                      return 'Alasan pembatalan wajib diisi.';
                    }
                    if (trimmed.length < _minReasonLength) {
                      return 'Alasan pembatalan minimal $_minReasonLength karakter.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Wajib minimal $_minReasonLength karakter.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    Text(
                      '$trimmedLength/$_maxReasonLength',
                      style: KopiKitaTypography.tabular(
                        theme.textTheme.bodySmall,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: <Widget>[
        OutlinedButton(
          key: const Key('cancel_order_dialog_dismiss_button'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Kembali'),
        ),
        FilledButton(
          key: const Key('cancel_order_dialog_confirm_button'),
          onPressed: _submit,
          style: FilledButton.styleFrom(
            backgroundColor: colorScheme.error,
            foregroundColor: colorScheme.onError,
          ),
          child: const Text('Ya, Batalkan'),
        ),
      ],
    );
  }
}
