/// Application environment configuration for KopiKita Mobile.
///
/// Defaults to the `API-02` Mock Server (`http://localhost:4010/api/v1`) and
/// supports switching to Laravel API via `--dart-define=API_BASE_URL=...` or
/// offline in-app mock mode via `--dart-define=USE_MOCK_API=true`.
class AppConfig {
  AppConfig({
    String? apiBaseUrl,
    bool? useMockApi,
    this.mockScenario,
  })  : apiBaseUrl = _normalizeBaseUrl(apiBaseUrl ?? defaultApiBaseUrl),
        useMockApi = useMockApi ?? defaultUseMockApi;

  static const String defaultApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:4010/api/v1',
  );

  static const bool hasCustomApiBaseUrl = bool.hasEnvironment('API_BASE_URL');
  static const bool hasExplicitMockFlag = bool.hasEnvironment('USE_MOCK_API');
  static const bool _useMockApiEnv = bool.fromEnvironment(
    'USE_MOCK_API',
    defaultValue: false,
  );

  /// Connects directly to `API_BASE_URL` (default `http://localhost:4010/api/v1`)
  /// unless `--dart-define=USE_MOCK_API=true` is explicitly enabled.
  static bool get defaultUseMockApi => _useMockApiEnv;

  static const List<String> availableMockScenarios = <String>[
    'OUTLET_CLOSED',
    'MENU_UNAVAILABLE',
    'MAX_QUANTITY_EXCEEDED',
    'INVALID_STATUS_TRANSITION',
    'ORDER_CANNOT_BE_CANCELLED',
    'OTP_INVALID',
    'TOO_MANY_REQUESTS',
  ];

  final String apiBaseUrl;
  bool useMockApi;
  String? mockScenario;

  Uri buildUri(String path, [Map<String, String>? queryParameters]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$apiBaseUrl$normalizedPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return uri;
    }
    return uri.replace(queryParameters: queryParameters);
  }

  /// Resolves full URLs or relative media paths (e.g. `/storage/menus/mn-01.jpg`)
  /// against the origin of [apiBaseUrl]. Returns `null` when empty.
  String? resolveMediaUrl(String? rawUrl) {
    if (rawUrl == null) {
      return null;
    }
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      final uri = Uri.tryParse(trimmed);
      final baseUri = Uri.tryParse(apiBaseUrl);
      if (uri != null &&
          baseUri != null &&
          baseUri.hasScheme &&
          baseUri.host.isNotEmpty &&
          _isLoopbackHost(uri.host) &&
          uri.path.startsWith('/storage/')) {
        return Uri(
          scheme: baseUri.scheme,
          host: baseUri.host,
          port: baseUri.hasPort ? baseUri.port : null,
          path: uri.path,
          query: uri.hasQuery ? uri.query : null,
          fragment: uri.hasFragment ? uri.fragment : null,
        ).toString();
      }
      return _normalizeMediaUrl(trimmed);
    }
    final normalizedPath = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    final baseUri = Uri.tryParse(apiBaseUrl);
    if (baseUri == null || !baseUri.hasScheme || baseUri.host.isEmpty) {
      return trimmed;
    }
    return baseUri.resolve(normalizedPath).toString();
  }

  static bool _isLoopbackHost(String host) {
    final lower = host.toLowerCase();
    return lower == 'localhost' ||
        lower == '127.0.0.1' ||
        lower == '::1' ||
        lower == '[::1]' ||
        lower == '0.0.0.0';
  }

  /// Ensures `placehold.co` URLs request a raster PNG image instead of the
  /// default SVG response, which Flutter's `Image.network` cannot decode.
  static String _normalizeMediaUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.toLowerCase() != 'placehold.co') {
      return url;
    }

    final path = uri.path.endsWith('/') && uri.path.length > 1
        ? uri.path.substring(0, uri.path.length - 1)
        : uri.path;
    if (path.isEmpty || path == '/') {
      return url;
    }
    if (RegExp(r'(?:/|\.)(?:png|jpe?g|webp|gif)$', caseSensitive: false)
        .hasMatch(path)) {
      return url;
    }

    final String newPath;
    if (RegExp(r'/svg$', caseSensitive: false).hasMatch(path)) {
      newPath = '${path.substring(0, path.length - 4)}/png';
    } else if (RegExp(r'\.svg$', caseSensitive: false).hasMatch(path)) {
      newPath = '${path.substring(0, path.length - 4)}.png';
    } else {
      newPath = '$path/png';
    }

    return uri.replace(path: newPath).toString();
  }

  static String _normalizeBaseUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }
}
