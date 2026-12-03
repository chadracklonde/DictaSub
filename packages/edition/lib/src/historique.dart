import 'document.dart';
import 'entree_historique.dart';

/// Pile d'historique immuable, bornée : au-delà de [limite] entrées, les plus
/// anciennes sont oubliées. Toute nouvelle opération vide la pile de rétablissement.
class Historique {
  Historique({
    this.limite = 100,
    List<EntreeHistorique> passe = const [],
    List<EntreeHistorique> futur = const [],
  })  : assert(limite >= 1),
        passe = List.unmodifiable(
            passe.length > limite ? passe.sublist(passe.length - limite) : passe),
        futur = List.unmodifiable(futur);

  /// Nombre maximal d'entrées annulables.
  final int limite;

  /// Entrées annulables ; la dernière est la plus récente.
  final List<EntreeHistorique> passe;

  /// Entrées rétablissables ; la dernière est la prochaine à rétablir.
  final List<EntreeHistorique> futur;

  bool get peutAnnuler => passe.isNotEmpty;
  bool get peutRetablir => futur.isNotEmpty;

  /// Enregistre une opération réussie ; vide les rétablissements.
  Historique enregistrer(EntreeHistorique entree) =>
      Historique(limite: limite, passe: [...passe, entree]);

  /// Annule la dernière entrée sur [document]. `null` s'il n'y a rien à annuler.
  ({Document document, Historique historique, EntreeHistorique entree})? annuler(
      Document document) {
    if (passe.isEmpty) return null;
    final entree = passe.last;
    return (
      document: document.annulerEntree(entree),
      historique: Historique(
        limite: limite,
        passe: passe.sublist(0, passe.length - 1),
        futur: [...futur, entree],
      ),
      entree: entree,
    );
  }

  /// Rétablit la dernière entrée annulée. `null` s'il n'y a rien à rétablir.
  ({Document document, Historique historique, EntreeHistorique entree})? retablir(
      Document document) {
    if (futur.isEmpty) return null;
    final entree = futur.last;
    return (
      document: document.appliquerEntree(entree),
      historique: Historique(
        limite: limite,
        passe: [...passe, entree],
        futur: futur.sublist(0, futur.length - 1),
      ),
      entree: entree,
    );
  }
}
