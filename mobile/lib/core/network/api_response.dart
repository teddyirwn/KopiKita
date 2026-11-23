/// Represents the KopiKita Bagian 3 success envelope:
/// `{ "success": true, "message": "...", "meta": { "server_time": "..." }, "data": ... }`
class ApiResponse<T> {
  const ApiResponse({
    required this.success,
    required this.message,
    required this.rawServerTime,
    required this.data,
  });

  final bool success;
  final String message;
  final String? rawServerTime;
  final T data;

  DateTime? get serverTime {
    if (rawServerTime == null || rawServerTime!.isEmpty) {
      return null;
    }
    return DateTime.tryParse(rawServerTime!);
  }

  static ApiResponse<T> fromEnvelope<T>(
    Map<String, dynamic> json,
    T Function(dynamic data) parser,
  ) {
    final meta = json['meta'];
    final serverTime =
        meta is Map<String, dynamic> ? meta['server_time'] as String? : null;

    return ApiResponse<T>(
      success: json['success'] as bool? ?? true,
      message: json['message'] as String? ?? '',
      rawServerTime: serverTime,
      data: parser(json['data']),
    );
  }
}
