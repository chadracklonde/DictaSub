import 'package:modele/modele.dart';

import 'document.dart';
import 'entree_historique.dart';
import 'proposition.dart';

/// Issue d'une opération d'édition. Aucune opération ne modifie le document
/// reçu : elle renvoie toujours l'un de ces trois cas.
///
/// ```dart
/// switch (document.ajusterBornes('a', finMs: 5000)) {
///   case Succes(:final document, :final entree): ...
///   case Conflit conflit: ... conflit.resoudre(Resolution.remplacer) ...
///   case Invalide(:final motif): ...
/// }
/// ```
sealed class Resultat {
  const Resultat();
}

/// L'opération est appliquée : nouveau document et entrée d'historique.
/// Pour l'enregistrer dans l'historique, passer par `Edition.appliquer`.
class Succes extends Resultat {
  const Succes(this.document, this.entree);

  final Document document;
  final EntreeHistorique entree;
}

/// Comment lever un [Conflit].
enum Resolution {
  /// Supprime les sous-titres en conflit et applique l'opération telle quelle.
  /// Possible dans tous les cas.
  remplacer,

  /// Raccourcit les sous-titres voisins (leur fin ou leur début) pour libérer
  /// la place. Impossible si un voisin serait entièrement recouvert, coupé en
  /// deux ou réduit à rien : le conflit est alors renvoyé (avec ces voisins dans
  /// `irreductibles`), rien n'est appliqué.
  ajusterVoisins,

  /// Raccourcit le sous-titre modifié ou inséré pour qu'il tienne dans la place
  /// libre. Seulement quand l'opération touche un seul sous-titre ; impossible
  /// s'il serait vidé ou devrait enjamber un voisin.
  ajusterElement,
}

/// L'opération créerait un chevauchement. Rien n'est appliqué : l'appelant
/// choisit une [Resolution] via [resoudre], ou abandonne en ignorant ce
/// résultat (le document de départ n'a pas changé).
class Conflit extends Resultat {
  Conflit(this.document, this.concernes, this.description, Proposition proposition,
      {this.irreductibles = const []})
      : _proposition = proposition;

  /// Le document de départ, inchangé.
  final Document document;

  /// Les sous-titres existants qui seraient chevauchés, triés par début.
  final List<SousTitre> concernes;

  /// Après une résolution par ajustement qui n'a pas pu aboutir : les sous-titres
  /// de [concernes] qui ne peuvent pas être ajustés (recouverts en entier,
  /// coupés en deux). Vide pour un conflit tout juste produit par une opération.
  final List<SousTitre> irreductibles;

  /// Ce que l'opération voulait faire, en français.
  final String description;

  final Proposition _proposition;

  /// Les résolutions applicables à ce conflit.
  List<Resolution> get resolutionsPossibles => [
        Resolution.remplacer,
        Resolution.ajusterVoisins,
        if (_proposition.modifies.length == 1) Resolution.ajusterElement,
      ];

  /// Applique [resolution]. Renvoie un [Succes], ou un nouveau [Conflit]
  /// (même [concernes], avec les [irreductibles]) si cette résolution ne suffit pas,
  /// ou un [Invalide] si elle ne s'applique pas à cette opération.
  Resultat resoudre(Resolution resolution) => resoudreConflit(this, _proposition, resolution);
}

/// Pourquoi une opération est refusée.
enum MotifInvalide {
  /// Aucun sous-titre n'a cet identifiant.
  idInconnu,

  /// Un sous-titre avec cet identifiant existe déjà.
  idDejaPresent,

  /// Un temps deviendrait négatif.
  tempsNegatif,

  /// La fin serait avant le début.
  finAvantDebut,

  /// Index ou plage d'index hors de la liste.
  indexHorsLimites,

  /// Aucun sous-titre dans la plage choisie.
  selectionVide,

  /// L'opération ne changerait rien.
  sansEffet,

  /// Les sous-titres modifiés se chevaucheraient entre eux.
  chevauchementInterne,

  /// La résolution demandée ne s'applique pas à cette opération.
  resolutionInapplicable,
}

/// La demande est incorrecte ; rien n'est appliqué.
class Invalide extends Resultat {
  const Invalide(this.motif, this.message);

  final MotifInvalide motif;
  final String message;

  @override
  String toString() => 'Invalide($motif : $message)';
}
