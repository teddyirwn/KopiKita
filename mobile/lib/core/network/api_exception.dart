/// Represents the KopiKita Bagian 3 error envelope:
/// `{ "success": false, "error": { "code": "...", "message": "...", "details": ... } }`
class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
    this.details,
    this.retryAfterSeconds,
  });

  factory ApiException.fromResponseMap({
    required int statusCode,
    required Map<String, dynamic> body,
    Map<String, String>? headers,
  }) {
    final errorObj = body['error'];
    if (errorObj is Map<String, dynamic>) {
      final details = errorObj['details'];
      return ApiException(
        statusCode: statusCode,
        code: errorObj['code'] as String? ?? 'UNKNOWN_ERROR',
        message: errorObj['message'] as String? ??
            'Terjadi kesalahan saat memproses permintaan.',
        details: details,
        retryAfterSeconds: _extractRetryAfter(details, headers),
      );
    }
    final fallbackMessage = statusCode >= 500
        ? 'Terjadi gangguan pada server (HTTP $statusCode). Silakan coba beberapa saat lagi.'
        : (body['message'] as String? ??
            'Terjadi kesalahan jaringan (HTTP $statusCode).');
    return ApiException(
      statusCode: statusCode,
      code: 'HTTP_$statusCode',
      message: fallbackMessage,
      details: body,
      retryAfterSeconds: _extractRetryAfter(body, headers),
    );
  }

  final int statusCode;
  final String code;
  final String message;
  final dynamic details;
  final int? retryAfterSeconds;

  /// Extracts per-field validation messages from `error.details`.
  Map<String, String> get fieldErrors {
    if (details is! Map<String, dynamic>) {
      return const <String, String>{};
    }
    final rawMap = details as Map<String, dynamic>;
    final parsed = <String, String>{};
    for (final entry in rawMap.entries) {
      final value = entry.value;
      if (value is String && value.trim().isNotEmpty) {
        parsed[entry.key] = value.trim();
      } else if (value is List<dynamic>) {
        final first = value.whereType<String>().firstOrNull?.trim();
        if (first != null && first.isNotEmpty) {
          parsed[entry.key] = first;
        }
      }
    }
    return Map<String, String>.unmodifiable(parsed);
  }

  static int? _extractRetryAfter(
    dynamic details,
    Map<String, String>? headers,
  ) {
    if (details is Map<String, dynamic>) {
      final raw = details['retry_after_seconds'];
      if (raw is num && raw > 0) {
        return raw.ceil();
      }
    }
    if (headers != null) {
      for (final entry in headers.entries) {
        if (entry.key.toLowerCase() == 'retry-after') {
          final parsed = int.tryParse(entry.value.trim());
          if (parsed != null && parsed > 0) {
            return parsed;
          }
        }
      }
    }
    return null;
  }

  @override
  String toString() => 'ApiException($statusCode, $code): $message';
}
