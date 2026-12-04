import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:formats/formats.dart' show importerProjet;
import 'package:path/path.dart' as p;
import 'package:stockage/stockage.dart';

import 'depot_projets.dart';

/// Vrai si la vidéo référencée est encore là. Une URI `content://` (Android)
/// ne se teste pas par le système de fichiers : on la suppose présente, et
/// c'est le lecteur qui signalera un échec d'ouverture.
typedef ExisteVideo = Future<bool> Function(String source);

Future<bool> existeVideoParDefaut(String source) async {
  if (source.contains('://')) return true;
  return File(source).exists();
}

/// Informations de projet que la base du paquet `stockage` ne porte pas
/// (durée et taille de la vidéo, état exporté). Fichier `meta.json` dans le
/// dossier du projet : il disparaît avec lui à la suppression. Écrit de façon
/// atomique (fichier temporaire puis renommage).
class _Meta {
  const _Meta({
    this.nomVideo,
    this.tailleVideoOctets,
    this.dureeMs,
    this.exporte = false,
  });

  final String? nomVideo;
  final int? tailleVideoOctets;
  final int? dureeMs;
  final bool exporte;

  ReferenceVideo? get reference =>
      nomVideo == null || tailleVideoOctets == null || dureeMs == null
          ? null
          : ReferenceVideo(
              nom: nomVideo!,
              tailleOctets: tailleVideoOctets!,
              dureeMs: dureeMs!);

  _Meta avec({InfosVideo? video, bool? exporte}) => _Meta(
        nomVideo: video?.nom ?? nomVideo,
        tailleVideoOctets: video?.tailleOctets ?? tailleVideoOctets,
        dureeMs: video?.dureeMs ?? dureeMs,
        exporte: exporte ?? this.exporte,
      );

  Map<String, Object?> toJson() => {
        'nomVideo': nomVideo,
        'tailleVideoOctets': tailleVideoOctets,
        'dureeMs': dureeMs,
        'exporte': exporte,
      };

  static _Meta depuis(Object? json) {
    if (json is! Map) return const _Meta();
    return _Meta(
      nomVideo: json['nomVideo'] is String ? json['nomVideo'] as String : null,
      tailleVideoOctets: json['tailleVideoOctets'] is int
          ? json['tailleVideoOctets'] as int
          : null,
      dureeMs: json['dureeMs'] is int ? json['dureeMs'] as int : null,
      exporte: json['exporte'] == true,
    );
  }
}

/// Dépôt de projets sur `packages/stockage` (drift + SQLite).
class DepotProjetsStockage implements DepotProjets {
  DepotProjetsStockage(this._stockage, {ExisteVideo? existeVideo})
      : _existeVideo = existeVideo ?? existeVideoParDefaut;

  final Stockage _stockage;
  final ExisteVideo _existeVideo;
  bool _rapportInitialDonne = false;

  File _fichierMeta(String id) =>
      File(p.join(_stockage.dossierProjet(id).path, 'meta.json'));

  Future<_Meta> _lireMeta(String id) async {
    try {
      final f = _fichierMeta(id);
      if (!await f.exists()) return const _Meta();
      return _Meta.depuis(jsonDecode(await f.readAsString()));
    } on FormatException {
      return const _Meta(); // méta abîmée : on retombe sur l'inconnu
    } on FileSystemException {
      return const _Meta();
    }
  }

  Future<void> _ecrireMeta(String id, _Meta m) async {
    final f = _fichierMeta(id);
    await f.parent.create(recursive: true);
    final tmp = File('${f.path}.tmp');
    final raf = await tmp.open(mode: FileMode.write);
    try {
      await raf.writeString(jsonEncode(m.toJson()));
      await raf.flush();
    } finally {
      await raf.close();
    }
    await tmp.rename(f.path);
  }

  // ----------------------------------------------------------------- reprise

  @override
  Future<RapportRecuperation> recuperer() async {
    // Stockage.ouvrir a déjà repris : la première fois, on rend ce rapport
    // sans refaire le parcours des dossiers.
    final r = _rapportInitialDonne
        ? await _stockage.reprendre()
        : _stockage.rapportReprise;
    _rapportInitialDonne = true;
    return RapportRecuperation(
      dicteesEnAttente: r.brouillons.length,
      clipsOrphelins: r.clipsOrphelins.length,
      clipsManquants: r.clipsManquants.length,
      integriteOk: r.integriteOk,
    );
  }

  // ------------------------------------------------------------------ liste

  Future<ResumeProjet> _resume(Projet pr) async {
    final st = await _stockage.sousTitres(pr.id);
    var fin = 0;
    for (final s in st) {
      if (s.finMs > fin) fin = s.finMs;
    }
    final meta = await _lireMeta(pr.id);
    final chemin = pr.cheminVideo;
    final absente = chemin == null || !await _existeVideo(chemin);
    return ResumeProjet(
      id: pr.id,
      nom: pr.nom,
      langueSource: pr.langueSource,
      langueCible: pr.langueCible,
      dureeMs: meta.dureeMs,
      nombreSousTitres: st.length,
      positionReprisMs: pr.positionReprisMs,
      derniereFinMs: fin,
      modifieLe: pr.modifieLe,
      exporte: meta.exporte,
      videoAReattacher: absente,
    );
  }

  @override
  Future<List<ResumeProjet>> lister() async {
    final projets = await _stockage.projets();
    return [for (final pr in projets) await _resume(pr)];
  }

  // --------------------------------------------------------------- création

  /// Écrit un projet et ses sous-titres ; en cas d'échec, retire ce qui a été
  /// écrit pour ne pas laisser un projet à moitié créé.
  Future<ResumeProjet> _creerComplet({
    required String nom,
    required String langueSource,
    String? langueCible,
    InfosVideo? video,
    required Iterable<(SousTitre, Uint8List?, String?)> sousTitres,
  }) async {
    String? id;
    try {
      final pr = await _stockage.creerProjet(
        nom: nom,
        langueSource: langueSource,
        langueCible: langueCible,
        cheminVideo: video?.source,
      );
      id = pr.id;
      await _ecrireMeta(id, const _Meta().avec(video: video));
      for (final (s, clip, ext) in sousTitres) {
        await _stockage.ajouterSousTitre(id, s,
            clip: clip, extension: ext ?? 'wav');
      }
      return await _resume((await _stockage.projet(id))!);
    } catch (e) {
      if (id != null) {
        try {
          await _stockage.supprimerProjet(id);
        } catch (_) {
          // Le projet incomplet reste visible : mieux que de perdre l'erreur.
        }
      }
      if (e is ErreurDepot) rethrow;
      throw ErreurDepot(CodeErreurDepot.ecriture,
          'Le projet n\'a pas pu être enregistré sur cet appareil ($e).');
    }
  }

  @override
  Future<ResumeProjet> creer(NouveauProjet nouveau) => _creerComplet(
        nom: nouveau.nom,
        langueSource: nouveau.langueSource,
        langueCible: nouveau.langueCible,
        video: nouveau.video,
        sousTitres: [for (final s in nouveau.sousTitres) (s, null, null)],
      );

  // ----------------------------------------------------------------- ouvrir

  @override
  Future<ProjetOuvert> ouvrir(String id) async {
    final pr = await _stockage.projet(id);
    if (pr == null) {
      throw const ErreurDepot(
          CodeErreurDepot.projetIntrouvable, 'Ce projet n\'existe plus.');
    }
    final r = await _resume(pr);
    return ProjetOuvert(
      resume: r,
      cheminVideo: r.videoAReattacher ? null : pr.cheminVideo,
      positionMs: pr.positionReprisMs,
      sousTitres: await _stockage.sousTitres(id),
    );
  }

  // ------------------------------------------------------------ suppression

  @override
  Future<void> supprimer(String id) => _stockage.supprimerProjet(id);

  // ------------------------------------------------------------ fichier projet

  @override
  Future<ProjetEnAttente> lireFichierProjet(Uint8List octets) async =>
      ProjetEnAttente(importerProjet(octets));

  @override
  Future<ResumeProjet> terminerImport(
      ProjetEnAttente attente, InfosVideo video) async {
    final v = verifierVideo(attente.video, video);
    if (!v.identique) {
      throw ErreurDepot(CodeErreurDepot.videoDifferente, v.lignes.join(' '));
    }
    final l = attente.langues;
    final importe = attente.importe;
    return _creerComplet(
      nom: attente.nom,
      langueSource: l.isNotEmpty ? l.first : 'fr',
      langueCible: l.length > 1 ? l[1] : null,
      video: video,
      // Nouveaux identifiants : importer deux fois le même fichier, ou un
      // fichier venu de cet appareil, ne doit jamais entrer en collision. Les
      // temps, eux, restent exactement ceux du fichier.
      sousTitres: [
        for (final s in importe.projet.sousTitres)
          (
            SousTitre(
                id: nouvelId(),
                debutMs: s.debutMs,
                finMs: s.finMs,
                texte: s.texte),
            s.clipAudio == null ? null : importe.clips[s.clipAudio],
            s.clipAudio == null ? null : _extension(s.clipAudio!),
          ),
      ],
    );
  }

  static String _extension(String chemin) {
    final e = p.extension(chemin);
    return e.isEmpty ? 'wav' : e.substring(1);
  }

  // ------------------------------------------------------------ rattachement

  @override
  Future<ReferenceVideo?> referenceVideo(String id) async =>
      (await _lireMeta(id)).reference;

  @override
  Future<void> rattacherVideo(String id, InfosVideo video) async {
    if (await _stockage.projet(id) == null) {
      throw const ErreurDepot(
          CodeErreurDepot.projetIntrouvable, 'Ce projet n\'existe plus.');
    }
    final meta = await _lireMeta(id);
    final v = verifierVideo(meta.reference, video);
    if (!v.identique) {
      throw ErreurDepot(CodeErreurDepot.videoDifferente, v.lignes.join(' '));
    }
    await _ecrireMeta(id, meta.avec(video: video));
    await _stockage.modifierProjet(id, cheminVideo: video.source);
  }

  @override
  Future<void> marquerExporte(String id) async {
    final meta = await _lireMeta(id);
    await _ecrireMeta(id, meta.avec(exporte: true));
  }
}
