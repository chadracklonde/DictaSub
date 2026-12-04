/// Choix de la fenêtre de temps affichée par la forme d'onde. Logique pure.
library;

/// Début de la fenêtre de [fenetreMs] à afficher.
///
/// La fenêtre [courante] est gardée tant que la position de lecture et le
/// début du passage y restent visibles : l'onde ne saute pas à chaque
/// image. Sinon, la nouvelle fenêtre place la référence (début du passage, à
/// défaut la position) au tiers environ de la largeur, alignée sur la seconde.
int debutFenetreOnde({
  required int? courante,
  required int fenetreMs,
  required int positionMs,
  int? passageDebutMs,
}) {
  bool visible(int c, int t) => t >= c && t < c + fenetreMs;
  if (courante != null &&
      visible(courante, positionMs) &&
      (passageDebutMs == null || visible(courante, passageDebutMs))) {
    return courante;
  }
  final reference = passageDebutMs ?? positionMs;
  final debut = reference - (fenetreMs * 0.3).round();
  if (debut <= 0) return 0;
  return debut ~/ 1000 * 1000;
}
