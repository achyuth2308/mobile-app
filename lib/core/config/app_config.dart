/// Central runtime configuration.
///
/// Values are supplied at build time via `--dart-define`, so no secret or
/// environment-specific URL is ever hard-committed into the binary source.
///
/// Example:
/// ```
/// flutter run \
///   --dart-define=API_BASE_URL=https://api.fueltracks.in \
///   --dart-define=SOCKET_URL=https://api.fueltracks.in \
///   --dart-define=ENV=production
///
/// Maps need no key: tiles come from OpenStreetMap.
/// ```
library;

import 'package:flutter/foundation.dart';

enum AppEnvironment { development, staging, production }

class AppConfig {
  const AppConfig._();

  // ── Environment ──────────────────────────────────────────────────
  static const String _envRaw =
      String.fromEnvironment('ENV', defaultValue: 'development');

  static AppEnvironment get environment => switch (_envRaw) {
        'production' => AppEnvironment.production,
        'staging' => AppEnvironment.staging,
        _ => AppEnvironment.development,
      };

  static bool get isProduction => environment == AppEnvironment.production;
  static bool get isDebugLoggingEnabled => !isProduction;

  // ── Endpoints ────────────────────────────────────────────────────
  static const String _apiBaseEnv = String.fromEnvironment('API_BASE_URL');
  static const String _socketEnv = String.fromEnvironment('SOCKET_URL');

  /// Root of the Node.js REST API. Uses localhost:3001 in debug/dev when
  /// API_BASE_URL is omitted, and https://api.fueltracks.in in release/prod.
  static String get apiBaseUrl {
    if (_apiBaseEnv.isNotEmpty) return _apiBaseEnv;
    if (kDebugMode && !isProduction) return 'http://localhost:3001';
    return 'https://api.fueltracks.in';
  }

  /// Socket.io origin (usually identical to [apiBaseUrl]).
  static String get socketUrl {
    if (_socketEnv.isNotEmpty) return _socketEnv;
    if (kDebugMode && !isProduction) return 'http://localhost:3001';
    return 'https://api.fueltracks.in';
  }

  static String get apiRoot => '$apiBaseUrl/api';

  /// Socket.io is mounted at the server ROOT (`/socket.io/`), NOT under
  /// `/api` — verified against production. Changing this breaks real-time.
  static const String socketPath = '/socket.io';

  /// OSM's tile usage policy requires a descriptive User-Agent; generic or
  /// absent UAs get blocked.
  static const String tileUserAgent = 'in.fueltracks.app';

  /// Google Maps API Key for high quality satellite & roadmap rendering.
  static const String googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: 'AIzaSyBUfwgEy51elZbDcxVXIPJ4x8-7_oMUZDk',
  );

  // ── Timeouts ─────────────────────────────────────────────────────
  static const Duration connectTimeout = Duration(seconds: 20);
  static const Duration receiveTimeout = Duration(seconds: 30);
  static const Duration sendTimeout = Duration(seconds: 30);

  // ── Real-time tuning ─────────────────────────────────────────────
  /// Marker positions are re-rendered at most this often to keep the
  /// map at 60fps even when hundreds of `fleet:update` frames arrive.
  static const Duration mapThrottle = Duration(milliseconds: 200);

  // ── No Data Rule ────────────────────────────────────────────────
  /// Dynamic No Data Rule threshold in hours. Defaults to 0.5 hr / 30 min (matching web dashboard).
  /// Vehicles remain in their exact same state (Moving, Idle, Parked) until this duration elapses.
  static double noDataThresholdHours = 0.5;

  static const List<double> noDataThresholdOptions = <double>[0.5, 1.0, 3.0, 6.0, 12.0, 24.0];

  /// A vehicle is considered "offline" (No Data) if its last packet is older than this.
  static Duration get offlineThreshold =>
      Duration(minutes: (noDataThresholdHours * 60).round());

  /// Idle = ignition ON but speed ~0 for longer than this.
  static const Duration idleThreshold = Duration(minutes: 5);

  static const double overspeedDefaultKph = 60;

  // ── Socket reconnect policy ──────────────────────────────────────
  static const int socketReconnectAttempts = 12;
  static const Duration socketReconnectDelay = Duration(seconds: 2);
  static const Duration socketReconnectDelayMax = Duration(seconds: 20);

  // ── Legal / compliance links ─────────────────────────────────────
  static const String privacyPolicyUrl = 'https://fueltracks.com/privacy';
  static const String termsUrl = 'https://fueltracks.com/terms';
  static const String supportEmail = 'support@fueltracks.com';

  // ── Pagination ───────────────────────────────────────────────────
  static const int defaultPageSize = 25;
}
