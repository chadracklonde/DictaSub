part of '../horodatage.dart';

/// Contexte figé au moment de la décision : sous-titres existants et passages
/// sans sous-titre. Interne.
class _Contexte {
  const _Contexte(this.existants, this.passagesSansSousTitre);

  final List<SegmentExistant> existants;
  final List<Bornes> passagesSansSousTitre;

  /// Jamais de pose silencieuse sur un sous-titre existant.
  DecisionDictee evaluerChevauchement(Bornes bornes) {
    final conflits =
        existants.where((e) => e.bornes.chevauche(bornes)).toList();
    if (conflits.isEmpty) {
      return BornesProposees._(bornes, const [], passagesSansSousTitre);
    }
    final libres = _soustraire(bornes, conflits.map((c) => c.bornes));
    return ChevauchementDetecte._(
      bornes,
      List.unmodifiable(conflits),
      libres.length == 1 ? libres.single : null,
      this,
    );
  }
}

/// Résultat explicite du calcul des bornes. L'appelant décide ; rien n'est
/// appliqué tant qu'il n'a pas obtenu un [BornesProposees] (ou
/// [BornesRedictee]) et appelé [SuiviSegment.valider].
sealed class DecisionDictee {
  const DecisionDictee();
}

/// Bornes prêtes à être posées, sans condition.
final class BornesProposees extends DecisionDictee {
  const BornesProposees._(
      this.bornes, this.idsARemplacer, this.passagesSansSousTitre);

  final Bornes bornes;

  /// Sous-titres existants que l'appelant doit supprimer (choix « remplacer »).
  /// Vide hors de ce cas.
  final List<String> idsARemplacer;

  /// Passages encore sans sous-titre au moment de la décision (information,
  /// par exemple après un saut en avant).
  final List<Bornes> passagesSansSousTitre;

  @override
  String toString() => 'BornesProposees($bornes, remplace=$idsARemplacer)';
}

/// Le début a été étendu par un retour en arrière avant le début du segment :
/// confirmation requise.
final class ConfirmationRequise extends DecisionDictee {
  const ConfirmationRequise._(
      this.bornesEtendues, this.bornesSansExtension, this._contexte);

  /// Bornes avec le début étendu au passage réécouté.
  final Bornes bornesEtendues;

  /// Bornes sans l'extension ; `null` si elles seraient vides (aucune écoute
  /// après le début du segment).
  final Bornes? bornesSansExtension;

  final _Contexte _contexte;

  /// Accepte l'extension. Peut encore donner un [ChevauchementDetecte].
  DecisionDictee etendre() => _contexte.evaluerChevauchement(bornesEtendues);

  /// Refuse l'extension. Lève [StateError] si [bornesSansExtension] est nul.
  DecisionDictee garder() {
    final b = bornesSansExtension;
    if (b == null) {
      throw StateError('Pas de bornes sans extension : étendre ou annuler.');
    }
    return _contexte.evaluerChevauchement(b);
  }

  Annulation annuler() => const Annulation();

  @override
  String toString() =>
      'ConfirmationRequise(etendues=$bornesEtendues, sans=$bornesSansExtension)';
}

/// Les bornes proposées recouvrent un ou plusieurs sous-titres existants.
/// L'appelant choisit : [remplacer], [ajuster] (si [ajustementPossible]) ou
/// [annuler].
final class ChevauchementDetecte extends DecisionDictee {
  const ChevauchementDetecte._(
      this.bornes, this.conflits, this.bornesAjustees, this._contexte);

  final Bornes bornes;
  final List<SegmentExistant> conflits;

  /// Bornes réduites à la partie libre ; `null` si impossible (partie libre
  /// vide ou coupée en deux morceaux).
  final Bornes? bornesAjustees;

  final _Contexte _contexte;

  bool get ajustementPossible => bornesAjustees != null;

  /// Pose les bornes telles quelles et demande de supprimer les conflits.
  BornesProposees remplacer() => BornesProposees._(
      bornes,
      List.unmodifiable(conflits.map((c) => c.id)),
      _contexte.passagesSansSousTitre);

  /// Réduit les bornes à la partie libre. Lève [StateError] si impossible.
  BornesProposees ajuster() {
    final b = bornesAjustees;
    if (b == null) {
      throw StateError('Ajustement impossible : remplacer ou annuler.');
    }
    return BornesProposees._(b, const [], _contexte.passagesSansSousTitre);
  }

  Annulation annuler() => const Annulation();

  @override
  String toString() =>
      'ChevauchementDetecte($bornes, conflits=${conflits.map((c) => c.id).toList()})';
}

/// Aucune nouvelle écoute depuis le dernier sous-titre : l'application doit
/// demander quel passage viser.
final class ChoixPassageRequis extends DecisionDictee {
  const ChoixPassageRequis._(
      this.positionMs, this.dernierSousTitre, this._contexte);

  final int positionMs;

  /// Dernier sous-titre posé (candidat naturel pour une redictée), s'il existe.
  final SegmentExistant? dernierSousTitre;

  final _Contexte _contexte;

  /// Passage choisi par l'utilisateur : bornes manuelles, qui priment.
  /// Le chevauchement reste vérifié.
  DecisionDictee choisir(Bornes bornes) =>
      _contexte.evaluerChevauchement(bornes);

  Annulation annuler() => const Annulation();

  @override
  String toString() => 'ChoixPassageRequis(position=$positionMs)';
}

/// Redictée : le texte change, les bornes de l'existant restent.
final class BornesRedictee extends DecisionDictee {
  const BornesRedictee._(this.id, this.bornes);

  final String id;
  final Bornes bornes;

  @override
  String toString() => 'BornesRedictee($id, $bornes)';
}

/// L'appelant ou l'utilisateur renonce : rien n'est posé.
final class Annulation extends DecisionDictee {
  const Annulation();

  @override
  String toString() => 'Annulation()';
}
