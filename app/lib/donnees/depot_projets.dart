import 'dart:io';
import 'dart:typed_data';

import 'package:formats/formats.dart'
    show ProjetImporte, ReferenceVideo, ResultatImportSrt, importerSrt;
import 'package:modele/modele.dart' show SousTitre;

import 'video_projet.dart';

export 'package:formats/formats.dart' show ErreurProjet, ReferenceVideo;
export 'package:modele/modele.dart' show SousTitre;

export 'video_projet.dart';

/// État d'un projet dans la liste « Mes projets ».
enum EtatProjet {
  /// Aucun sous-titre : « Prêt à commencer ».
  aCommencer,

  /// Des sous-titres existent : « reprendre à 00:29:30 ».
  enCours,

  /// Exporté au moins une fois (les sous-titres peuvent avoir changé depuis).
  exporte,

  /// La vidéo n'est pas (ou plus) sur l'appareil : projet importé d'un autre
  /// appareil, vidéo déplacée ou supprimée.
  videoAReattacher,
}

/// Ce que la liste affiche pour un projet.
class ResumeProjet {
  const ResumeProjet({
    required this.id,
    required this.nom,
    required this.langueSource,
    this.langueCible,
    this.dureeMs,
    this.nombreSousTitres = 0,
    this.positionReprisMs = 0,
    this.derniereFinMs = 0,
    required this.modifieLe,
    this.exporte = false,
    this.videoAReattacher = false,
  });

  final String id;
  final String nom;
  final String langueSource;
  final String? langueCible;

  /// Durée de la vidéo, si elle est connue.
  final int? dureeMs;
  final int nombreSousTitres;
  final int positionReprisMs;

  /// Fin du dernier sous-titre (0 s'il n'y en a pas).
  final int derniereFinMs;
  final DateTime modifieLe;
  final bool exporte;
  final bool videoAReattacher;

  /// Où reprendre : la position de lecture enregistrée, à défaut la fin du
  /// dernier sous-titre.
  int get reprendreAMs =>
      positionReprisMs > 0 ? positionReprisMs : derniereFinMs;

  /// Avancement entre 0 et 1 : position de reprise ou fin du dernier
  /// sous-titre (la plus avancée), rapportée à la durée de la vidéo.
  double get progression {
    final d = dureeMs;
    if (d == null || d <= 0) return 0;
    final p = (positionReprisMs > derniereFinMs
            ? positionReprisMs
            : derniereFinMs) /
        d;
    return p.clamp(0.0, 1.0);
  }

  int get pourcentage => (progression * 100).round();

  EtatProjet get etat {
    if (videoAReattacher) return EtatProjet.videoAReattacher;
    if (exporte) return EtatProjet.exporte;
    if (nombreSousTitres == 0) return EtatProjet.aCommencer;
    return EtatProjet.enCours;
  }
}

/// Demande de création d'un projet.
class NouveauProjet {
  const NouveauProjet({
    required this.nom,
    required this.langueSource,
    this.langueCible,
    this.video,
    this.sousTitres = const [],
  });

  final String nom;
  final String langueSource;
  final String? langueCible;

  /// Vidéo référencée (jamais copiée).
  final InfosVideo? video;

  /// Sous-titres issus d'un SRT importé, temps conservés.
  final List<SousTitre> sousTitres;
}

/// Fichier projet lu, en attente du rattachement de sa vidéo (EF24).
class ProjetEnAttente {
  const ProjetEnAttente(this.importe);

  final ProjetImporte importe;

  String get nom => importe.projet.nom;
  List<String> get langues => importe.projet.langues;
  int get nombreSousTitres => importe.projet.sousTitres.length;

  /// Vidéo d'origine à retrouver ; `null` si le fichier n'en mémorise pas.
  ReferenceVideo? get video => importe.projet.video;
}

/// Projet ouvert : de quoi lancer l'écran principal.
class ProjetOuvert {
  const ProjetOuvert({
    required this.resume,
    required this.cheminVideo,
    required this.positionMs,
    required this.sousTitres,
  });

  final ResumeProjet resume;

  /// Chemin ou URI de la vidéo ; `null` si elle est à rattacher.
  final String? cheminVideo;
  final int positionMs;
  final List<SousTitre> sousTitres;
}

/// Ce que `recuperer()` a trouvé au lancement après une fermeture brutale.
class RapportRecuperation {
  const RapportRecuperation({
    this.dicteesEnAttente = 0,
    this.clipsOrphelins = 0,
    this.clipsManquants = 0,
    this.integriteOk = true,
  });

  /// Dictées enregistrées mais pas encore validées en sous-titre.
  final int dicteesEnAttente;

  /// Clips audio présents sur le disque, référencés par rien.
  final int clipsOrphelins;

  /// Sous-titres dont le clip audio a disparu.
  final int clipsManquants;
  final bool integriteOk;

  bool get rienAVoir =>
      dicteesEnAttente == 0 &&
      clipsOrphelins == 0 &&
      clipsManquants == 0 &&
      integriteOk;
}

enum CodeErreurDepot {
  projetIntrouvable,
  videoDifferente,
  ecriture,
}

/// Échec d'une opération du dépôt, avec un message affichable.
class ErreurDepot implements Exception {
  const ErreurDepot(this.code, this.message);
  final CodeErreurDepot code;
  final String message;
  @override
  String toString() => 'ErreurDepot(${code.name}) : $message';
}

/// SRT lu et vérifié avant la création du projet.
class SrtLu {
  const SrtLu({
    required this.sousTitres,
    required this.lignesIgnorees,
    required this.corrections,
  });
  final List<SousTitre> sousTitres;
  final int lignesIgnorees;
  final int corrections;
}

/// Lit un fichier SRT en gardant ses temps. [ids] fabrique les identifiants.
/// Lève une [FormatException] au message affichable si le fichier ne contient
/// aucun sous-titre lisible.
SrtLu lireSrt(String contenu, {required String Function() ids}) {
  final ResultatImportSrt r = importerSrt(contenu, genererId: (_) => ids());
  if (r.sousTitres.isEmpty) {
    throw const FormatException(
        'Aucun sous-titre lisible dans ce fichier. Vérifiez qu\'il s\'agit '
        'bien d\'un fichier SRT.');
  }
  return SrtLu(
    sousTitres: r.sousTitres,
    lignesIgnorees: r.ignorees.length,
    corrections: r.avertissements.length,
  );
}

/// Dépôt des projets : tout ce que les écrans « Mes projets » et « Nouveau
/// projet » demandent aux données. La vidéo n'est jamais copiée ni
/// supprimée ; aucune clé d'API n'est stockée dans un projet.
abstract class DepotProjets {
  /// Retrouve les écritures interrompues (dictées, clips) ; à appeler au
  /// lancement. N'efface jamais de l'audio dicté.
  Future<RapportRecuperation> recuperer();

  /// Projets, du plus récemment modifié au plus ancien.
  Future<List<ResumeProjet>> lister();

  /// Crée le projet et ses éventuels sous-titres importés d'un SRT.
  Future<ResumeProjet> creer(NouveauProjet nouveau);

  /// Ouvre un projet existant. [ErreurDepot] (`projetIntrouvable`) sinon.
  Future<ProjetOuvert> ouvrir(String id);

  /// Supprime le projet, ses sous-titres et ses clips. La vidéo n'est pas
  /// touchée.
  Future<void> supprimer(String id);

  /// Lit un fichier projet (zip) : textes, temps et clips, sans vidéo.
  /// Lève `ErreurProjet` (package formats) si le fichier est invalide.
  Future<ProjetEnAttente> lireFichierProjet(Uint8List octets);

  /// Crée le projet à partir d'un fichier projet, une fois sa vidéo
  /// retrouvée sur cet appareil. Vérifie la vidéo : [ErreurDepot]
  /// (`videoDifferente`) si taille ou durée ne correspondent pas.
  Future<ResumeProjet> terminerImport(
      ProjetEnAttente attente, InfosVideo video);

  /// Référence de la vidéo d'un projet existant (pour la rattacher à
  /// nouveau), si elle est connue.
  Future<ReferenceVideo?> referenceVideo(String id);

  /// Rattache une vidéo à un projet existant, après vérification.
  Future<void> rattacherVideo(String id, InfosVideo video);

  /// Note que le projet vient d'être exporté (pour l'état « exporté »).
  Future<void> marquerExporte(String id);

  // ------------------------------------------------- sauvegarde automatique

  /// Dossier de travail de la dictée du projet : c'est là que `DossierClips`
  /// écrit les clips au fil de l'eau. Il est hors du dossier `clips/` que la
  /// reprise du stockage surveille ; il disparaît avec le projet.
  Directory dossierClips(String projetId);

  /// Met une dictée à l'abri dès que son clip est complet, AVANT toute
  /// transcription : le clip est copié dans le stockage et inscrit comme
  /// brouillon. Idempotent pour un même [idDictee].
  Future<void> mettreDicteeAbri(
    String projetId, {
    required String idDictee,
    required String cheminAudio,
    int? debutMs,
    int? finMs,
  });

  /// Enregistre l'état courant des sous-titres du projet (ajout, texte,
  /// bornes, suppression, redictée avec clip). Chaque modification est
  /// validée tout de suite ; les appels sont mis en file. Lève [ErreurDepot]
  /// (`ecriture`) si une opération a échoué : elle sera retentée au prochain
  /// appel.
  Future<void> enregistrerSousTitres(
      String projetId, List<SousTitre> sousTitres);

  /// Mémorise la position de reprise de la lecture.
  Future<void> enregistrerPosition(String projetId, int positionMs);

  /// Audios dictés des sous-titres, par chemin relatif (la valeur de
  /// `SousTitre.clipAudio` rendue par [ouvrir]), pour le fichier projet.
  Future<Map<String, Uint8List>> chargerClips(String projetId);

  /// Fin de session d'édition : supprime les clips des sous-titres supprimés
  /// (gardés jusque-là pour pouvoir annuler).
  Future<void> terminerSession(String projetId);
}
