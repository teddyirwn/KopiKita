import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../models/outlet_model.dart';
import 'outlet_status_badge.dart';

/// Opens a bottom sheet allowing customers to switch between the 3 outlets.
Future<OutletModel?> showOutletSwitcherSheet(
  BuildContext context, {
  required List<OutletModel> outlets,
  required int? selectedOutletId,
}) {
  return showModalBottomSheet<OutletModel>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      final colorScheme = theme.colorScheme;
      final isDark = theme.brightness == Brightness.dark;
      final activeAccent =
          isDark ? colorScheme.primary : KopiKitaColors.mango700;

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.7,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Ganti Outlet KopiKita',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  'Ketersediaan menu dan status buka mengikuti masing-masing outlet.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: outlets.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final outlet = outlets[index];
                      final isSelected = outlet.id == selectedOutletId;

                      return Material(
                        color: isSelected
                            ? colorScheme.surfaceContainerHighest
                            : colorScheme.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: isSelected
                                ? colorScheme.primary
                                : colorScheme.outline,
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: Key('switcher_outlet_${outlet.id}'),
                          onTap: () => Navigator.of(sheetContext).pop(outlet),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 64),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Text(
                                          outlet.name,
                                          style: theme.textTheme.bodyLarge
                                              ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          outlet.locationDetail.isNotEmpty
                                              ? '${outlet.code} • ${outlet.locationDetail}'
                                              : outlet.code,
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  OutletStatusBadge(
                                    isOpenNow: outlet.isOpenNow,
                                  ),
                                  if (isSelected) ...<Widget>[
                                    const SizedBox(width: 8),
                                    ExcludeSemantics(
                                      child: Icon(
                                        PhosphorIconsRegular.check,
                                        size: 18,
                                        color: activeAccent,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
