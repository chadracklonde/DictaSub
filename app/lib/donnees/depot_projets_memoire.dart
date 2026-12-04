import 'dart:io';
import 'dart:typed_data';

import 'package:formats/formats.dart' show importerProjet;
import 'package:stockage/stockage.dart' show nouvelId;

import 'depot_projets.dart';
import 'sauvegarde_sous_titres.dart';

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
    this.racineDictees,
  }) {
    _moteur = MoteurSauvegarde(_PortMemoire(this));
  }

  /// Dossier racine des dictées en cours (temporaire si absent).
  final Directory? racineDictees;
  Directory? _racineTemporaire;
  late final MoteurSauvegarde _moteur;

  /// Audios stockés : `projet/chemin relatif` vers octets.
  final Map<String, Uint8List> _clips = {};

  /// Brouillons : identifiant vers (projet, chemin relatif).
  final Map<String, (String, String)> _brouillons = {};
  int _numeroClip = 0;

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

  // ------------------------------------------------- sauvegarde automatique

  @override
  Directory dossierClips(String projetId) {
    final racine = racineDictees ??
        (_racineTemporaire ??=
            Directory.systemTemp.createTempSync('dictasub_memoire'));
    return Directory('${racine.path}/$projetId/dictees');
  }

  @override
  Future<void> mettreDicteeAbri(
    String projetId, {
    required String idDictee,
    required String cheminAudio,
    int? debutMs,
    int? finMs,
  }) async {
    await _attendre();
    _trouver(projetId);
    if (_brouillons.containsKey(idDictee)) return;
    final relatif = 'clips/${idDictee}_${++_numeroClip}.wav';
    _clips['$projetId/$relatif'] = await File(cheminAudio).readAsBytes();
    _brouillons[idDictee] = (projetId, relatif);
  }

  @override
  Future<void> enregistrerSousTitres(
      String projetId, List<SousTitre> sousTitres) async {
    await _attendre();
    _trouver(projetId);
    await _moteur.enregistrer(projetId, sousTitres);
  }

  @override
  Future<void> enregistrerPosition(String projetId, int positionMs) async {
    await _attendre();
    _trouver(projetId).positionReprisMs = positionMs < 0 ? 0 : positionMs;
  }

  @override
  Future<Map<String, Uint8List>> chargerClips(String projetId) async {
    await _attendre();
    final res = <String, Uint8List>{};
    for (final s in _trouver(projetId).sousTitres) {
      final c = s.clipAudio;
      final o = c == null ? null : _clips['$projetId/$c'];
      if (c != null && o != null) res[c] = o;
    }
    return res;
  }

  @override
  Future<void> terminerSession(String projetId) async {
    await _attendre();
    await _moteur.purgerCorbeille(projetId);
  }

  /// Nombre de dictées mises à l'abri et pas encore validées.
  int get nombreBrouillons => _brouillons.length;

  /// Sous-titres d'un projet (pour les assertions des tests).
  List<SousTitre> sousTitresDe(String id) => _trouver(id).sousTitres;

  /// Chemin de vidéo d'un projet (pour les assertions des tests).
  String? cheminVideoDe(String id) => _trouver(id).cheminVideo;

  int get nombreProjets => _entrees.length;
}

class _PortMemoire implements PortSousTitres {
  _PortMemoire(this._d);
  final DepotProjetsMemoire _d;

  @override
  Future<List<SousTitre>> lireStockes(String projetId) async =>
      List.of(_d._trouver(projetId).sousTitres);

  @override
  Directory dossierClips(String projetId) => _d.dossierClips(projetId);

  @override
  Future<bool> aBrouillon(String id) async => _d._brouillons.containsKey(id);

  void _poser(String projetId, SousTitre s) {
    final e = _d._trouver(projetId);
    e.sousTitres = [
      for (final x in e.sousTitres)
        if (x.id != s.id) x,
      s,
    ]..sort((a, b) => a.debutMs != b.debutMs
        ? a.debutMs.compareTo(b.debutMs)
        : a.finMs.compareTo(b.finMs));
    e.modifieLe = DateTime.now();
  }

  String? _projetDe(String id) {
    for (final e in _d._entrees) {
      if (e.sousTitres.any((s) => s.id == id)) return e.id;
    }
    return null;
  }

  SousTitre _trouverSt(String id) {
    final pid = _projetDe(id);
    if (pid == null) throw StateError('Sous-titre introuvable : $id');
    return _d._trouver(pid).sousTitres.firstWhere((s) => s.id == id);
  }

  @override
  Future<SousTitre> ajouter(String projetId, SousTitre s,
      {String? brouillonId, File? clip}) async {
    String? relatif;
    if (brouillonId != null) {
      relatif = _d._brouillons.remove(brouillonId)!.$2;
    } else if (clip != null) {
      relatif = 'clips/${s.id}_${++_d._numeroClip}.wav';
      _d._clips['$projetId/$relatif'] = await clip.readAsBytes();
    }
    final stocke = s.avecClip(relatif);
    _poser(projetId, stocke);
    return stocke;
  }

  @override
  Future<void> corrigerTexte(String id, String texte) async {
    final s = _trouverSt(id);
    _poser(
        _projetDe(id)!,
        SousTitre(
            id: id,
            debutMs: s.debutMs,
            finMs: s.finMs,
            texte: texte,
            clipAudio: s.clipAudio));
  }

  @override
  Future<void> ajusterTemps(String id, int debutMs, int finMs) async {
    final s = _trouverSt(id);
    if (debutMs < 0 || finMs < debutMs) {
      throw ArgumentError('Bornes invalides : $debutMs-$finMs');
    }
    _poser(
        _projetDe(id)!,
        SousTitre(
            id: id,
            debutMs: debutMs,
            finMs: finMs,
            texte: s.texte,
            clipAudio: s.clipAudio));
  }

  @override
  Future<SousTitre> redicter(String id,
      {required File clip, String? brouillonId, String? texte}) async {
    final s = _trouverSt(id);
    final pid = _projetDe(id)!;
    final relatif = 'clips/${id}_${++_d._numeroClip}.wav';
    _d._clips['$pid/$relatif'] = await clip.readAsBytes();
    if (s.clipAudio != null) _d._clips.remove('$pid/${s.clipAudio}');
    if (brouillonId != null) {
      final b = _d._brouillons.remove(brouillonId);
      if (b != null) _d._clips.remove('${b.$1}/${b.$2}');
    }
    final n = SousTitre(
        id: id,
        debutMs: s.debutMs,
        finMs: s.finMs,
        texte: texte ?? s.texte,
        clipAudio: relatif);
    _poser(pid, n);
    return n;
  }

  @override
  Future<void> retirer(String id) async {
    final pid = _projetDe(id);
    if (pid == null) return;
    final e = _d._trouver(pid);
    e.sousTitres = [
      for (final x in e.sousTitres)
        if (x.id != id) x,
    ];
    e.modifieLe = DateTime.now();
  }

  @override
  File fichierClip(String projetId, String relatif) {
    // Le faux garde les audios en mémoire : on les met à disposition dans un
    // fichier pour la restauration après une annulation.
    final o = _d._clips['$projetId/$relatif'];
    final f = File('${_d.dossierClips(projetId).parent.path}/$relatif');
    if (o != null) {
      f.parent.createSync(recursive: true);
      f.writeAsBytesSync(o);
    }
    return f;
  }

  @override
  Future<void> supprimerClip(String projetId, String relatif) async {
    _d._clips.remove('$projetId/$relatif');
    final f = File('${_d.dossierClips(projetId).parent.path}/$relatif');
    if (f.existsSync()) f.deleteSync();
  }
}
