import 'package:flutter/foundation.dart' show kIsWeb;

/// Centralized API configuration for the GatiMitra FastAPI backend.
///
/// Override at build or run time using:
/// `flutter run --dart-define=API_BASE_URL=https://api.example.com`
abstract final class ApiConfig {
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl;
    }
    if (kIsWeb) {
      final host = Uri.base.host;
      final port = Uri.base.port;
      final isLocalDevHost = host == 'localhost' || host == '127.0.0.1';
      if (isLocalDevHost && port != 8000) {
        return 'http://127.0.0.1:8000';
      }
      return Uri.base.origin;
    }
    return 'http://127.0.0.1:8000';
  }

  static String get normalizedBaseUrl =>
      baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;

  static Uri get healthUri => Uri.parse('$normalizedBaseUrl/health');

  static Uri get profilesUri => Uri.parse('$normalizedBaseUrl/api/profiles');

  static Uri profileUri(String userId) =>
      Uri.parse('$normalizedBaseUrl/api/profiles/$userId');

  static Uri get consentUri => Uri.parse('$normalizedBaseUrl/api/consent');

  static Uri deleteUserUri(String userId) =>
      Uri.parse('$normalizedBaseUrl/api/users/$userId');

  static Uri get sessionsUri => Uri.parse('$normalizedBaseUrl/api/sessions');

  static Uri sessionsForUserUri(String userId) =>
      Uri.parse('$normalizedBaseUrl/api/sessions/$userId');

  static Uri shareUri(String userIdOrToken) =>
      Uri.parse('$normalizedBaseUrl/api/share/$userIdOrToken');

  static Uri demoSeedUri(String preset) =>
      Uri.parse('$normalizedBaseUrl/api/demo/seed/$preset');

  static Uri get insightsSummaryUri =>
      Uri.parse('$normalizedBaseUrl/api/insights/summary');
}
