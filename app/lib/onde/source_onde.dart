/// Source des pics de la forme d'onde (EF20).
///
/// Règle de mémoire : les vidéos dépassent souvent une heure, donc une
/// implémentation ne doit jamais garder l'audio entier. Elle répond à une
/// fenêtre de temps à la fois, en lisant et en décodant l'audio par blocs
/// (puis, idéalement, en gardant sur disque un fichier de pics réduits pour ne
/// décoder qu'une fois).
abstract class SourceOnde {
  /// Pics d'amplitude de la fenêtre `[debutMs, finMs[`, découpée en [nombre]
  /// intervalles égaux. Chaque valeur est entre 0 (silence) et 1 (maximum).
  ///
  /// Hors de la durée du média, les intervalles valent 0. Lève
  /// [ArgumentError] si la fenêtre est vide ou si [nombre] n'est pas positif.
  Future<List<double>> pics({
    required int debutMs,
    required int finMs,
    required int nombre,
  });
}

/// Vérifie les arguments communs à toutes les sources.
void verifierFenetre(int debutMs, int finMs, int nombre) {
  if (finMs <= debutMs) {
    throw ArgumentError('Fenêtre vide : $debutMs → $finMs');
  }
  if (nombre <= 0) throw ArgumentError.value(nombre, 'nombre');
}
