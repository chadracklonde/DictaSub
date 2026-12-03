import 'document.dart';
import 'historique.dart';
import 'resultat.dart';

/// Un document avec son historique : l'état complet d'une session d'édition.
/// Immuable ; chaque méthode renvoie un nouvel état.
class Edition {
  Edition(this.document, {Historique? historique})
      : historique = historique ?? Historique();

  Edition.vide({int limiteHistorique = 100})
      : document = Document.vide(),
        historique = Historique(limite: limiteHistorique);

  final Document document;
  final Historique historique;

  bool get peutAnnuler => historique.peutAnnuler;
  bool get peutRetablir => historique.peutRetablir;

  /// Valide un [Succes] : le document change et l'entrée est empilée.
  /// Lève [StateError] si le résultat ne part pas du document courant.
  Edition appliquer(Succes succes) => Edition(
        document.appliquerEntree(succes.entree),
        historique: historique.enregistrer(succes.entree),
      );

  /// Annule la dernière action. `null` s'il n'y en a pas.
  Edition? annuler() {
    final r = historique.annuler(document);
    return r == null ? null : Edition(r.document, historique: r.historique);
  }

  /// Rétablit la dernière action annulée. `null` s'il n'y en a pas.
  Edition? retablir() {
    final r = historique.retablir(document);
    return r == null ? null : Edition(r.document, historique: r.historique);
  }
}
