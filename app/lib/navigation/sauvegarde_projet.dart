import 'dart:async';

import 'package:edition/edition.dart' show Document;
import 'package:flutter/foundation.dart';

import '../donnees/depot_projets.dart';

/// Sauvegarde automatique d'un projet ouvert : chaque changement du document
/// est écrit tout de suite (en file, dans l'ordre), la position de reprise
/// l'est au plus toutes les [delaiPosition].
///
/// Une écriture qui échoue est retentée à la suivante ; [erreur] porte alors
/// un message français pour l'écran. Rien n'est jamais abandonné en silence.
class SauvegardeProjet {
  SauvegardeProjet({
    required this.depot,
    required this.projetId,
    this.delaiPosition = const Duration(seconds: 5),
  });

  final DepotProjets depot;
  final String projetId;
  final Duration delaiPosition;

  /// Message d'erreur de la dernière sauvegarde, ou `null` si tout va bien.
  final ValueNotifier<String?> erreur = ValueNotifier(null);

  List<SousTitre>? _derniers;
  Future<void> _chaine = Future<void>.value();
  int? _position;
  int? _positionEcrite;
  Timer? _minuterie;
  bool _fini = false;

  /// À brancher sur `ControleurPrincipal.surDocument`.
  void documentChange(Document document) {
    _derniers = document.sousTitres;
    _enfiler(_ecrireSousTitres);
  }

  /// À appeler à chaque position de lecture : écrite avec un délai minimal.
  void positionChange(int positionMs) {
    _position = positionMs;
    if (_minuterie != null || _fini) return;
    _minuterie = Timer(delaiPosition, () {
      _minuterie = null;
      _enfiler(_ecrirePosition);
    });
  }

  void _enfiler(Future<void> Function() tache) {
    _chaine = _chaine.then((_) => tache());
  }

  Future<void> _ecrireSousTitres() async {
    final l = _derniers;
    if (l == null) return;
    try {
      await depot.enregistrerSousTitres(projetId, l);
      erreur.value = null;
    } catch (e) {
      erreur.value = e is ErreurDepot
          ? e.message
          : 'La sauvegarde automatique a échoué.';
    }
  }

  Future<void> _ecrirePosition() async {
    final p = _position;
    if (p == null || p == _positionEcrite) return;
    try {
      await depot.enregistrerPosition(projetId, p);
      _positionEcrite = p;
    } catch (_) {
      // La position se réécrira au prochain passage ; ce n'est pas du texte.
    }
  }

  /// Attend que tout ce qui est en file soit écrit, position comprise.
  /// Vrai si la dernière sauvegarde des sous-titres a réussi.
  Future<bool> vider() async {
    _minuterie?.cancel();
    _minuterie = null;
    _enfiler(_ecrireSousTitres);
    _enfiler(_ecrirePosition);
    await _chaine;
    return erreur.value == null;
  }

  /// Fin de l'édition : tout est écrit, les clips de sous-titres supprimés
  /// sont définitivement effacés.
  Future<bool> terminer() async {
    final ok = await vider();
    _fini = true;
    if (ok) {
      try {
        await depot.terminerSession(projetId);
      } catch (_) {
        // Des clips en trop seront signalés à la prochaine reprise.
      }
    }
    return ok;
  }

  void liberer() {
    _minuterie?.cancel();
    _fini = true;
  }
}
