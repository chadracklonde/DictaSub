import 'dart:async';

import 'package:flutter/widgets.dart';

import 'lecteur_video.dart';

/// Lecteur simulé pour les tests (et les démonstrations sans vidéo).
/// Les flux sont synchrones : un événement émis est vu tout de suite.
class LecteurSimule implements LecteurVideo {
  LecteurSimule({this.dureeInitialeMs = 600000});

  final int dureeInitialeMs;

  final _position = StreamController<int>.broadcast(sync: true);
  final _duree = StreamController<int>.broadcast(sync: true);
  final _enLecture = StreamController<bool>.broadcast(sync: true);
  final _erreurs = StreamController<String>.broadcast(sync: true);

  /// Si vrai, [ouvrir] lève une exception (fichier ou URI illisible).
  bool echecOuverture = false;

  /// Si vrai, [allerA] annonce tout de suite la position demandée, comme le
  /// ferait un vrai lecteur. Sinon, le test émet lui-même les positions.
  bool repondreAuxSauts = true;

  String? source;
  bool lectureEnCours = false;
  final List<int> sauts = [];
  int positionCourante = 0;
  bool libere = false;

  /// Dernière vitesse demandée.
  double vitesse = 1.0;

  @override
  Stream<int> get positionMs => _position.stream;
  @override
  Stream<int> get dureeMs => _duree.stream;
  @override
  Stream<bool> get enLecture => _enLecture.stream;
  @override
  Stream<String> get erreurs => _erreurs.stream;

  @override
  Future<void> ouvrir(String source) async {
    if (echecOuverture) throw Exception('ouverture impossible : $source');
    this.source = source;
    positionCourante = 0;
    _duree.add(dureeInitialeMs);
  }

  @override
  Future<void> lire() async {
    lectureEnCours = true;
    _enLecture.add(true);
  }

  @override
  Future<void> pause() async {
    lectureEnCours = false;
    _enLecture.add(false);
  }

  @override
  Future<void> allerA(int ms) async {
    sauts.add(ms);
    positionCourante = ms;
    if (repondreAuxSauts) _position.add(ms);
  }

  @override
  Future<void> reglerVitesse(double v) async {
    vitesse = v;
  }

  // --- Commandes de test ---------------------------------------------------

  /// Émet une position, comme le ferait le lecteur pendant la lecture.
  void emettrePosition(int ms) {
    positionCourante = ms;
    _position.add(ms);
  }

  /// Émet un message d'erreur du lecteur.
  void emettreErreur(String message) => _erreurs.add(message);

  @override
  Widget construireVideo(BuildContext context) =>
      const ColoredBox(key: Key('video_simulee'), color: Color(0xFF000000));

  @override
  Future<void> liberer() async {
    libere = true;
    await _position.close();
    await _duree.close();
    await _enLecture.close();
    await _erreurs.close();
  }
}
