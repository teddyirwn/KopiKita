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
      return trimmed;
    }
    final normalizedPath = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    final baseUri = Uri.tryParse(apiBaseUrl);
    if (baseUri == null || !baseUri.hasScheme || baseUri.host.isEmpty) {
      return trimmed;
    }
    return baseUri.resolve(normalizedPath).toString();
  }

  static String _normalizeBaseUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }
}
