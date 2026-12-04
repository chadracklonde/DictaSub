import 'package:modele/modele.dart';

/// Nature d'une opération d'édition.
enum TypeOperation {
  ajusterBornes,
  decaler,
  corrigerTexte,
  redicter,
  supprimer,
  inserer,
}

/// Trace d'une opération, sous forme de différence : seuls les sous-titres
/// touchés sont gardés. Une valeur `null` signifie « absent du document ».
///
/// Annuler une entrée remet [avant] ; la rétablir remet [apres].
class EntreeHistorique {
  EntreeHistorique({
    required this.type,
    required this.description,
    required Map<String, SousTitre?> avant,
    required Map<String, SousTitre?> apres,
  })  : avant = Map.unmodifiable(avant),
        apres = Map.unmodifiable(apres);

  final TypeOperation type;

  /// Texte lisible, en français, pour afficher « Annuler : … ».
  final String description;

  /// État des sous-titres touchés avant l'opération.
  final Map<String, SousTitre?> avant;

  /// État des sous-titres touchés après l'opération.
  final Map<String, SousTitre?> apres;

  /// Identifiants des sous-titres touchés.
  Iterable<String> get ids => apres.keys;

  @override
  String toString() => 'EntreeHistorique($type, $description, ${apres.length} touché(s))';
}
