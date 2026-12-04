import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:modele/modele.dart';
import 'package:path/path.dart' as p;

import 'base.dart';
import 'fichiers.dart';

/// Projet de sous-titrage. La vidéo est référencée par son chemin, jamais
/// copiée. Aucun champ ne porte de clé d'API.
class Projet {
  const Projet({
    required this.id,
    required this.nom,
    required this.langueSource,
    this.langueCible,
    this.cheminVideo,
    this.positionReprisMs = 0,
    required this.creeLe,
    required this.modifieLe,
  });

  final String id;
  final String nom;
  final String langueSource;
  final String? langueCible;
  final String? cheminVideo;
  final int positionReprisMs;
  final DateTime creeLe;
  final DateTime modifieLe;

  @override
  String toString() => 'Projet($id, "$nom", $langueSource->$langueCible)';
}

/// Dictée enregistrée sur le disque mais pas encore validée en sous-titre.
class Brouillon {
  const Brouillon({
    required this.id,
    required this.projetId,
    required this.clipAudio,
    this.debutMs,
    this.finMs,
    this.texte,
    required this.creeLe,
  });

  final String id;
  final String projetId;

  /// Chemin du clip, relatif au dossier du projet.
  final String clipAudio;
  final int? debutMs;
  final int? finMs;
  final String? texte;
  final DateTime creeLe;
}

/// Ce que la reprise au démarrage a trouvé et réparé.
class RapportReprise {
  const RapportReprise({
    this.temporairesSupprimes = const [],
    this.clipsOrphelins = const [],
    this.clipsManquants = const [],
    this.brouillons = const [],
    this.dossiersSansProjet = const [],
    this.integriteOk = true,
  });

  /// Fichiers `.tmp` d'écritures interrompues, supprimés.
  final List<String> temporairesSupprimes;

  /// Clips présents sur le disque mais référencés par aucun sous-titre ni
  /// brouillon (arrêt entre l'écriture du clip et celle de la base). Jamais
  /// supprimés automatiquement : voir [Stockage.adopterOrphelins].
  final List<ClipOrphelin> clipsOrphelins;

  /// Sous-titres dont le clip référencé est introuvable (id du sous-titre).
  final List<String> clipsManquants;

  /// Dictées en attente de validation, à reprendre.
  final List<Brouillon> brouillons;

  /// Dossiers de projet sans ligne en base (projet supprimé à moitié).
  final List<String> dossiersSansProjet;

  /// Résultat de `PRAGMA integrity_check`.
  final bool integriteOk;

  bool get propre =>
      clipsOrphelins.isEmpty &&
      clipsManquants.isEmpty &&
      brouillons.isEmpty &&
      dossiersSansProjet.isEmpty &&
      integriteOk;
}

class ClipOrphelin {
  const ClipOrphelin(this.projetId, this.clipAudio);
  final String projetId;
  final String clipAudio;
  @override
  String toString() => 'ClipOrphelin($projetId, $clipAudio)';
}

final RegExp _idValide = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

String _verifierId(String id, String quoi) {
  if (!_idValide.hasMatch(id)) {
    throw ArgumentError('Identifiant de $quoi invalide : "$id"');
  }
  return id;
}

/// Identifiant aléatoire sûr pour un nom de fichier.
String nouvelId() {
  final r = Random.secure();
  return List.generate(16, (_) => r.nextInt(16).toRadixString(16)).join();
}

/// Point d'entrée du stockage local.
///
/// Organisation sur le disque, sous [racine] :
/// ```
/// dictasub.db                    base SQLite (WAL)
/// projets/<idProjet>/clips/...   clips audio dictés
/// ```
/// Chaque modification est validée immédiatement en transaction. Un clip est
/// toujours écrit (fichier temporaire, synchronisation, renommage) AVANT
/// l'enregistrement en base du sous-titre ou du brouillon qui le référence.
class Stockage {
  Stockage._(this.racine, this._base, this.rapportReprise);

  final Directory racine;
  final BaseDictaSub _base;

  /// Rapport de la reprise faite à l'ouverture.
  RapportReprise rapportReprise;

  /// Ouvre le stockage sous [racine] (créé au besoin) et reprend les
  /// écritures interrompues. [versionCible] ne sert qu'aux tests de migration.
  static Future<Stockage> ouvrir(Directory racine,
      {int? versionCible, List<EtapeMigration>? etapes}) async {
    await racine.create(recursive: true);
    final base = BaseDictaSub.fichier(
      File(p.join(racine.path, 'dictasub.db')),
      versionCible: versionCible ?? versionSchema,
      etapes: etapes,
    );
    try {
      // Force l'ouverture et les migrations.
      await base.customSelect('SELECT 1').get();
    } catch (_) {
      await base.close();
      rethrow;
    }
    final s = Stockage._(racine, base, const RapportReprise());
    s.rapportReprise = await s.reprendre();
    return s;
  }

  Future<void> fermer() => _base.close();

  int _maintenant() => DateTime.now().millisecondsSinceEpoch;

  // ---------------------------------------------------------------- fichiers

  Directory dossierProjet(String projetId) => Directory(
      p.join(racine.path, 'projets', _verifierId(projetId, 'projet')));

  /// Fichier d'un clip à partir de son chemin relatif au projet.
  File fichierClip(String projetId, String clipRelatif) => File(
      p.join(dossierProjet(projetId).path, verifierCheminRelatif(clipRelatif)));

  Future<String> _ecrireClip(
    String projetId,
    String idBase,
    String extension, {
    Uint8List? octets,
    File? source,
  }) async {
    if ((octets == null) == (source == null)) {
      throw ArgumentError('Donner soit les octets, soit le fichier source.');
    }
    final ext = extension.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    final nom = '${_verifierId(idBase, 'clip')}_${_maintenant()}'
        '${ext.isEmpty ? '' : '.$ext'}';
    final relatif = cheminRelatifClip(nom);
    final fichier = fichierClip(projetId, relatif);
    if (octets != null) {
      await ecrireAtomique(fichier, octets);
    } else {
      await copierAtomique(source!, fichier);
    }
    return relatif;
  }

  Future<void> _supprimerFichier(String projetId, String? relatif) async {
    if (relatif == null) return;
    try {
      final f = fichierClip(projetId, relatif);
      if (await f.exists()) await f.delete();
    } on FileSystemException {
      // Restera un orphelin, signalé à la prochaine reprise.
    }
  }

  // ------------------------------------------------------------------ projets

  Future<Projet> creerProjet({
    String? id,
    required String nom,
    required String langueSource,
    String? langueCible,
    String? cheminVideo,
  }) async {
    final idProjet = _verifierId(id ?? nouvelId(), 'projet');
    final t = _maintenant();
    await _base.into(_base.projets).insert(ProjetsCompanion.insert(
          id: idProjet,
          nom: nom,
          langueSource: langueSource,
          langueCible: Value(langueCible),
          cheminVideo: Value(cheminVideo),
          creeLeMs: t,
          modifieLeMs: t,
        ));
    await dossierProjet(idProjet).create(recursive: true);
    return (await projet(idProjet))!;
  }

  Projet _versProjet(LigneProjet l) => Projet(
        id: l.id,
        nom: l.nom,
        langueSource: l.langueSource,
        langueCible: l.langueCible,
        cheminVideo: l.cheminVideo,
        positionReprisMs: l.positionReprisMs,
        creeLe: DateTime.fromMillisecondsSinceEpoch(l.creeLeMs),
        modifieLe: DateTime.fromMillisecondsSinceEpoch(l.modifieLeMs),
      );

  Future<Projet?> projet(String id) async {
    final l = await (_base.select(_base.projets)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return l == null ? null : _versProjet(l);
  }

  /// Projets, du plus récemment modifié au plus ancien.
  Future<List<Projet>> projets() async {
    final l = await (_base.select(_base.projets)
          ..orderBy([(t) => OrderingTerm.desc(t.modifieLeMs)]))
        .get();
    return l.map(_versProjet).toList();
  }

  /// Met à jour les champs donnés (les autres restent inchangés).
  /// Pour effacer `langueCible` ou `cheminVideo`, passer une chaîne vide.
  Future<void> modifierProjet(
    String id, {
    String? nom,
    String? langueSource,
    String? langueCible,
    String? cheminVideo,
  }) async {
    await (_base.update(_base.projets)..where((t) => t.id.equals(id))).write(
      ProjetsCompanion(
        nom: Value.absentIfNull(nom),
        langueSource: Value.absentIfNull(langueSource),
        langueCible: langueCible == null
            ? const Value.absent()
            : Value(langueCible.isEmpty ? null : langueCible),
        cheminVideo: cheminVideo == null
            ? const Value.absent()
            : Value(cheminVideo.isEmpty ? null : cheminVideo),
        modifieLeMs: Value(_maintenant()),
      ),
    );
  }

  /// Enregistre la position de reprise de la lecture (peut être appelée
  /// souvent ; ne touche pas à la date de modification du projet).
  Future<void> enregistrerPosition(String projetId, int positionMs) async {
    await (_base.update(_base.projets)..where((t) => t.id.equals(projetId)))
        .write(ProjetsCompanion(positionReprisMs: Value(max(0, positionMs))));
  }

  /// Supprime le projet, ses sous-titres et ses clips. La vidéo, qui n'est
  /// que référencée, n'est jamais touchée.
  Future<void> supprimerProjet(String id) async {
    await (_base.delete(_base.projets)..where((t) => t.id.equals(id))).go();
    final d = dossierProjet(id);
    if (await d.exists()) await d.delete(recursive: true);
  }

  // -------------------------------------------------------------- sous-titres

  SousTitre _versSousTitre(LigneSousTitre l) => SousTitre(
        id: l.id,
        debutMs: l.debutMs,
        finMs: l.finMs,
        texte: l.texte,
        clipAudio: l.clipAudio,
      );

  /// Sous-titres du projet, triés par début puis par fin.
  Future<List<SousTitre>> sousTitres(String projetId) async {
    final l = await (_base.select(_base.sousTitres)
          ..where((t) => t.projetId.equals(projetId))
          ..orderBy([
            (t) => OrderingTerm.asc(t.debutMs),
            (t) => OrderingTerm.asc(t.finMs),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .get();
    return l.map(_versSousTitre).toList();
  }

  Future<SousTitre?> sousTitre(String id) async {
    final l = await (_base.select(_base.sousTitres)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return l == null ? null : _versSousTitre(l);
  }

  /// Ajoute un sous-titre. Si [clip] (ou [clipSource]) est donné, le clip est
  /// d'abord écrit sur le disque, puis le sous-titre est enregistré en une
  /// transaction. Quand le futur se termine, tout est sur le disque.
  /// Retourne le sous-titre tel que stocké (avec le chemin du clip).
  Future<SousTitre> ajouterSousTitre(
    String projetId,
    SousTitre sousTitre, {
    Uint8List? clip,
    File? clipSource,
    String extension = 'wav',
  }) async {
    _verifierId(sousTitre.id, 'sous-titre');
    var stocke = sousTitre;
    String? nouveauClip;
    if (clip != null || clipSource != null) {
      nouveauClip = await _ecrireClip(projetId, sousTitre.id, extension,
          octets: clip, source: clipSource);
      stocke = sousTitre.avecClip(nouveauClip);
    }
    try {
      await _base.transaction(() async {
        await _inserer(projetId, stocke);
        await _toucherProjet(projetId);
      });
    } catch (_) {
      await _supprimerFichier(projetId, nouveauClip);
      rethrow;
    }
    return stocke;
  }

  Future<void> _inserer(String projetId, SousTitre s) =>
      _base.into(_base.sousTitres).insert(SousTitresCompanion.insert(
            id: s.id,
            projetId: projetId,
            debutMs: s.debutMs,
            finMs: s.finMs,
            texte: s.texte,
            clipAudio: Value(s.clipAudio),
            modifieLeMs: _maintenant(),
          ));

  Future<void> _toucherProjet(String projetId) =>
      (_base.update(_base.projets)..where((t) => t.id.equals(projetId)))
          .write(ProjetsCompanion(modifieLeMs: Value(_maintenant())));

  /// Corrige le texte. Les temps ne changent jamais ici.
  Future<void> modifierTexte(String id, String texte) async {
    await _base.transaction(() async {
      final l = await _ligneSousTitre(id);
      await (_base.update(_base.sousTitres)..where((t) => t.id.equals(id)))
          .write(SousTitresCompanion(
        texte: Value(texte),
        modifieLeMs: Value(_maintenant()),
      ));
      await _toucherProjet(l.projetId);
    });
  }

  /// Ajuste explicitement les bornes (réglage manuel, EF9/EF10).
  Future<void> modifierTemps(String id, {int? debutMs, int? finMs}) async {
    await _base.transaction(() async {
      final l = await _ligneSousTitre(id);
      final d = debutMs ?? l.debutMs;
      final f = finMs ?? l.finMs;
      if (d < 0 || f < d) {
        throw ArgumentError('Bornes invalides : $d-$f');
      }
      await (_base.update(_base.sousTitres)..where((t) => t.id.equals(id)))
          .write(SousTitresCompanion(
        debutMs: Value(d),
        finMs: Value(f),
        modifieLeMs: Value(_maintenant()),
      ));
      await _toucherProjet(l.projetId);
    });
  }

  /// Redictée : remplace le clip (et le texte s'il est donné) en gardant les
  /// temps du sous-titre. Le nouveau clip est écrit avant la base ; l'ancien
  /// n'est supprimé qu'après validation.
  Future<SousTitre> redicter(
    String id, {
    Uint8List? clip,
    File? clipSource,
    String extension = 'wav',
    String? texte,
  }) async {
    final avant = await _ligneSousTitre(id);
    final nouveau = await _ecrireClip(avant.projetId, id, extension,
        octets: clip, source: clipSource);
    try {
      await _base.transaction(() async {
        await (_base.update(_base.sousTitres)..where((t) => t.id.equals(id)))
            .write(SousTitresCompanion(
          clipAudio: Value(nouveau),
          texte: Value.absentIfNull(texte),
          modifieLeMs: Value(_maintenant()),
        ));
        await _toucherProjet(avant.projetId);
      });
    } catch (_) {
      await _supprimerFichier(avant.projetId, nouveau);
      rethrow;
    }
    await _supprimerFichier(avant.projetId, avant.clipAudio);
    return (await sousTitre(id))!;
  }

  /// Supprime le sous-titre ; son clip aussi, sauf si [garderClip] est vrai.
  Future<void> supprimerSousTitre(String id, {bool garderClip = false}) async {
    final l = await _ligneSousTitre(id);
    await _base.transaction(() async {
      await (_base.delete(_base.sousTitres)..where((t) => t.id.equals(id)))
          .go();
      await _toucherProjet(l.projetId);
    });
    if (!garderClip) await _supprimerFichier(l.projetId, l.clipAudio);
  }

  Future<LigneSousTitre> _ligneSousTitre(String id) async {
    final l = await (_base.select(_base.sousTitres)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (l == null) throw StateError('Sous-titre introuvable : $id');
    return l;
  }

  // --------------------------------------------------------------- brouillons

  Brouillon _versBrouillon(LigneBrouillon l) => Brouillon(
        id: l.id,
        projetId: l.projetId,
        clipAudio: l.clipAudio,
        debutMs: l.debutMs,
        finMs: l.finMs,
        texte: l.texte,
        creeLe: DateTime.fromMillisecondsSinceEpoch(l.creeLeMs),
      );

  /// Enregistre tout de suite une dictée : clip sur le disque, puis ligne de
  /// brouillon. À appeler dès la fin de la dictée, avant la transcription,
  /// pour qu'aucune dictée ne se perde (coupure réseau, fermeture forcée).
  Future<Brouillon> creerBrouillon(
    String projetId, {
    String? id,
    Uint8List? clip,
    File? clipSource,
    String extension = 'wav',
    int? debutMs,
    int? finMs,
    String? texte,
  }) async {
    final idB = _verifierId(id ?? nouvelId(), 'brouillon');
    final relatif = await _ecrireClip(projetId, idB, extension,
        octets: clip, source: clipSource);
    try {
      await _base.into(_base.brouillons).insert(BrouillonsCompanion.insert(
            id: idB,
            projetId: projetId,
            clipAudio: relatif,
            debutMs: Value(debutMs),
            finMs: Value(finMs),
            texte: Value(texte),
            creeLeMs: _maintenant(),
          ));
    } catch (_) {
      await _supprimerFichier(projetId, relatif);
      rethrow;
    }
    return (await brouillon(idB))!;
  }

  Future<Brouillon?> brouillon(String id) async {
    final l = await (_base.select(_base.brouillons)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return l == null ? null : _versBrouillon(l);
  }

  Future<List<Brouillon>> brouillons({String? projetId}) async {
    final q = _base.select(_base.brouillons)
      ..orderBy([(t) => OrderingTerm.asc(t.creeLeMs)]);
    if (projetId != null) q.where((t) => t.projetId.equals(projetId));
    return (await q.get()).map(_versBrouillon).toList();
  }

  /// Complète un brouillon (bornes connues, texte partiel obtenu).
  Future<void> mettreAJourBrouillon(
    String id, {
    int? debutMs,
    int? finMs,
    String? texte,
  }) async {
    await (_base.update(_base.brouillons)..where((t) => t.id.equals(id)))
        .write(BrouillonsCompanion(
      debutMs: Value.absentIfNull(debutMs),
      finMs: Value.absentIfNull(finMs),
      texte: Value.absentIfNull(texte),
    ));
  }

  /// Valide un brouillon : en une seule transaction, crée le sous-titre (avec
  /// le clip déjà sur le disque) et supprime le brouillon. Les bornes
  /// viennent du passage écouté ([debutMs]/[finMs] ou celles du brouillon).
  Future<SousTitre> validerBrouillon(
    String brouillonId, {
    required String texte,
    int? debutMs,
    int? finMs,
    String? sousTitreId,
  }) async {
    return _base.transaction(() async {
      final b = await (_base.select(_base.brouillons)
            ..where((t) => t.id.equals(brouillonId)))
          .getSingleOrNull();
      if (b == null) throw StateError('Brouillon introuvable : $brouillonId');
      final d = debutMs ?? b.debutMs;
      final f = finMs ?? b.finMs;
      if (d == null || f == null) {
        throw StateError('Bornes inconnues pour le brouillon $brouillonId.');
      }
      final s = SousTitre(
        id: _verifierId(sousTitreId ?? brouillonId, 'sous-titre'),
        debutMs: d,
        finMs: f,
        texte: texte,
        clipAudio: b.clipAudio,
      );
      await _inserer(b.projetId, s);
      await (_base.delete(_base.brouillons)
            ..where((t) => t.id.equals(brouillonId)))
          .go();
      await _toucherProjet(b.projetId);
      return s;
    });
  }

  /// Abandonne un brouillon et supprime son clip.
  Future<void> abandonnerBrouillon(String id) async {
    final b = await (_base.select(_base.brouillons)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (b == null) return;
    await (_base.delete(_base.brouillons)..where((t) => t.id.equals(id))).go();
    await _supprimerFichier(b.projetId, b.clipAudio);
  }

  // ------------------------------------------------------------------- reprise

  /// Détecte et répare les écritures interrompues. Appelée à l'ouverture ;
  /// peut être rappelée. Ne supprime que les fichiers `.tmp` : un clip
  /// orphelin est de l'audio dicté, il est signalé, jamais effacé.
  Future<RapportReprise> reprendre() async {
    final temporaires = <String>[];
    final orphelins = <ClipOrphelin>[];
    final manquants = <String>[];
    final sansProjet = <String>[];

    final projetsConnus = {
      for (final l in await _base.select(_base.projets).get()) l.id
    };
    final racineProjets = Directory(p.join(racine.path, 'projets'));
    if (await racineProjets.exists()) {
      await for (final d in racineProjets.list(followLinks: false)) {
        if (d is! Directory) continue;
        final idProjet = p.basename(d.path);
        if (!projetsConnus.contains(idProjet)) {
          sansProjet.add(idProjet);
          continue;
        }
        final dossierClips = Directory(p.join(d.path, 'clips'));
        if (!await dossierClips.exists()) continue;
        final references = await _clipsReferences(idProjet);
        await for (final f in dossierClips.list(followLinks: false)) {
          if (f is! File) continue;
          final nom = p.basename(f.path);
          if (nom.endsWith(suffixeTemporaire)) {
            await f.delete();
            temporaires.add('$idProjet/clips/$nom');
          } else if (!references.contains(cheminRelatifClip(nom))) {
            orphelins.add(ClipOrphelin(idProjet, cheminRelatifClip(nom)));
          }
        }
      }
    }

    final avecClip = await (_base.select(_base.sousTitres)
          ..where((t) => t.clipAudio.isNotNull()))
        .get();
    for (final l in avecClip) {
      if (!await fichierClip(l.projetId, l.clipAudio!).exists()) {
        manquants.add(l.id);
      }
    }

    final controle = await _base.customSelect('PRAGMA integrity_check').get();
    final integre =
        controle.length == 1 && controle.first.data.values.first == 'ok';

    return RapportReprise(
      temporairesSupprimes: temporaires,
      clipsOrphelins: orphelins,
      clipsManquants: manquants,
      brouillons: await brouillons(),
      dossiersSansProjet: sansProjet,
      integriteOk: integre,
    );
  }

  Future<Set<String>> _clipsReferences(String projetId) async {
    final s = await (_base.select(_base.sousTitres)
          ..where((t) => t.projetId.equals(projetId) & t.clipAudio.isNotNull()))
        .get();
    final b = await (_base.select(_base.brouillons)
          ..where((t) => t.projetId.equals(projetId)))
        .get();
    return {...s.map((l) => l.clipAudio!), ...b.map((l) => l.clipAudio)};
  }

  /// Transforme les clips orphelins en brouillons (bornes et texte inconnus)
  /// pour que l'utilisateur puisse les réécouter et les retranscrire.
  /// Retourne les brouillons créés.
  Future<List<Brouillon>> adopterOrphelins() async {
    final rapport = await reprendre();
    final crees = <Brouillon>[];
    for (final o in rapport.clipsOrphelins) {
      final idB = nouvelId();
      await _base.into(_base.brouillons).insert(BrouillonsCompanion.insert(
            id: idB,
            projetId: o.projetId,
            clipAudio: o.clipAudio,
            creeLeMs: _maintenant(),
          ));
      crees.add((await brouillon(idB))!);
    }
    rapportReprise = await reprendre();
    return crees;
  }

  /// Contrôle de cohérence : clés étrangères et intégrité SQLite.
  Future<bool> verifierCoherence() async {
    final i = await _base.customSelect('PRAGMA integrity_check').get();
    final fk = await _base.customSelect('PRAGMA foreign_key_check').get();
    return i.length == 1 && i.first.data.values.first == 'ok' && fk.isEmpty;
  }

  /// Version du schéma de la base ouverte (`PRAGMA user_version`).
  Future<int> versionBase() async {
    final r = await _base.customSelect('PRAGMA user_version').getSingle();
    return r.data.values.first as int;
  }

  /// Noms de toutes les colonnes de toutes les tables (pour les tests : aucune
  /// clé d'API ne doit y figurer).
  Future<List<String>> nomsDeColonnes() async {
    final tables = await _base
        .customSelect(
            "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'")
        .get();
    final noms = <String>[];
    for (final t in tables) {
      final cols = await _base
          .customSelect('PRAGMA table_info(${t.data['name']})')
          .get();
      noms.addAll(cols.map((c) => c.data['name'] as String));
    }
    return noms;
  }
}
