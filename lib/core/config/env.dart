/// Build-time configuration, set with `--dart-define`.
///
/// flutter run -t lib/main_cliente.dart \
///   --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1 \
///   --dart-define=APP_ENV=local
abstract final class Env {
  /// Base URL of the Yafika API, including the version prefix.
  /// The default targets the host machine from the Android emulator.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/api/v1',
  );

  /// local | staging | production
  static const String appEnv = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'local',
  );
}
