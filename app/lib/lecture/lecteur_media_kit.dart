import 'package:flutter/widgets.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'controleur_lecture.dart';
import 'lecteur_video.dart';

/// Lecteur réel, fondé sur media_kit (libmpv). La source est ouverte par
/// chemin ou URI : rien n'est chargé en mémoire. Non vérifié sur Android à ce
/// jour (voir docs/essai-media-kit.md).
///
/// [MediaKit.ensureInitialized] doit avoir été appelé (c'est le cas dans
/// `main`).
class LecteurMediaKit implements LecteurVideo {
  LecteurMediaKit() {
    _video = VideoController(_lecteur);
  }

  final Player _lecteur = Player();
  late final VideoController _video;

  @override
  Stream<int> get positionMs =>
      _lecteur.stream.position.map((d) => d.inMilliseconds);

  @override
  Stream<int> get dureeMs =>
      _lecteur.stream.duration.map((d) => d.inMilliseconds);

  @override
  Stream<bool> get enLecture => _lecteur.stream.playing;

  @override
  Stream<String> get erreurs => _lecteur.stream.error;

  @override
  Future<void> ouvrir(String source) =>
      _lecteur.open(Media(source), play: false);

  @override
  Future<void> lire() => _lecteur.play();

  @override
  Future<void> pause() => _lecteur.pause();

  @override
  Future<void> allerA(int ms) => _lecteur.seek(Duration(milliseconds: ms));

  @override
  Future<void> reglerVitesse(double vitesse) => _lecteur.setRate(vitesse);

  @override
  Widget construireVideo(BuildContext context) =>
      Video(controller: _video, controls: NoVideoControls);

  @override
  Future<void> liberer() => _lecteur.dispose();
}

/// Contrôleur branché sur le lecteur media_kit.
ControleurLecture creerControleurMediaKit() =>
    ControleurLecture(LecteurMediaKit());
