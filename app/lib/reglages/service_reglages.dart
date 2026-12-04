// ignore_for_file: prefer_initializing_formals
import 'package:flutter/foundation.dart';

import 'coffre_cle.dart';
import 'compteur_depense.dart';
import 'depot_preferences.dart';
import 'preferences.dart';

/// Issue de l'enregistrement d'une clé. Ne contient jamais la clé.
enum ResultatCle { enregistree, vide, caracteresInvalides, echecStockage }

/// Pourquoi l'envoi de l'audio en ligne est refusé.
enum MotifRefusEnLigne {
  localImpose,
  pasDeCle,
  plafondAtteint,
  depenseIllisible,
}

/// Décision du garde-fou avant tout envoi d'audio en ligne.
class DecisionEnLigne {
  const DecisionEnLigne.autorisee() : autorise = true, motif = null;
  const DecisionEnLigne.refusee(MotifRefusEnLigne this.motif)
    : autorise = false;

  final bool autorise;
  final MotifRefusEnLigne? motif;
}

/// Réglages de l'application : préférences non secrètes, clé d'accès (coffre
/// sécurisé) et garde-fou de dépense. Les écrans et le moteur de transcription
/// passent par ce service.
///
/// La clé n'est jamais journalisée, jamais copiée dans les préférences, et
/// aucun message d'erreur ne la contient.
class ServiceReglages extends ChangeNotifier {
  ServiceReglages({
    required DepotPreferences depot,
    required CoffreCle coffre,
    CompteurDepense? compteur,
  }) : _depot = depot,
       _coffre = coffre,
       _compteur = compteur;

  final DepotPreferences _depot;
  final CoffreCle _coffre;
  final CompteurDepense? _compteur;

  PreferencesDictaSub _preferences = const PreferencesDictaSub();
  bool _aCle = false;
  bool _charge = false;
  double? _depense;
  bool _depenseLisible = true;

  PreferencesDictaSub get preferences => _preferences;
  bool get charge => _charge;

  /// Vrai si une clé est enregistrée (la clé elle-même n'est pas exposée ici).
  bool get aCle => _aCle;

  /// Unité de la dépense (vide si aucun compteur n'est branché).
  String get unite => _compteur?.unite ?? '';
  bool get compteurBranche => _compteur != null;

  /// Dernière dépense mesurée, `null` si inconnue.
  double? get depense => _depense;

  EtatPlafond get etatPlafond {
    if (_compteur == null && _preferences.plafondDepense != null) {
      return EtatPlafond.illisible;
    }
    return evaluerPlafond(
      plafond: _preferences.plafondDepense,
      depense: _depenseLisible ? _depense : null,
    );
  }

  /// Charge les préférences, la présence de la clé et la dépense.
  Future<void> charger() async {
    _preferences = await _depot.lire();
    _aCle = _nonVide(await _coffre.lire());
    _charge = true;
    notifyListeners();
    await rafraichirDepense();
  }

  /// Applique et enregistre de nouvelles préférences.
  Future<void> modifier(PreferencesDictaSub nouvelles) async {
    _preferences = nouvelles;
    notifyListeners();
    await _depot.ecrire(nouvelles);
    await rafraichirDepense();
  }

  /// Relit la dépense auprès du compteur (sans effet si aucun compteur).
  Future<void> rafraichirDepense() async {
    final c = _compteur;
    if (c == null) return;
    try {
      _depense = await c.depenseCourante();
      _depenseLisible = true;
    } catch (_) {
      _depense = null;
      _depenseLisible = false;
    }
    notifyListeners();
  }

  /// Enregistre la clé dans le stockage sécurisé. Les espaces autour sont
  /// retirés ; une clé vide ou contenant des espaces ou caractères de contrôle
  /// est refusée.
  Future<ResultatCle> enregistrerCle(String saisie) async {
    final cle = saisie.trim();
    if (cle.isEmpty) return ResultatCle.vide;
    if (cle.length > 512 ||
        cle.runes.any((r) => r <= 0x20 || r == 0x7f || r >= 0x80)) {
      return ResultatCle.caracteresInvalides;
    }
    try {
      await _coffre.ecrire(cle);
    } catch (_) {
      // Pas de détail de l'exception : elle pourrait citer la valeur.
      return ResultatCle.echecStockage;
    }
    _aCle = true;
    notifyListeners();
    return ResultatCle.enregistree;
  }

  /// Efface la clé du stockage sécurisé. Renvoie faux si l'effacement échoue.
  Future<bool> effacerCle() async {
    try {
      await _coffre.effacer();
    } catch (_) {
      return false;
    }
    _aCle = false;
    notifyListeners();
    return true;
  }

  /// Clé destinée au moteur de transcription en ligne, ou `null`. À ne jamais
  /// afficher, journaliser ni écrire dans un fichier.
  Future<String?> cleAcces() async {
    final cle = await _coffre.lire();
    return _nonVide(cle) ? cle : null;
  }

  /// Garde-fou à interroger avant chaque envoi d'audio en ligne : mode local
  /// imposé, clé absente, plafond atteint ou dépense illisible refusent.
  Future<DecisionEnLigne> peutEnvoyerEnLigne() async {
    if (_preferences.moteur == MoteurTranscription.localImpose) {
      return const DecisionEnLigne.refusee(MotifRefusEnLigne.localImpose);
    }
    if (!_aCle) {
      return const DecisionEnLigne.refusee(MotifRefusEnLigne.pasDeCle);
    }
    await rafraichirDepense();
    switch (etatPlafond) {
      case EtatPlafond.atteint:
        return const DecisionEnLigne.refusee(MotifRefusEnLigne.plafondAtteint);
      case EtatPlafond.illisible:
        return const DecisionEnLigne.refusee(
          MotifRefusEnLigne.depenseIllisible,
        );
      case EtatPlafond.aucun:
      case EtatPlafond.sousLePlafond:
        return const DecisionEnLigne.autorisee();
    }
  }

  static bool _nonVide(String? s) => s != null && s.isNotEmpty;
}
