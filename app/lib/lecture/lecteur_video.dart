import 'package:flutter/widgets.dart';

/// Interface abstraite du lecteur vidéo. Le contrôleur ne connaît que ceci :
/// on peut donc le tester avec un lecteur simulé, sans media_kit.
///
/// Toutes les positions et durées sont en millisecondes. La source est un
/// chemin de fichier ou une URI `content://` : le lecteur la lit en flux, la
/// vidéo n'est jamais chargée en mémoire.
abstract class LecteurVideo {
  /// Position de lecture courante.
  Stream<int> get positionMs;

  /// Durée de la vidéo (0 tant qu'elle est inconnue).
  Stream<int> get dureeMs;

  /// Vrai quand la vidéo est en lecture, faux en pause.
  Stream<bool> get enLecture;

  /// Messages d'erreur du lecteur (déjà lisibles).
  Stream<String> get erreurs;

  /// Ouvre la source sans la lancer. Lève une exception en cas d'échec.
  Future<void> ouvrir(String source);

  Future<void> lire();
  Future<void> pause();

  /// Saute à la position [ms] (déjà bornée par l'appelant).
  Future<void> allerA(int ms);

  /// Règle la vitesse de lecture (1,0 = normale). Le son suit la vitesse.
  Future<void> reglerVitesse(double vitesse);

  /// Widget qui affiche l'image de la vidéo.
  Widget construireVideo(BuildContext context);

  Future<void> liberer();
}
