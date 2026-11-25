/// Represents the KopiKita Bagian 3 error envelope:
/// `{ "success": false, "error": { "code": "...", "message": "...", "details": ... } }`
class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
    this.details,
  });

  factory ApiException.fromResponseMap({
    required int statusCode,
    required Map<String, dynamic> body,
  }) {
    final errorObj = body['error'];
    if (errorObj is Map<String, dynamic>) {
      return ApiException(
        statusCode: statusCode,
        code: errorObj['code'] as String? ?? 'UNKNOWN_ERROR',
        message: errorObj['message'] as String? ??
            'Terjadi kesalahan saat memproses permintaan.',
        details: errorObj['details'],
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
    );
  }

  final int statusCode;
  final String code;
  final String message;
  final dynamic details;

  @override
  String toString() => 'ApiException($statusCode, $code): $message';
}
