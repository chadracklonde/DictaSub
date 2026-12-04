import 'dart:typed_data';

/// Produit les crêtes linéaires (0 à 32768, une par fenêtre) de l'audio d'une
/// vidéo, en flux et sans jamais garder l'audio entier.
abstract class ExtracteurPics {
  /// Vrai si l'objet peut être envoyé dans un isolate et y travailler
  /// (Dart pur). Faux pour une implémentation qui passe par un canal de
  /// plateforme : elle reste sur le fil principal, son travail lourd se fait
  /// dans le code natif.
  bool get fonctionneDansIsolate;

  /// Crêtes des fenêtres de [fenetreMs] ms à partir de la fenêtre
  /// [depuisFenetre] (reprise), par paquets, jusqu'à la fin de l'audio. Les
  /// fenêtres sont consécutives, sans trou. [dureeMs] sert aux
  /// implémentations qui en ont besoin. Annuler l'abonnement arrête le travail
  /// (processus tué, décodeur libéré).
  Stream<Uint16List> extraire({
    required String source,
    required int fenetreMs,
    required int depuisFenetre,
    required int dureeMs,
  });
}
