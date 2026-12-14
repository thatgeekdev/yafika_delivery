/// Mozambique has a single time zone (CAT, UTC+2) and no daylight saving, so a
/// fixed offset is exact. The API always sends UTC instants.
const Duration maputoOffset = Duration(hours: 2);

DateTime toMaputo(DateTime instant) => instant.toUtc().add(maputoOffset);

String _two(int v) => v.toString().padLeft(2, '0');

/// "14:05"
String formatTime(DateTime instant) {
  final t = toMaputo(instant);
  return '${_two(t.hour)}:${_two(t.minute)}';
}

/// "15/12/2026 14:05"
String formatDateTime(DateTime instant) {
  final t = toMaputo(instant);
  return '${_two(t.day)}/${_two(t.month)}/${t.year} ${_two(t.hour)}:${_two(t.minute)}';
}
