import 'package:formats/formats.dart' show ReferenceVideo;

import 'formats_affichage.dart';

/// Vidéo choisie sur l'appareil, avec ce qui sert à la reconnaître plus tard.
/// [source] est un chemin ou une URI `content://` : la vidéo n'est jamais
/// copiée ni chargée en mémoire.
class InfosVideo {
  const InfosVideo({
    required this.source,
    required this.nom,
    required this.tailleOctets,
    required this.dureeMs,
  });

  final String source;
  final String nom;
  final int tailleOctets;
  final int dureeMs;

  /// Empreinte légère comparée lors d'un rattachement (EF24).
  ReferenceVideo get reference => ReferenceVideo(
      nom: nom, tailleOctets: tailleOctets, dureeMs: dureeMs);

  @override
  bool operator ==(Object other) =>
      other is InfosVideo &&
      other.source == source &&
      other.nom == nom &&
      other.tailleOctets == tailleOctets &&
      other.dureeMs == dureeMs;

  @override
  int get hashCode => Object.hash(source, nom, tailleOctets, dureeMs);
}

/// Vidéo que l'utilisateur vient de désigner, avant lecture de sa durée.
class VideoDesignee {
  const VideoDesignee({
    required this.source,
    required this.nom,
    required this.tailleOctets,
  });
  final String source;
  final String nom;
  final int tailleOctets;
}

/// Choix d'une vidéo sur l'appareil (abstrait pour les tests).
abstract class SelecteurVideoProjet {
  /// `null` si l'utilisateur annule.
  Future<VideoDesignee?> choisir();
}

/// Lecture de la durée d'une vidéo, sans la charger en mémoire.
abstract class SondeDuree {
  /// Durée en millisecondes, ou `null` si la vidéo est illisible.
  Future<int?> dureeMs(String source);
}

/// La vidéo choisie ne peut pas être lue (format inconnu, fichier abîmé).
class ErreurVideo implements Exception {
  const ErreurVideo(this.message);
  final String message;
  @override
  String toString() => 'ErreurVideo : $message';
}

/// Choisit une vidéo puis relève sa taille et sa durée.
abstract class AnalyseurVideo {
  /// `null` si l'utilisateur annule ; [ErreurVideo] si la vidéo est illisible.
  Future<InfosVideo?> choisirEtAnalyser();
}

class AnalyseurVideoReel implements AnalyseurVideo {
  const AnalyseurVideoReel(this.selecteur, this.sonde);
  final SelecteurVideoProjet selecteur;
  final SondeDuree sonde;

  @override
  Future<InfosVideo?> choisirEtAnalyser() async {
    final v = await selecteur.choisir();
    if (v == null) return null;
    final duree = await sonde.dureeMs(v.source);
    if (duree == null || duree <= 0) {
      throw const ErreurVideo(
          'Cette vidéo n\'a pas pu être lue. Choisissez-en une autre.');
    }
    return InfosVideo(
        source: v.source,
        nom: v.nom,
        tailleOctets: v.tailleOctets,
        dureeMs: duree);
  }
}

/// Résultat de la comparaison entre la vidéo attendue et celle qui est choisie.
class VerificationVideo {
  const VerificationVideo({
    required this.identique,
    this.tailleDifferente = false,
    this.dureeDifferente = false,
    this.lignes = const [],
  });

  final bool identique;
  final bool tailleDifferente;
  final bool dureeDifferente;

  /// Différences en français, prêtes à afficher.
  final List<String> lignes;
}

/// Compare [attendue] (relevée à l'export) et [trouvee] (choisie ici). Sans
/// référence attendue, rien à vérifier : la vidéo est acceptée.
VerificationVideo verifierVideo(ReferenceVideo? attendue, InfosVideo trouvee,
    {int toleranceDureeMs = 500}) {
  if (attendue == null) return const VerificationVideo(identique: true);
  final taille = attendue.tailleOctets != trouvee.tailleOctets;
  final duree =
      (attendue.dureeMs - trouvee.dureeMs).abs() > toleranceDureeMs;
  final lignes = <String>[];
  if (taille) {
    var a = formaterTaille(attendue.tailleOctets);
    var b = formaterTaille(trouvee.tailleOctets);
    if (a == b) {
      a = '${formaterNombre(attendue.tailleOctets)} octets';
      b = '${formaterNombre(trouvee.tailleOctets)} octets';
    }
    lignes.add('Taille : $b au lieu de $a attendus.');
  }
  if (duree) {
    lignes.add('Durée : ${formaterDuree(trouvee.dureeMs)} au lieu de '
        '${formaterDuree(attendue.dureeMs)} attendus.');
  }
  return VerificationVideo(
    identique: !taille && !duree,
    tailleDifferente: taille,
    dureeDifferente: duree,
    lignes: lignes,
  );
}
