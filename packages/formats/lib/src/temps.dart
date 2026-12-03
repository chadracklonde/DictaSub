/// Formate des millisecondes en `HH:MM:SS<sep>mmm` (sep = `,` SRT, `.` VTT).
String formaterTemps(int ms, String separateur) {
  final v = ms < 0 ? 0 : ms;
  final h = v ~/ 3600000;
  final m = (v ~/ 60000) % 60;
  final s = (v ~/ 1000) % 60;
  final milli = v % 1000;
  String d2(int n) => n.toString().padLeft(2, '0');
  return '${d2(h)}:${d2(m)}:${d2(s)}$separateur${milli.toString().padLeft(3, '0')}';
}

/// Normalise un texte multi-lignes : fins de ligne en `\n`, lignes vides
/// (qui terminent un sous-titre dans SRT et VTT) supprimées, espaces de
/// bord retirés sur chaque ligne.
String texteSansLigneVide(String texte) {
  final lignes = texte
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty);
  return lignes.join('\n');
}
