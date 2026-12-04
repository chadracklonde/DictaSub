import 'dart:async';

import 'package:horodatage/horodatage.dart';

import 'controleur_lecture.dart';
import 'evenements.dart';

/// Traduit les événements du lecteur en appels de [SuiviSegment] :
///
/// * [Lecture] devient `suivi.lecture(p)` (avance normale) ;
/// * [Saut] devient `suivi.saut(p)` (déplacement voulu), jamais `lecture` ;
/// * [MisEnPause] et [Reprise] deviennent `pause()` et `reprise()`.
///
/// Pendant une dictée, le suivi refuse les sauts (le segment est figé) : un
/// saut reçu à ce moment est gardé et appliqué avant le premier événement
/// suivant la fin de la dictée, pour qu'il ne soit pas pris pour une avance
/// continue.
class AdaptateurSuivi {
  AdaptateurSuivi(
    ControleurLecture controleur,
    this.suivi, {
    this.surDeplacement,
  }) {
    _abonnement = controleur.evenements.listen(_traiter);
  }

  final SuiviSegment suivi;

  /// Appelé avec le résultat de chaque saut (passage laissé sans sous-titre,
  /// nouveau segment).
  final void Function(ResultatDeplacement)? surDeplacement;

  late final StreamSubscription<EvenementLecture> _abonnement;
  int? _sautEnAttente;

  void _traiter(EvenementLecture e) {
    switch (e) {
      case Saut(:final positionMs):
        if (suivi.enDictee) {
          _sautEnAttente = positionMs;
        } else {
          _sautEnAttente = null;
          _appliquerSaut(positionMs);
        }
      case Lecture(:final positionMs):
        _rattraper();
        suivi.lecture(positionMs);
      case MisEnPause():
        _rattraper();
        suivi.pause();
      case Reprise():
        _rattraper();
        suivi.reprise();
    }
  }

  void _rattraper() {
    final p = _sautEnAttente;
    if (p != null && !suivi.enDictee) {
      _sautEnAttente = null;
      _appliquerSaut(p);
    }
  }

  void _appliquerSaut(int p) {
    final r = suivi.saut(p);
    surDeplacement?.call(r);
  }

  Future<void> liberer() => _abonnement.cancel();
}
