/// Server state reported by GET /health.
class HealthStatus {
  const HealthStatus({
    required this.status,
    required this.version,
    required this.environment,
    required this.databaseOk,
    this.serverTime,
    this.requestId,
  });

  factory HealthStatus.fromJson(Map<String, Object?> json, {String? requestId}) {
    final checks = json['checks'];

    return HealthStatus(
      status: json['status']?.toString() ?? 'unknown',
      version: json['version']?.toString() ?? '?',
      environment: json['environment']?.toString() ?? '?',
      databaseOk: checks is Map && checks['database'] == 'ok',
      serverTime: DateTime.tryParse(json['time']?.toString() ?? ''),
      requestId: requestId,
    );
  }

  final String status;
  final String version;
  final String environment;
  final bool databaseOk;
  final DateTime? serverTime;
  final String? requestId;

  bool get isOk => status == 'ok';
}
