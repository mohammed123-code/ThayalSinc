import 'package:flutter/foundation.dart';

class AppConfig {
  const AppConfig._();

  static const String _envApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  /// Resolves the backend API base URL for the current platform:
  /// - Uses --dart-define=API_BASE_URL=... when provided.
  /// - On Android emulator, maps host machine to 10.0.2.2:3000.
  /// - On Web / desktop / iOS simulator, uses localhost:3000.
  static String get apiBaseUrl {
    if (_envApiBaseUrl.isNotEmpty) {
      return _envApiBaseUrl;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000/api/v1';
    }
    return 'http://localhost:3000/api/v1';
  }

  /// Dev-only mock OTP toggle; backend refuses mock OTP in production regardless.
  static const bool enableMockOtpUi = bool.fromEnvironment(
    'ENABLE_MOCK_OTP_UI',
    defaultValue: false,
  );
}
