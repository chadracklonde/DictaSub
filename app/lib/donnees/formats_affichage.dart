/// Durée au format `hh:mm:ss` (comme dans les maquettes : 01:24:10).
String formaterDuree(int ms) {
  final total = (ms < 0 ? 0 : ms) ~/ 1000;
  String d(int n) => n.toString().padLeft(2, '0');
  return '${d(total ~/ 3600)}:${d((total % 3600) ~/ 60)}:${d(total % 60)}';
}

/// Taille lisible en français (virgule décimale) : `1,2 Go`, `850 Mo`.
String formaterTaille(int octets) {
  String un(double v) {
    final s = v.toStringAsFixed(1).replaceAll('.', ',');
    return s.endsWith(',0') ? s.substring(0, s.length - 2) : s;
  }

  if (octets >= 1024 * 1024 * 1024) {
    return '${un(octets / (1024 * 1024 * 1024))} Go';
  }
  if (octets >= 1024 * 1024) return '${un(octets / (1024 * 1024))} Mo';
  if (octets >= 1024) return '${un(octets / 1024)} Ko';
  return '$octets octets';
}

/// Nombre avec espace fine insécable entre les milliers : `1 234 567`.
String formaterNombre(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
    b.write(s[i]);
  }
  return b.toString();
}

/// « 1 sous-titre », « 128 sous-titres ».
String libelleSousTitres(int n) => n == 1 ? '1 sous-titre' : '$n sous-titres';
