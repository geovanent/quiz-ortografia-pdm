/// Tempo que falta até [until], em texto curto: "1 h 5 min", "12 min", "40 s".
String formatWait(DateTime until) {
  final seconds = (until.difference(DateTime.now()).inMilliseconds / 1000)
      .ceil();
  if (seconds < 60) return '${seconds < 1 ? 1 : seconds} s';
  return formatMinutes((seconds / 60).ceil());
}

/// Uma duração em minutos, em texto curto: "15 min", "2 h", "1 h 30 min".
String formatMinutes(int minutes) {
  if (minutes < 60) return '$minutes min';
  final rest = minutes % 60;
  return rest == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60} h $rest min';
}

/// Uma data no formato brasileiro: "05/11/2026".
String formatDay(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  final local = date.toLocal();
  return '${two(local.day)}/${two(local.month)}/${local.year}';
}
