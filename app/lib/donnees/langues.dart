/// Langues proposées à la création d'un projet (codes stockés dans la base).
class Langue {
  const Langue(this.code, this.nom);
  final String code;
  final String nom;
}

const List<Langue> languesDisponibles = [
  Langue('fr', 'Français'),
  Langue('en', 'Anglais'),
  Langue('sw', 'Swahili'),
];

/// Nom lisible d'un code de langue ; le code lui-même s'il est inconnu.
String nomLangue(String? code) {
  if (code == null || code.isEmpty) return '';
  for (final l in languesDisponibles) {
    if (l.code == code) return l.nom;
  }
  return code;
}
