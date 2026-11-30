import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Parsed push notification payload emitted by backend `SendOrderStatusPush`
/// (`ORDER_READY` / `ORDER_CANCELLED`) and serialized into local notification
/// tap payloads.
@immutable
class PushNotificationPayload {
  const PushNotificationPayload({
    required this.type,
    required this.title,
    required this.body,
    this.orderId,
    this.pickupCode,
    this.status,
    this.outletName,
    this.cancelReason,
  });

  factory PushNotificationPayload.fromRemoteData({
    required Map<String, dynamic> data,
    String? notificationTitle,
    String? notificationBody,
  }) {
    final type = _readNonEmptyString(data['type'])?.toUpperCase() ?? '';
    final orderId = _parsePositiveInt(data['order_id']);
    final pickupCode = _readNonEmptyString(data['pickup_code']);
    final status = _readNonEmptyString(data['status'])?.toUpperCase();
    final outletName = _readNonEmptyString(data['outlet_name']);
    final cancelReason = _readNonEmptyString(data['cancel_reason']);

    final resolvedTitle = _readNonEmptyString(notificationTitle) ??
        _readNonEmptyString(data['title']) ??
        _buildFallbackTitle(type: type, pickupCode: pickupCode);
    final resolvedBody = _readNonEmptyString(notificationBody) ??
        _readNonEmptyString(data['body']) ??
        _buildFallbackBody(
          type: type,
          outletName: outletName,
          cancelReason: cancelReason,
        );

    return PushNotificationPayload(
      type: type,
      orderId: orderId,
      pickupCode: pickupCode,
      status: status,
      outletName: outletName,
      cancelReason: cancelReason,
      title: resolvedTitle,
      body: resolvedBody,
    );
  }

  static PushNotificationPayload? fromLocalPayloadJson(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      return PushNotificationPayload.fromRemoteData(
        data: decoded,
        notificationTitle: _readNonEmptyString(decoded['title']),
        notificationBody: _readNonEmptyString(decoded['body']),
      );
    } catch (_) {
      return null;
    }
  }

  final String type;
  final int? orderId;
  final String? pickupCode;
  final String? status;
  final String? outletName;
  final String? cancelReason;
  final String title;
  final String body;

  bool get hasValidOrderId => orderId != null && orderId! > 0;

  String toLocalPayloadJson() {
    return jsonEncode(<String, dynamic>{
      'type': type,
      if (orderId != null) 'order_id': orderId.toString(),
      if (pickupCode != null) 'pickup_code': pickupCode,
      if (status != null) 'status': status,
      if (outletName != null) 'outlet_name': outletName,
      if (cancelReason != null) 'cancel_reason': cancelReason,
      'title': title,
      'body': body,
    });
  }

  static int? _parsePositiveInt(dynamic raw) {
    final parsed = switch (raw) {
      int value => value,
      num value => value.toInt(),
      String value => int.tryParse(value.trim()),
      _ => null,
    };
    if (parsed == null || parsed <= 0) {
      return null;
    }
    return parsed;
  }

  static String? _readNonEmptyString(dynamic raw) {
    if (raw == null) {
      return null;
    }
    final text = raw.toString().trim();
    return text.isEmpty ? null : text;
  }

  static String _buildFallbackTitle({
    required String type,
    required String? pickupCode,
  }) {
    final codeSuffix = pickupCode != null ? ' $pickupCode' : '';
    if (type == 'ORDER_READY') {
      return 'Pesanan$codeSuffix Siap Diambil!';
    }
    if (type == 'ORDER_CANCELLED') {
      return 'Pesanan$codeSuffix Dibatalkan';
    }
    return pickupCode != null
        ? 'Pembaruan Pesanan $pickupCode'
        : 'Pembaruan Pesanan KopiKita';
  }

  static String _buildFallbackBody({
    required String type,
    required String? outletName,
    required String? cancelReason,
  }) {
    if (type == 'ORDER_CANCELLED') {
      if (outletName != null && cancelReason != null) {
        return '$outletName: $cancelReason';
      }
      if (cancelReason != null) {
        return cancelReason;
      }
      if (outletName != null) {
        return 'Pesanan Anda di $outletName dibatalkan oleh barista.';
      }
      return 'Pesanan Anda dibatalkan oleh barista.';
    }
    if (type == 'ORDER_READY') {
      if (outletName != null) {
        return 'Pesanan Anda di $outletName sudah siap diambil (bayar di kasir).';
      }
      return 'Pesanan Anda sudah siap diambil di kasir.';
    }
    if (outletName != null) {
      return 'Status pesanan Anda di $outletName telah diperbarui.';
    }
    return 'Ketuk untuk melihat status terbaru pesanan Anda.';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is PushNotificationPayload &&
        other.type == type &&
        other.orderId == orderId &&
        other.pickupCode == pickupCode &&
        other.status == status &&
        other.outletName == outletName &&
        other.cancelReason == cancelReason &&
        other.title == title &&
        other.body == body;
  }

  @override
  int get hashCode => Object.hash(
        type,
        orderId,
        pickupCode,
        status,
        outletName,
        cancelReason,
        title,
        body,
      );
}
