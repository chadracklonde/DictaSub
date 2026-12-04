/// Formate des millisecondes en `mm:ss,d` (dixièmes), comme dans la maquette.
String formaterTemps(int ms) {
  final total = ms < 0 ? 0 : ms;
  final dixiemes = (total ~/ 100) % 10;
  final secondes = (total ~/ 1000) % 60;
  final minutes = total ~/ 60000;
  String d(int n) => n.toString().padLeft(2, '0');
  return '${d(minutes)}:${d(secondes)},$dixiemes';
}

/// `mm:ss,d → mm:ss,d`.
String formaterPassage(int debutMs, int finMs) =>
    '${formaterTemps(debutMs)} → ${formaterTemps(finMs)}';
