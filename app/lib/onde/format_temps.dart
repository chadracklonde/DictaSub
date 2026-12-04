/// Temps affiché au dixième de seconde : `mm:ss,d`, ou `h:mm:ss,d` à partir
/// d'une heure. Arrondi au dixième le plus proche, retenue comprise
/// (59 960 ms donne `01:00,0`).
String formaterTemps(int ms) {
  final dixiemes = ((ms < 0 ? 0 : ms) / 100).round();
  final total = dixiemes ~/ 10;
  final d = dixiemes % 10;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  String deux(int n) => n.toString().padLeft(2, '0');
  final base = '${deux(m)}:${deux(s)},$d';
  return h > 0 ? '$h:$base' : base;
}

/// Durée sans dixième : `mm:ss`, ou `h:mm:ss`.
String formaterDuree(int ms) {
  final total = (ms < 0 ? 0 : ms) ~/ 1000;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  String deux(int n) => n.toString().padLeft(2, '0');
  final base = '${deux(m)}:${deux(s)}';
  return h > 0 ? '$h:$base' : base;
}

/// `début → fin`, au dixième.
String formaterPlage(int debutMs, int finMs) =>
    '${formaterTemps(debutMs)} → ${formaterTemps(finMs)}';
