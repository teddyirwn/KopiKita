import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';

/// Five canonical order lifecycle statuses (`BR-01`, `BR-02`), plus a safe
/// [unknown] fallback so unexpected API values never expose cancel actions.
enum OrderStatus {
  menunggu,
  diproses,
  siapDiambil,
  selesai,
  dibatalkan,
  unknown;

  String get apiValue {
    switch (this) {
      case OrderStatus.menunggu:
        return 'MENUNGGU';
      case OrderStatus.diproses:
        return 'DIPROSES';
      case OrderStatus.siapDiambil:
        return 'SIAP_DIAMBIL';
      case OrderStatus.selesai:
        return 'SELESAI';
      case OrderStatus.dibatalkan:
        return 'DIBATALKAN';
      case OrderStatus.unknown:
        return 'UNKNOWN';
    }
  }

  String get label {
    switch (this) {
      case OrderStatus.menunggu:
        return 'Menunggu';
      case OrderStatus.diproses:
        return 'Diproses';
      case OrderStatus.siapDiambil:
        return 'Siap Diambil';
      case OrderStatus.selesai:
        return 'Selesai';
      case OrderStatus.dibatalkan:
        return 'Dibatalkan';
      case OrderStatus.unknown:
        return 'Status Tidak Dikenal';
    }
  }

  bool get isActive =>
      this == OrderStatus.menunggu ||
      this == OrderStatus.diproses ||
      this == OrderStatus.siapDiambil;

  bool get isTerminal =>
      this == OrderStatus.selesai || this == OrderStatus.dibatalkan;

  bool get canCustomerCancel => this == OrderStatus.menunggu;

  IconData get icon {
    switch (this) {
      case OrderStatus.menunggu:
        return PhosphorIconsRegular.clock;
      case OrderStatus.diproses:
        return PhosphorIconsRegular.fire;
      case OrderStatus.siapDiambil:
        return PhosphorIconsRegular.checkCircle;
      case OrderStatus.selesai:
        return PhosphorIconsRegular.sealCheck;
      case OrderStatus.dibatalkan:
        return PhosphorIconsRegular.xCircle;
      case OrderStatus.unknown:
        return PhosphorIconsRegular.question;
    }
  }

  KopiKitaStatusStyle styleFrom(KopiKitaStatusColors colors) {
    switch (this) {
      case OrderStatus.menunggu:
        return colors.menunggu;
      case OrderStatus.diproses:
        return colors.diproses;
      case OrderStatus.siapDiambil:
        return colors.siapDiambil;
      case OrderStatus.selesai:
      case OrderStatus.unknown:
        return colors.selesai;
      case OrderStatus.dibatalkan:
        return colors.dibatalkan;
    }
  }

  static OrderStatus fromApi(String? raw) {
    switch (raw?.trim().toUpperCase()) {
      case 'MENUNGGU':
        return OrderStatus.menunggu;
      case 'DIPROSES':
        return OrderStatus.diproses;
      case 'SIAP_DIAMBIL':
        return OrderStatus.siapDiambil;
      case 'SELESAI':
        return OrderStatus.selesai;
      case 'DIBATALKAN':
        return OrderStatus.dibatalkan;
      default:
        return OrderStatus.unknown;
    }
  }
}
