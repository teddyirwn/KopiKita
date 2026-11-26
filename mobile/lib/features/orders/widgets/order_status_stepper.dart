import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../models/order_model.dart';
import '../models/order_status.dart';

/// Visual 4-stage order progress stepper (`MENUNGGU -> DIPROSES -> SIAP_DIAMBIL -> SELESAI`)
/// or explicit cancelled status banner (`FR-M06`, `BR-01`, `BR-02`).
class OrderStatusStepper extends StatelessWidget {
  const OrderStatusStepper({
    super.key,
    required this.order,
    this.isAutoPolling = false,
    this.isRefreshing = false,
    this.pollingIntervalSeconds = 5,
  });

  final OrderModel order;
  final bool isAutoPolling;
  final bool isRefreshing;
  final int pollingIntervalSeconds;

  static const List<OrderStatus> _steps = <OrderStatus>[
    OrderStatus.menunggu,
    OrderStatus.diproses,
    OrderStatus.siapDiambil,
    OrderStatus.selesai,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;

    if (order.status == OrderStatus.dibatalkan) {
      return _CancelledStatusCard(
        order: order,
        style: statusColors.dibatalkan,
      );
    }

    final currentStepIndex = _steps.indexOf(order.status);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final pollingStyle = statusColors.diproses;

    return Card(
      key: const Key('order_status_stepper'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Status Pesanan',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (isAutoPolling)
                  Container(
                    key: const Key('order_polling_indicator'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: pollingStyle.background,
                      borderRadius: BorderRadius.circular(9999),
                      border: Border.all(color: pollingStyle.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        ExcludeSemantics(
                          child: isRefreshing
                              ? SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: pollingStyle.foreground,
                                  ),
                                )
                              : Icon(
                                  PhosphorIconsRegular.arrowsClockwise,
                                  size: 13,
                                  color: pollingStyle.foreground,
                                ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isRefreshing
                              ? 'Memperbarui...'
                              : 'Auto-refresh $pollingIntervalSeconds dtk',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: pollingStyle.foreground,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            for (int i = 0; i < _steps.length; i++) ...<Widget>[
              _StepperStageRow(
                step: _steps[i],
                subtitle: _subtitleFor(_steps[i]),
                isCompleted: currentStepIndex > i ||
                    (order.status == OrderStatus.selesai &&
                        i == _steps.length - 1),
                isCurrent: currentStepIndex == i &&
                    order.status != OrderStatus.selesai,
                isLast: i == _steps.length - 1,
                style: _steps[i].styleFrom(statusColors),
                completedStyle: statusColors.siapDiambil,
                colorScheme: colorScheme,
                animationDuration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _subtitleFor(OrderStatus status) {
    switch (status) {
      case OrderStatus.menunggu:
        return 'Pesanan masuk antrean dan masih dapat dibatalkan.';
      case OrderStatus.diproses:
        return 'Barista sedang meracik pesanan Anda.';
      case OrderStatus.siapDiambil:
        return 'Tunjukkan kode 6 karakter di loket pengambilan.';
      case OrderStatus.selesai:
        return 'Pesanan telah diserahkan dan selesai.';
      case OrderStatus.dibatalkan:
      case OrderStatus.unknown:
        return '';
    }
  }
}

class _StepperStageRow extends StatelessWidget {
  const _StepperStageRow({
    required this.step,
    required this.subtitle,
    required this.isCompleted,
    required this.isCurrent,
    required this.isLast,
    required this.style,
    required this.completedStyle,
    required this.colorScheme,
    required this.animationDuration,
  });

  final OrderStatus step;
  final String subtitle;
  final bool isCompleted;
  final bool isCurrent;
  final bool isLast;
  final KopiKitaStatusStyle style;
  final KopiKitaStatusStyle completedStyle;
  final ColorScheme colorScheme;
  final Duration animationDuration;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isHighlighted = isCompleted || isCurrent;
    final activeStyle = isCurrent ? style : completedStyle;

    final Color circleBg = isHighlighted
        ? activeStyle.background
        : colorScheme.surfaceContainerHighest;
    final Color circleBorder =
        isHighlighted ? activeStyle.border : colorScheme.outline;
    final Color circleFg =
        isHighlighted ? activeStyle.foreground : colorScheme.onSurfaceVariant;
    final Color connectorColor =
        isCompleted ? completedStyle.border : colorScheme.outline;

    return IntrinsicHeight(
      key: Key('order_step_${step.apiValue}'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 34,
            child: Column(
              children: <Widget>[
                AnimatedContainer(
                  duration: animationDuration,
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: circleBg,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: circleBorder,
                      width: isCurrent ? 2 : 1.2,
                    ),
                  ),
                  child: ExcludeSemantics(
                    child: Icon(
                      isCompleted ? PhosphorIconsBold.check : step.icon,
                      size: 16,
                      color: circleFg,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: connectorColor,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          step.label,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight:
                                isHighlighted ? FontWeight.w700 : FontWeight.w500,
                            color: isHighlighted
                                ? colorScheme.onSurface
                                : colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      if (isCurrent) ...<Widget>[
                        const SizedBox(width: 8),
                        Container(
                          key: Key('order_step_current_badge_${step.apiValue}'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: style.background,
                            borderRadius: BorderRadius.circular(9999),
                            border: Border.all(color: style.border),
                          ),
                          child: Text(
                            'Saat ini',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: style.foreground,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: isHighlighted
                          ? colorScheme.onSurfaceVariant
                          : colorScheme.onSurfaceVariant.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CancelledStatusCard extends StatelessWidget {
  const _CancelledStatusCard({
    required this.order,
    required this.style,
  });

  final OrderModel order;
  final KopiKitaStatusStyle style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cancelledTime = order.formattedCancelledAtWib;

    return Card(
      key: const Key('order_stepper_cancelled_card'),
      color: style.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: style.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ExcludeSemantics(
              child: Icon(
                PhosphorIconsRegular.xCircle,
                size: 22,
                color: style.foreground,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Pesanan Dibatalkan',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: style.foreground,
                    ),
                  ),
                  if (order.cancelReason != null) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      'Alasan: ${order.cancelReason}',
                      key: const Key('order_stepper_cancel_reason'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: style.foreground,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (cancelledTime != null) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      'Dibatalkan pada $cancelledTime',
                      key: const Key('order_stepper_cancelled_at'),
                      style: KopiKitaTypography.tabular(
                        theme.textTheme.bodySmall,
                      ).copyWith(color: style.foreground),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
