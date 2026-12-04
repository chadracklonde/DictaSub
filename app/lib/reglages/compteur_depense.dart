/// Mesure de la dépense en ligne cumulée. L'implémentation réelle (lecture de
/// l'usage du compte du service, ou cumul local) est fournie par l'appelant :
/// ici aucun tarif n'est supposé.
abstract interface class CompteurDepense {
  /// Unité affichée (par exemple « € » ou « crédits »).
  String get unite;

  /// Dépense cumulée sur la période du plafond. Peut lever une exception si la
  /// mesure est impossible : le garde-fou refuse alors l'envoi en ligne.
  Future<double> depenseCourante();
}

/// Résultat du garde-fou de dépense.
enum EtatPlafond {
  /// Aucun plafond fixé.
  aucun,

  /// Dépense sous le plafond.
  sousLePlafond,

  /// Dépense supérieure ou égale au plafond : envoi en ligne bloqué.
  atteint,

  /// Plafond fixé mais dépense illisible : envoi en ligne bloqué par prudence.
  illisible,
}

/// Évalue la dépense face au plafond (fonction pure, testable).
EtatPlafond evaluerPlafond({double? plafond, double? depense}) {
  if (plafond == null) return EtatPlafond.aucun;
  if (depense == null || depense.isNaN) return EtatPlafond.illisible;
  return depense >= plafond ? EtatPlafond.atteint : EtatPlafond.sousLePlafond;
}
