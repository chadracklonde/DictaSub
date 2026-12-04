/// Formate [ms] en `h:mm:ss` (ou `mm:ss` en dessous d'une heure).
String formaterPosition(int ms) {
  final total = (ms < 0 ? 0 : ms) ~/ 1000;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  String d(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${d(m)}:${d(s)}' : '${d(m)}:${d(s)}';
}
