// Les paramètres nommés ne peuvent pas être privés : les champs sont
// initialisés dans la liste d'initialisation.
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'evenements.dart';
import 'lecteur_video.dart';

/// Logique de lecture, sans interface : ouvre une source, pilote le lecteur
/// (pause, avance, recul, rejeu), garde la position et la durée, et publie
/// deux flux pour le reste de l'application :
///
/// * [positions] : la position en ms (hors positions périmées d'avant un saut) ;
/// * [evenements] : lecture / pause / reprise / saut, pour le suivi
///   d'horodatage (voir `AdaptateurSuivi`).
class ControleurLecture extends ChangeNotifier {
  ControleurLecture(
    this._lecteur, {
    int pasCourtS = 5,
    int pasLongS = 10,
    int rejeuS = 5,
    this.toleranceSautMs = 1500,
    this.positionsIgnoreesMax = 20,
  })  : _pasCourtS = pasCourtS,
        _pasLongS = pasLongS,
        _rejeuS = rejeuS {
    _abonnements = [
      _lecteur.positionMs.listen(_surPosition),
      _lecteur.dureeMs.listen((d) {
        _dureeMs = d;
        notifyListeners();
      }),
      _lecteur.enLecture.listen(_surEtatLecture),
      _lecteur.erreurs.listen((m) {
        _erreur = 'Erreur du lecteur : $m';
        notifyListeners();
      }),
    ];
  }

  final LecteurVideo _lecteur;
  late final List<StreamSubscription<Object?>> _abonnements;

  /// Écart (ms) en deçà duquel une position reçue confirme qu'un saut est
  /// terminé.
  final int toleranceSautMs;

  /// Nombre maximal de positions périmées ignorées après un saut, pour ne pas
  /// attendre indéfiniment un lecteur qui n'atteindrait pas la cible.
  final int positionsIgnoreesMax;

  final _positions = StreamController<int>.broadcast(sync: true);
  final _evenements = StreamController<EvenementLecture>.broadcast(sync: true);

  String? _source;
  bool _ouvert = false;
  bool _enOuverture = false;
  String? _erreur;
  int _positionMs = 0;
  int _dureeMs = 0;
  bool _enLecture = false;
  int _pasCourtS;
  int _pasLongS;
  int _rejeuS;
  double _vitesse = 1.0;

  /// Cible d'un saut en attente de confirmation par le lecteur.
  int? _cible;
  int _ignorees = 0;
  bool _libere = false;

  // --- État ----------------------------------------------------------------

  String? get source => _source;
  bool get ouvert => _ouvert;
  bool get enOuverture => _enOuverture;

  /// Message d'erreur lisible, ou `null`.
  String? get erreur => _erreur;
  int get positionMs => _positionMs;
  int get dureeMs => _dureeMs;
  bool get enLecture => _enLecture;
  int get pasCourtS => _pasCourtS;
  int get pasLongS => _pasLongS;
  int get rejeuS => _rejeuS;

  /// Vitesse de lecture demandée (1,0 = normale).
  double get vitesse => _vitesse;

  LecteurVideo get lecteur => _lecteur;

  /// Position en ms.
  Stream<int> get positions => _positions.stream;

  /// Événements pour le suivi d'horodatage.
  Stream<EvenementLecture> get evenements => _evenements.stream;

  // --- Réglages ------------------------------------------------------------

  void reglerPas({int? courtS, int? longS, int? rejeuS}) {
    if ((courtS ?? 1) < 1 || (longS ?? 1) < 1 || (rejeuS ?? 1) < 1) {
      throw ArgumentError("Les pas et le rejeu doivent être d'au moins 1 s.");
    }
    _pasCourtS = courtS ?? _pasCourtS;
    _pasLongS = longS ?? _pasLongS;
    _rejeuS = rejeuS ?? _rejeuS;
    notifyListeners();
  }

  // --- Ouverture -----------------------------------------------------------

  /// Ouvre [source] (chemin ou URI `content://`). En cas d'échec, [erreur]
  /// contient un message clair et [ouvert] reste faux.
  Future<void> ouvrir(String source) async {
    _erreur = null;
    _source = source;
    _ouvert = false;
    _enOuverture = true;
    _positionMs = 0;
    _dureeMs = 0;
    _cible = null;
    notifyListeners();
    try {
      await _lecteur.ouvrir(source);
      if (_vitesse != 1.0) await _lecteur.reglerVitesse(_vitesse);
      _ouvert = true;
    } catch (e) {
      _erreur = messageOuverture(source, e);
    }
    _enOuverture = false;
    notifyListeners();
  }

  /// Message en français pour une ouverture ratée.
  static String messageOuverture(String source, Object cause) {
    final contenu = source.startsWith('content://');
    final debut = contenu
        ? "Impossible d'ouvrir cette vidéo : l'adresse fournie par "
            "l'appareil (content://) n'est pas lisible par le lecteur."
        : 'Impossible d\'ouvrir cette vidéo : le fichier est introuvable, '
            'illisible ou dans un format non pris en charge.';
    return '$debut Choisissez-la à nouveau, ou copiez-la dans le stockage '
        'interne du téléphone. (Détail : $cause)';
  }

  // --- Commandes -----------------------------------------------------------

  Future<void> lire() async {
    if (!_ouvert) return;
    await _lecteur.lire();
  }

  Future<void> pause() async {
    if (!_ouvert) return;
    await _lecteur.pause();
  }

  /// Règle la vitesse de lecture (0,25 à 4).
  Future<void> reglerVitesse(double vitesse) async {
    if (vitesse < 0.25 || vitesse > 4) {
      throw ArgumentError.value(vitesse, 'vitesse', 'hors de 0,25 à 4');
    }
    _vitesse = vitesse;
    notifyListeners();
    if (_ouvert) await _lecteur.reglerVitesse(vitesse);
  }

  Future<void> basculer() => _enLecture ? pause() : lire();

  /// Saut voulu à [ms] (borné à la durée connue). Publie un [Saut] ; les
  /// positions périmées qui arriveraient avant l'arrivée du lecteur à la cible
  /// sont ignorées.
  Future<void> allerA(int ms) async {
    if (!_ouvert) return;
    var cible = ms < 0 ? 0 : ms;
    if (_dureeMs > 0 && cible > _dureeMs) cible = _dureeMs;
    _cible = cible;
    _ignorees = 0;
    _positionMs = cible;
    _positions.add(cible);
    _evenements.add(Saut(cible));
    notifyListeners();
    await _lecteur.allerA(cible);
  }

  /// Déplacement relatif de [deltaMs] (négatif pour reculer).
  Future<void> deplacer(int deltaMs) => allerA(_positionMs + deltaMs);

  Future<void> avancerCourt() => deplacer(_pasCourtS * 1000);
  Future<void> reculerCourt() => deplacer(-_pasCourtS * 1000);
  Future<void> avancerLong() => deplacer(_pasLongS * 1000);
  Future<void> reculerLong() => deplacer(-_pasLongS * 1000);

  /// Rejoue les [rejeuS] dernières secondes : retour en arrière puis lecture.
  Future<void> rejouer() async {
    if (!_ouvert) return;
    await allerA(_positionMs - _rejeuS * 1000);
    await lire();
  }

  // --- Retours du lecteur --------------------------------------------------

  void _surPosition(int p) {
    final cible = _cible;
    if (cible != null) {
      _ignorees++;
      if ((p - cible).abs() <= toleranceSautMs ||
          _ignorees > positionsIgnoreesMax) {
        _cible = null;
      } else {
        return; // position d'avant le saut
      }
    }
    _positionMs = p;
    _positions.add(p);
    // La position confirmant l'arrivée d'un saut n'est pas une lecture : elle
    // n'est annoncée comme telle que si elle est déjà dans le flux normal.
    if (_enLecture && cible == null) _evenements.add(Lecture(p));
    notifyListeners();
  }

  void _surEtatLecture(bool v) {
    if (v == _enLecture) return;
    _enLecture = v;
    _evenements.add(v ? const Reprise() : const MisEnPause());
    notifyListeners();
  }

  @override
  void dispose() {
    if (_libere) return;
    _libere = true;
    for (final a in _abonnements) {
      a.cancel();
    }
    _positions.close();
    _evenements.close();
    unawaited(_lecteur.liberer());
    super.dispose();
  }
}
