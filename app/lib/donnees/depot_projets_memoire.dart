import 'dart:typed_data';

import 'package:formats/formats.dart' show importerProjet;
import 'package:stockage/stockage.dart' show nouvelId;

import 'depot_projets.dart';

class _Entree {
  _Entree({
    required this.id,
    required this.nom,
    required this.langueSource,
    this.langueCible,
    this.cheminVideo,
    this.reference,
    this.sousTitres = const [],
  }) : modifieLe = DateTime.now();

  final String id;
  String nom;
  String langueSource;
  String? langueCible;
  String? cheminVideo;
  ReferenceVideo? reference;
  List<SousTitre> sousTitres;
  int positionReprisMs = 0;
  bool exporte = false;
  DateTime modifieLe;
}

/// Dépôt en mémoire pour les tests et les essais de l'interface. Mêmes règles
/// que l'implémentation sur stockage : la vidéo est référencée, jamais
/// copiée ni supprimée ; un rattachement vérifie la taille et la durée.
class DepotProjetsMemoire implements DepotProjets {
  DepotProjetsMemoire({
    this.delai = Duration.zero,
    this.rapport = const RapportRecuperation(),
  });

  /// Délai simulé avant chaque réponse (pour voir l'état de chargement).
  Duration delai;

  /// Rapport rendu par [recuperer].
  RapportRecuperation rapport;

  /// Si non nul, la prochaine opération correspondante échoue avec cette
  /// erreur (puis la panne disparaît, sauf [panneDurable]).
  Object? erreurLister;
  Object? erreurCreer;
  Object? erreurImport;
  bool panneDurable = false;

  final List<_Entree> _entrees = [];

  /// Nombre d'appels à [recuperer].
  int appelsRecuperer = 0;

  /// Identifiants des vidéos « existantes » : les projets dont la vidéo n'y
  /// figure pas sont à rattacher. `null` : toutes existent.
  Set<String>? videosExistantes;

  Future<void> _attendre() async {
    if (delai > Duration.zero) await Future<void>.delayed(delai);
  }

  Never _lever(Object e) => throw e;

  /// Ajoute directement un projet (préparation des tests). Retourne son id.
  String ajouterProjet({
    required String nom,
    String langueSource = 'fr',
    String? langueCible = 'sw',
    InfosVideo? video,
    List<SousTitre> sousTitres = const [],
    int positionReprisMs = 0,
    bool exporte = false,
    bool sansVideo = false,
  }) {
    final e = _Entree(
      id: nouvelId(),
      nom: nom,
      langueSource: langueSource,
      langueCible: langueCible,
      cheminVideo: sansVideo ? null : video?.source,
      reference: video?.reference,
      sousTitres: List.of(sousTitres),
    )
      ..positionReprisMs = positionReprisMs
      ..exporte = exporte;
    _entrees.insert(0, e);
    return e.id;
  }

  ResumeProjet _resume(_Entree e) {
    var fin = 0;
    for (final s in e.sousTitres) {
      if (s.finMs > fin) fin = s.finMs;
    }
    final chemin = e.cheminVideo;
    final absente = chemin == null ||
        (videosExistantes != null && !videosExistantes!.contains(chemin));
    return ResumeProjet(
      id: e.id,
      nom: e.nom,
      langueSource: e.langueSource,
      langueCible: e.langueCible,
      dureeMs: e.reference?.dureeMs,
      nombreSousTitres: e.sousTitres.length,
      positionReprisMs: e.positionReprisMs,
      derniereFinMs: fin,
      modifieLe: e.modifieLe,
      exporte: e.exporte,
      videoAReattacher: absente,
    );
  }

  _Entree _trouver(String id) {
    for (final e in _entrees) {
      if (e.id == id) return e;
    }
    throw const ErreurDepot(
        CodeErreurDepot.projetIntrouvable, 'Ce projet n\'existe plus.');
  }

  @override
  Future<RapportRecuperation> recuperer() async {
    appelsRecuperer++;
    await _attendre();
    return rapport;
  }

  @override
  Future<List<ResumeProjet>> lister() async {
    await _attendre();
    final e = erreurLister;
    if (e != null) {
      if (!panneDurable) erreurLister = null;
      _lever(e);
    }
    return [for (final e in _entrees) _resume(e)];
  }

  @override
  Future<ResumeProjet> creer(NouveauProjet nouveau) async {
    await _attendre();
    final e = erreurCreer;
    if (e != null) {
      if (!panneDurable) erreurCreer = null;
      _lever(e);
    }
    final entree = _Entree(
      id: nouvelId(),
      nom: nouveau.nom,
      langueSource: nouveau.langueSource,
      langueCible: nouveau.langueCible,
      cheminVideo: nouveau.video?.source,
      reference: nouveau.video?.reference,
      sousTitres: List.of(nouveau.sousTitres),
    );
    _entrees.insert(0, entree);
    return _resume(entree);
  }

  @override
  Future<ProjetOuvert> ouvrir(String id) async {
    await _attendre();
    final e = _trouver(id);
    final r = _resume(e);
    return ProjetOuvert(
      resume: r,
      cheminVideo: r.videoAReattacher ? null : e.cheminVideo,
      positionMs: e.positionReprisMs,
      sousTitres: List.of(e.sousTitres),
    );
  }

  @override
  Future<void> supprimer(String id) async {
    await _attendre();
    _entrees.remove(_trouver(id));
  }

  @override
  Future<ProjetEnAttente> lireFichierProjet(Uint8List octets) async {
    await _attendre();
    final e = erreurImport;
    if (e != null) {
      if (!panneDurable) erreurImport = null;
      _lever(e);
    }
    return ProjetEnAttente(importerProjet(octets));
  }

  @override
  Future<ResumeProjet> terminerImport(
      ProjetEnAttente attente, InfosVideo video) async {
    await _attendre();
    final v = verifierVideo(attente.video, video);
    if (!v.identique) {
      throw ErreurDepot(CodeErreurDepot.videoDifferente, v.lignes.join(' '));
    }
    final l = attente.langues;
    final entree = _Entree(
      id: nouvelId(),
      nom: attente.nom,
      langueSource: l.isNotEmpty ? l.first : 'fr',
      langueCible: l.length > 1 ? l[1] : null,
      cheminVideo: video.source,
      reference: video.reference,
      sousTitres: [
        for (final s in attente.importe.projet.sousTitres)
          SousTitre(
              id: nouvelId(),
              debutMs: s.debutMs,
              finMs: s.finMs,
              texte: s.texte,
              clipAudio: s.clipAudio),
      ],
    );
    _entrees.insert(0, entree);
    return _resume(entree);
  }

  @override
  Future<ReferenceVideo?> referenceVideo(String id) async {
    await _attendre();
    return _trouver(id).reference;
  }

  @override
  Future<void> rattacherVideo(String id, InfosVideo video) async {
    await _attendre();
    final e = _trouver(id);
    final v = verifierVideo(e.reference, video);
    if (!v.identique) {
      throw ErreurDepot(CodeErreurDepot.videoDifferente, v.lignes.join(' '));
    }
    e.cheminVideo = video.source;
    e.reference = video.reference;
    videosExistantes?.add(video.source);
    e.modifieLe = DateTime.now();
  }

  @override
  Future<void> marquerExporte(String id) async {
    await _attendre();
    _trouver(id).exporte = true;
  }

  /// Sous-titres d'un projet (pour les assertions des tests).
  List<SousTitre> sousTitresDe(String id) => _trouver(id).sousTitres;

  /// Chemin de vidéo d'un projet (pour les assertions des tests).
  String? cheminVideoDe(String id) => _trouver(id).cheminVideo;

  int get nombreProjets => _entrees.length;
}
