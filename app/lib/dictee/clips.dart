import 'dart:io';
import 'dart:typed_data';

import 'decoupe_silences.dart';
import 'wav.dart';

/// Un clip de dictée enregistré sur le disque.
///
/// Le clip original (`.brut.wav`) n'est jamais modifié ni supprimé par la
/// découpe : le clip nettoyé (`.wav`) est écrit à côté, puis renommé
/// seulement quand il est complet.
class ClipDictee {
  const ClipDictee({
    required this.id,
    required this.cheminOriginal,
    required this.dureeOriginale,
    this.cheminNettoye,
    this.duree,
    this.voixDetectee = true,
    this.recupere = false,
  });

  final String id;
  final String cheminOriginal;
  final Duration dureeOriginale;

  /// Clip sans silences aux extrémités (copie intégrale s'il n'y avait rien à
  /// couper), ou null si le nettoyage a échoué : l'original sert alors.
  final String? cheminNettoye;

  /// Durée du clip nettoyé, si présent.
  final Duration? duree;

  /// Faux si aucun passage parlé n'a été détecté (clip silencieux).
  final bool voixDetectee;

  /// Vrai si le clip a été retrouvé après une fermeture forcée.
  final bool recupere;

  /// Fichier à transcrire : le clip nettoyé s'il existe, sinon l'original.
  String get cheminUtile => cheminNettoye ?? cheminOriginal;

  Duration get dureeUtile => duree ?? dureeOriginale;
}

/// Clip en cours d'écriture : fichier partiel, pas encore présenté comme
/// complet.
class ClipEnCours {
  ClipEnCours._(this.id, this._partiel, this._ecrivain, this._dossier);

  final String id;
  final File _partiel;
  final EcrivainWav _ecrivain;
  final DossierClips _dossier;

  Duration get duree => _ecrivain.duree;

  /// Écrit un bloc PCM 16 bits sur le disque.
  Future<void> ecrire(Uint8List bloc) => _ecrivain.ecrire(bloc);

  Future<ClipDictee> terminer() => _dossier._terminer(this);

  /// Ferme et supprime le fichier partiel (clip volontairement écarté).
  Future<void> ecarter() async {
    await _ecrivain.abandonner();
    if (await _partiel.exists()) await _partiel.delete();
  }
}

/// Dossier de clips d'un projet : écriture atomique (fichier temporaire puis
/// renommage), nettoyage des silences et récupération après fermeture forcée.
class DossierClips {
  DossierClips(
    this.dossier, {
    this.parametres = const ParametresDecoupe(),
    String Function()? genererId,
  }) : _genererId = genererId ?? _idParDefaut;

  final Directory dossier;
  final ParametresDecoupe parametres;
  final String Function() _genererId;

  static const _extPartiel = '.partiel';
  static const _extBrut = '.brut.wav';
  static const _extNettoye = '.wav';

  static String _idParDefaut() =>
      'dictee-${DateTime.now().microsecondsSinceEpoch}';

  File _fichier(String id, String suffixe) =>
      File('${dossier.path}${Platform.pathSeparator}$id$suffixe');

  /// Ouvre un nouveau clip : l'audio est écrit dans un fichier `.partiel`.
  Future<ClipEnCours> ouvrir() async {
    await dossier.create(recursive: true);
    final id = _genererId();
    final partiel = _fichier(id, '$_extBrut$_extPartiel');
    final ecrivain = await EcrivainWav.ouvrir(partiel);
    return ClipEnCours._(id, partiel, ecrivain, this);
  }

  Future<ClipDictee> _terminer(ClipEnCours clip) async {
    await clip._ecrivain.terminer();
    final brut = _fichier(clip.id, _extBrut);
    // Renommage atomique : le clip n'apparaît « complet » qu'ici.
    await clip._partiel.rename(brut.path);
    return nettoyer(clip.id);
  }

  /// Produit le clip nettoyé d'un original complet. L'original n'est jamais
  /// modifié ; en cas d'échec, le clip original reste utilisable.
  Future<ClipDictee> nettoyer(String id, {bool recupere = false}) async {
    final brut = _fichier(id, _extBrut);
    final audio = await lireWav(brut);
    final dureeOriginale = audio.duree;
    try {
      final resultat = analyserSilences(
        audio.echantillons,
        audio.frequence,
        parametres,
      );
      // Le clip nettoyé est toujours produit (copie intégrale s'il n'y a rien
      // à couper ou aucune voix) : sa présence signifie « traitement terminé ».
      final gardes = resultat.modifieLeClip
          ? appliquerDecoupe(audio.echantillons, resultat)
          : audio.echantillons;
      final partiel = _fichier(id, '$_extNettoye$_extPartiel');
      final final_ = _fichier(id, _extNettoye);
      final raf = await partiel.open(mode: FileMode.write);
      try {
        await raf.writeFrom(encoderWav(gardes, frequence: audio.frequence));
        await raf.flush();
      } finally {
        await raf.close();
      }
      await partiel.rename(final_.path);
      return ClipDictee(
        id: id,
        cheminOriginal: brut.path,
        dureeOriginale: dureeOriginale,
        cheminNettoye: final_.path,
        duree: dureeDepuisEchantillons(gardes.length, audio.frequence),
        voixDetectee: resultat.voixDetectee,
        recupere: recupere,
      );
    } catch (_) {
      // Nettoyage raté : on garde l'original, qui est intact.
      final partiel = _fichier(id, '$_extNettoye$_extPartiel');
      if (await partiel.exists()) await partiel.delete();
      return ClipDictee(
        id: id,
        cheminOriginal: brut.path,
        dureeOriginale: dureeOriginale,
        recupere: recupere,
      );
    }
  }

  /// À appeler au démarrage : retrouve les clips laissés par une fermeture
  /// forcée. Les enregistrements interrompus sont réparés (en-tête recalculé
  /// d'après la taille du fichier) puis présentés comme clips complets ; les
  /// nettoyages interrompus sont refaits ou abandonnés.
  Future<List<ClipDictee>> recuperer() async {
    if (!await dossier.exists()) return const [];
    final trouves = <ClipDictee>[];
    final fichiers = await dossier
        .list()
        .where((e) => e is File)
        .cast<File>()
        .toList();
    final noms = {for (final f in fichiers) f.uri.pathSegments.last: f};

    for (final entree in noms.entries) {
      final nom = entree.key;
      if (nom.endsWith('$_extNettoye$_extPartiel') &&
          !nom.endsWith('$_extBrut$_extPartiel')) {
        // Nettoyage interrompu : l'original existe, on le refera plus bas.
        await entree.value.delete();
      }
    }
    for (final entree in noms.entries) {
      final nom = entree.key;
      if (nom.endsWith('$_extBrut$_extPartiel')) {
        final id = nom.substring(
          0,
          nom.length - '$_extBrut$_extPartiel'.length,
        );
        final duree = await reparerWav(entree.value);
        if (duree == null) {
          await entree.value.delete();
          continue;
        }
        final brut = _fichier(id, _extBrut);
        await entree.value.rename(brut.path);
        trouves.add(await nettoyer(id, recupere: true));
      }
    }
    for (final nom in noms.keys) {
      if (nom.endsWith(_extBrut)) {
        final id = nom.substring(0, nom.length - _extBrut.length);
        final dejaTraite = trouves.any((c) => c.id == id);
        if (!dejaTraite && !noms.containsKey('$id$_extNettoye')) {
          trouves.add(await nettoyer(id, recupere: true));
        }
      }
    }
    return trouves;
  }
}
