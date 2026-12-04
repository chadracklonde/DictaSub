/// Boucle de segment et écoute d'un passage avec pause automatique (EF18),
/// vitesses de lecture (EF19). Logique pure.
library;

/// Ce que doit faire la lecture à la position courante.
enum ActionBoucle { aucune, revenirAuDebut, mettreEnPause }

/// Décide de l'action à la position [positionMs] pour le passage
/// `[debutMs, finMs]`.
///
/// * Boucle active : au bout du passage, retour au début.
/// * Écoute du passage seule : au bout du passage, pause automatique.
/// * Sinon (lecture libre) : rien.
ActionBoucle actionBoucle({
  required int positionMs,
  required int debutMs,
  required int finMs,
  required bool boucle,
  required bool ecoutePassage,
}) {
  if (finMs <= debutMs) return ActionBoucle.aucune;
  if (!boucle && !ecoutePassage) return ActionBoucle.aucune;
  if (positionMs < finMs) return ActionBoucle.aucune;
  return boucle ? ActionBoucle.revenirAuDebut : ActionBoucle.mettreEnPause;
}

/// Vitesses proposées, dans l'ordre du cycle (comme la maquette).
const List<double> vitessesLecture = [0.5, 0.75, 1.0, 1.25];

/// Indice de la vitesse normale (1×) dans [vitessesLecture].
const int indiceVitesseNormale = 2;

/// Vitesse suivante, en cycle.
int vitesseSuivante(int indice) => (indice + 1) % vitessesLecture.length;

/// Libellé d'une vitesse : `0,5×`, `0,75×`, `1×`, `1,25×`.
String libelleVitesse(double vitesse) {
  final texte = vitesse == vitesse.roundToDouble()
      ? vitesse.round().toString()
      : vitesse.toString().replaceAll('.', ',');
  return '$texte×';
}
