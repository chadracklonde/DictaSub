/// Limites de lisibilité d'un sous-titre. Les valeurs par défaut sont celles
/// du cahier des charges : 2 lignes, 42 caractères par ligne, 17 caractères
/// par seconde. Toutes sont réglables.
class ConfigurationLisibilite {
  const ConfigurationLisibilite({
    this.maxLignes = 2,
    this.maxCaracteresParLigne = 42,
    this.maxCaracteresParSeconde = 17,
  })  : assert(maxLignes >= 1),
        assert(maxCaracteresParLigne >= 1),
        assert(maxCaracteresParSeconde > 0);

  /// Nombre maximal de lignes d'un sous-titre.
  final int maxLignes;

  /// Nombre maximal de caractères (graphèmes) par ligne.
  final int maxCaracteresParLigne;

  /// Vitesse de lecture maximale, en caractères (graphèmes) par seconde.
  final double maxCaracteresParSeconde;

  /// Nombre maximal de caractères d'un sous-titre, tous les emplacements de
  /// lignes remplis (sans compter les espaces perdus aux retours à la ligne).
  int get capaciteMaxCaracteres => maxLignes * maxCaracteresParLigne;

  ConfigurationLisibilite copieAvec({
    int? maxLignes,
    int? maxCaracteresParLigne,
    double? maxCaracteresParSeconde,
  }) =>
      ConfigurationLisibilite(
        maxLignes: maxLignes ?? this.maxLignes,
        maxCaracteresParLigne:
            maxCaracteresParLigne ?? this.maxCaracteresParLigne,
        maxCaracteresParSeconde:
            maxCaracteresParSeconde ?? this.maxCaracteresParSeconde,
      );

  @override
  bool operator ==(Object other) =>
      other is ConfigurationLisibilite &&
      other.maxLignes == maxLignes &&
      other.maxCaracteresParLigne == maxCaracteresParLigne &&
      other.maxCaracteresParSeconde == maxCaracteresParSeconde;

  @override
  int get hashCode =>
      Object.hash(maxLignes, maxCaracteresParLigne, maxCaracteresParSeconde);

  @override
  String toString() => 'ConfigurationLisibilite($maxLignes lignes, '
      '$maxCaracteresParLigne car./ligne, $maxCaracteresParSeconde car./s)';
}
