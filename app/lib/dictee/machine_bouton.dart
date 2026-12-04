/// Les deux modes du bouton Dicter.
enum ModeDictee {
  /// Appui = début, relâchement = fin.
  maintenir,

  /// Un appui démarre, un second appui arrête.
  basculer,
}

/// Pourquoi l'enregistrement s'arrête.
enum RaisonArret {
  relachement,
  secondAppui,
  appuiAnnule,
  perteFocus,
  appelEntrant,
  permissionRetiree,
  peripheriqueRetire,
  erreur,
}

enum EtatMachine {
  inactif,
  enregistrement,

  /// Arrêt demandé, sauvegarde en cours : les appuis sont ignorés.
  arret,
}

enum ActionBouton { aucune, demarrer, arreter }

/// Machine à états du bouton Dicter, en Dart pur.
///
/// Elle ne fait aucune entrée-sortie : elle reçoit les événements du doigt ou
/// du système et répond par l'action à exécuter (démarrer ou arrêter
/// l'enregistrement). Tout arrêt, quelle qu'en soit la cause, est un arrêt
/// propre : l'appelant sauvegarde l'audio déjà capté.
class MachineBoutonDicter {
  MachineBoutonDicter({
    ModeDictee mode = ModeDictee.maintenir,
    this.antiRebond = const Duration(milliseconds: 400),
    Duration Function()? horloge,
  }) : _mode = mode, // ignore: prefer_initializing_formals
       _horloge = horloge ?? _horlogeSysteme;

  /// En mode « appuyer puis réappuyer », un second appui reçu moins de ce
  /// délai après le début est pris pour un double appui involontaire et
  /// ignoré.
  final Duration antiRebond;
  final Duration Function() _horloge;

  ModeDictee _mode;
  EtatMachine _etat = EtatMachine.inactif;
  Duration _debut = Duration.zero;
  RaisonArret? _derniereRaison;
  Duration? _dureeAppui;
  bool _bascule = false;

  static final Stopwatch _chrono = Stopwatch()..start();
  static Duration _horlogeSysteme() => _chrono.elapsed;

  ModeDictee get mode => _mode;
  EtatMachine get etat => _etat;
  bool get enregistre => _etat == EtatMachine.enregistrement;

  /// Cause du dernier arrêt demandé.
  RaisonArret? get derniereRaison => _derniereRaison;

  /// Durée entre le début de l'enregistrement et la demande d'arrêt.
  Duration? get dureeAppui => _dureeAppui;

  /// Change de mode. Refusé (retourne faux) pendant un enregistrement.
  bool changerMode(ModeDictee mode) {
    if (_etat != EtatMachine.inactif) return false;
    _mode = mode;
    return true;
  }

  /// Le doigt se pose sur le bouton.
  ActionBouton appuiDebut() {
    switch (_etat) {
      case EtatMachine.arret:
        return ActionBouton.aucune;
      case EtatMachine.inactif:
        _demarrer(basculeAccessible: false);
        return ActionBouton.demarrer;
      case EtatMachine.enregistrement:
        if (_mode == ModeDictee.maintenir && !_bascule) {
          // Deuxième doigt ou appui répété pendant le maintien : ignoré.
          return ActionBouton.aucune;
        }
        if (_horloge() - _debut < antiRebond) {
          return ActionBouton.aucune; // double appui
        }
        return _arreter(RaisonArret.secondAppui);
    }
  }

  /// Le doigt quitte le bouton.
  ActionBouton appuiFin() {
    if (_etat != EtatMachine.enregistrement) return ActionBouton.aucune;
    if (_mode == ModeDictee.maintenir && !_bascule) {
      return _arreter(RaisonArret.relachement);
    }
    return ActionBouton.aucune;
  }

  /// Le geste est annulé par le système (le doigt glisse hors du bouton,
  /// un autre élément prend le geste). En mode maintien, l'audio capté est
  /// conservé ; en mode bascule, le geste annulé ne change rien.
  ActionBouton appuiAnnule() {
    if (_etat != EtatMachine.enregistrement) return ActionBouton.aucune;
    if (_mode == ModeDictee.maintenir && !_bascule) {
      return _arreter(RaisonArret.appuiAnnule);
    }
    return ActionBouton.aucune;
  }

  /// Activation sans geste continu (lecteur d'écran, clavier) : fonctionne
  /// toujours comme « appuyer puis réappuyer », quel que soit le mode.
  ActionBouton activationAccessible() {
    switch (_etat) {
      case EtatMachine.arret:
        return ActionBouton.aucune;
      case EtatMachine.inactif:
        _demarrer(basculeAccessible: true);
        return ActionBouton.demarrer;
      case EtatMachine.enregistrement:
        return _arreter(RaisonArret.secondAppui);
    }
  }

  /// Perte de focus (appli en arrière-plan, fenêtre masquée).
  ActionBouton perteFocus() => interruption(RaisonArret.perteFocus);

  /// Arrêt imposé de l'extérieur : appel entrant, permission retirée,
  /// micro débranché, erreur de capture. Ignoré si rien n'enregistre.
  ActionBouton interruption(RaisonArret raison) {
    if (_etat != EtatMachine.enregistrement) return ActionBouton.aucune;
    return _arreter(raison);
  }

  /// L'appelant a fini de sauvegarder (ou a échoué à démarrer) : retour à
  /// l'état inactif.
  void arretTermine() {
    _etat = EtatMachine.inactif;
    _bascule = false;
  }

  void _demarrer({required bool basculeAccessible}) {
    _etat = EtatMachine.enregistrement;
    _debut = _horloge();
    _bascule = basculeAccessible;
    _derniereRaison = null;
    _dureeAppui = null;
  }

  ActionBouton _arreter(RaisonArret raison) {
    _etat = EtatMachine.arret;
    _derniereRaison = raison;
    _dureeAppui = _horloge() - _debut;
    return ActionBouton.arreter;
  }
}
