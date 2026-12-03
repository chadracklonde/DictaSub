import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:modele/modele.dart';

/// Version du format de fichier projet écrite par cette version du paquet.
const int versionFormatProjet = 1;

/// Nom de l'entrée JSON dans l'archive.
const String nomEntreeProjet = 'projet.json';

/// Dossier des clips audio dans l'archive.
const String dossierClips = 'clips/';

const String _marqueur = 'dictasub-projet';

/// Empreinte légère de la vidéo d'origine, qui n'est jamais dans le fichier
/// projet. Sert à vérifier, sur l'autre appareil, qu'on ré-associe la même
/// vidéo (EF24).
class ReferenceVideo {
  const ReferenceVideo({
    required this.nom,
    required this.tailleOctets,
    required this.dureeMs,
  });

  /// Nom du fichier à l'export. Indicatif : il peut changer d'un appareil à
  /// l'autre, il n'entre donc pas dans la vérification.
  final String nom;
  final int tailleOctets;
  final int dureeMs;

  /// Liste ce qui diffère de [autre] (vide si c'est la même vidéo). La taille
  /// doit être identique et la durée proche à [toleranceDureeMs] près
  /// (les lecteurs arrondissent différemment).
  List<String> differences(ReferenceVideo autre, {int toleranceDureeMs = 500}) {
    final d = <String>[];
    if (tailleOctets != autre.tailleOctets) {
      d.add('taille : ${autre.tailleOctets} octets au lieu de $tailleOctets');
    }
    if ((dureeMs - autre.dureeMs).abs() > toleranceDureeMs) {
      d.add('durée : ${autre.dureeMs} ms au lieu de $dureeMs ms');
    }
    return d;
  }

  bool estLaMemeVideo(ReferenceVideo autre, {int toleranceDureeMs = 500}) =>
      differences(autre, toleranceDureeMs: toleranceDureeMs).isEmpty;

  Map<String, Object?> toJson() =>
      {'nom': nom, 'tailleOctets': tailleOctets, 'dureeMs': dureeMs};

  @override
  bool operator ==(Object other) =>
      other is ReferenceVideo &&
      other.nom == nom &&
      other.tailleOctets == tailleOctets &&
      other.dureeMs == dureeMs;

  @override
  int get hashCode => Object.hash(nom, tailleOctets, dureeMs);
}

/// Contenu d'un fichier projet, hors clips audio.
class ProjetDictaSub {
  const ProjetDictaSub({
    required this.nom,
    this.langues = const [],
    this.sousTitres = const [],
    this.video,
  });

  final String nom;

  /// Codes de langue (`fr`, `sw`...), dans l'ordre choisi par l'appelant.
  final List<String> langues;
  final List<SousTitre> sousTitres;

  /// Référence de la vidéo, sans la vidéo elle-même.
  final ReferenceVideo? video;
}

/// Projet relu depuis une archive, avec les clips en mémoire.
class ProjetImporte {
  const ProjetImporte({
    required this.projet,
    required this.clips,
    required this.versionFichier,
  });

  final ProjetDictaSub projet;

  /// Clips audio par chemin relatif (celui de [SousTitre.clipAudio]).
  /// Chemins déjà vérifiés : sûrs à joindre à un dossier de travail.
  final Map<String, Uint8List> clips;
  final int versionFichier;
}

enum CodeErreurProjet {
  archiveIllisible,
  projetAbsent,
  jsonInvalide,
  formatInconnu,
  versionNonSupportee,
  champInvalide,
  cheminDangereux,
  entreeInattendue,
  tropVolumineux,
  clipManquant,
  integriteClip,
}

/// Échec de lecture d'un fichier projet. Rien n'est renvoyé à moitié : soit
/// le projet est entièrement valide, soit cette erreur est levée.
class ErreurProjet implements Exception {
  const ErreurProjet(this.code, this.message);
  final CodeErreurProjet code;
  final String message;

  @override
  String toString() => 'ErreurProjet(${code.name}) : $message';
}

/// Vrai si [chemin] est un chemin relatif sans danger : pas absolu, pas de
/// `..` ni `.`, pas de `\`, pas de lettre de lecteur, pas de segment vide,
/// pas de caractère de contrôle.
bool cheminRelatifSur(String chemin) {
  if (chemin.isEmpty || chemin.length > 255) return false;
  if (chemin.startsWith('/') || chemin.contains('\\')) return false;
  if (chemin.contains(':')) return false;
  if (chemin.runes.any((r) => r < 0x20 || r == 0x7f)) return false;
  for (final seg in chemin.split('/')) {
    if (seg.isEmpty || seg == '.' || seg == '..') return false;
    if (seg.trim() != seg || seg.endsWith('.')) return false;
  }
  return true;
}

/// Écrit l'archive zip du projet : `projet.json` plus `clips/<chemin>`.
///
/// [clips] associe le chemin relatif (celui de [SousTitre.clipAudio]) aux
/// octets du clip dicté. Tout clip référencé par un sous-titre doit s'y
/// trouver. Ne contient ni la vidéo ni aucune clé d'accès : seuls les champs
/// de [ProjetDictaSub] sont écrits.
///
/// Lève [ArgumentError] si un chemin est dangereux ou un clip manque.
Uint8List exporterProjet(ProjetDictaSub projet, Map<String, Uint8List> clips) {
  for (final c in clips.keys) {
    if (!cheminRelatifSur(c)) {
      throw ArgumentError.value(c, 'clips', 'chemin de clip dangereux');
    }
  }
  for (final s in projet.sousTitres) {
    final c = s.clipAudio;
    if (c == null) continue;
    if (!cheminRelatifSur(c)) {
      throw ArgumentError.value(c, 'clipAudio', 'chemin de clip dangereux');
    }
    if (!clips.containsKey(c)) {
      throw ArgumentError.value(c, 'clips', 'clip référencé mais absent');
    }
  }

  final manifeste = {
    'format': _marqueur,
    'version': versionFormatProjet,
    'nom': projet.nom,
    'langues': projet.langues,
    if (projet.video != null) 'video': projet.video!.toJson(),
    'sousTitres': [
      for (final s in projet.sousTitres)
        {
          'id': s.id,
          'debutMs': s.debutMs,
          'finMs': s.finMs,
          'texte': s.texte,
          if (s.clipAudio != null) 'clip': s.clipAudio,
        },
    ],
    'clips': [
      for (final e in clips.entries)
        {
          'chemin': e.key,
          'tailleOctets': e.value.length,
          'sha256': sha256.convert(e.value).toString(),
        },
    ],
  };

  final archive = Archive();
  final json =
      utf8.encode(const JsonEncoder.withIndent('  ').convert(manifeste));
  archive.addFile(ArchiveFile(nomEntreeProjet, json.length, json));
  for (final e in clips.entries) {
    archive
        .addFile(ArchiveFile('$dossierClips${e.key}', e.value.length, e.value));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

/// Lit une archive projet.
///
/// Vérifie dans l'ordre : lisibilité du zip, noms d'entrées (zip slip :
/// absolu, `..`, `\`, lien symbolique, doublon, entrée hors `projet.json` et
/// `clips/`), taille décompressée ([tailleMaxOctets]), JSON, format et
/// version, champs, présence et empreinte SHA-256 de chaque clip.
/// Lève [ErreurProjet] au premier problème ; rien n'est écrit sur disque.
ProjetImporte importerProjet(
  Uint8List octets, {
  int tailleMaxOctets = 2 * 1024 * 1024 * 1024,
  int nombreMaxEntrees = 100000,
}) {
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(octets);
  } catch (e) {
    throw ErreurProjet(CodeErreurProjet.archiveIllisible,
        'archive zip illisible ou corrompue ($e)');
  }
  if (archive.files.isEmpty) {
    throw const ErreurProjet(CodeErreurProjet.archiveIllisible,
        'archive vide, tronquée ou qui n\'est pas un zip');
  }
  if (archive.files.length > nombreMaxEntrees) {
    throw const ErreurProjet(
        CodeErreurProjet.tropVolumineux, 'trop d\'entrées dans l\'archive');
  }

  // Passe 1 : noms et tailles déclarées, avant toute décompression.
  final fichiers = <String, ArchiveFile>{};
  var total = 0;
  for (final f in archive.files) {
    if (f.isSymbolicLink) {
      throw ErreurProjet(CodeErreurProjet.cheminDangereux,
          'lien symbolique refusé : ${f.name}');
    }
    final nom = f.name;
    final estDossier = !f.isFile;
    final nu = estDossier && nom.endsWith('/')
        ? nom.substring(0, nom.length - 1)
        : nom;
    if (!cheminRelatifSur(nu)) {
      throw ErreurProjet(CodeErreurProjet.cheminDangereux,
          'chemin dangereux dans l\'archive : "$nom"');
    }
    if (estDossier) continue;
    if (nom != nomEntreeProjet && !nom.startsWith(dossierClips)) {
      throw ErreurProjet(
          CodeErreurProjet.entreeInattendue, 'entrée inattendue : "$nom"');
    }
    if (fichiers.containsKey(nom)) {
      throw ErreurProjet(
          CodeErreurProjet.cheminDangereux, 'entrée en double : "$nom"');
    }
    total += f.size;
    if (total > tailleMaxOctets) {
      throw const ErreurProjet(CodeErreurProjet.tropVolumineux,
          'contenu décompressé trop volumineux');
    }
    fichiers[nom] = f;
  }

  Uint8List lire(ArchiveFile f) {
    final b = f.readBytes() ?? Uint8List(0);
    if (b.length != f.size) {
      throw ErreurProjet(CodeErreurProjet.archiveIllisible,
          'taille réelle différente de la taille déclarée : "${f.name}"');
    }
    return b;
  }

  final entreeJson = fichiers[nomEntreeProjet];
  if (entreeJson == null) {
    throw const ErreurProjet(
        CodeErreurProjet.projetAbsent, 'projet.json absent de l\'archive');
  }
  final Object? brut;
  try {
    brut = jsonDecode(utf8.decode(lire(entreeJson)));
  } on ErreurProjet {
    rethrow;
  } catch (e) {
    throw ErreurProjet(
        CodeErreurProjet.jsonInvalide, 'projet.json illisible ($e)');
  }
  if (brut is! Map<String, Object?>) {
    throw const ErreurProjet(
        CodeErreurProjet.jsonInvalide, 'projet.json n\'est pas un objet');
  }
  if (brut['format'] != _marqueur) {
    throw const ErreurProjet(CodeErreurProjet.formatInconnu,
        'ce fichier n\'est pas un projet DictaSub');
  }
  final version = brut['version'];
  if (version is! int || version < 1) {
    throw const ErreurProjet(
        CodeErreurProjet.champInvalide, 'version invalide');
  }
  if (version > versionFormatProjet) {
    throw ErreurProjet(
        CodeErreurProjet.versionNonSupportee,
        'projet de version $version, cette application lit jusqu\'à la '
        'version $versionFormatProjet : mettez DictaSub à jour');
  }

  Never invalide(String champ) => throw ErreurProjet(
      CodeErreurProjet.champInvalide, 'champ invalide : $champ');

  final nom = brut['nom'];
  if (nom is! String) invalide('nom');
  final languesBrut = brut['langues'];
  if (languesBrut is! List || languesBrut.any((l) => l is! String)) {
    invalide('langues');
  }

  ReferenceVideo? video;
  final v = brut['video'];
  if (v != null) {
    if (v is! Map ||
        v['nom'] is! String ||
        v['tailleOctets'] is! int ||
        v['dureeMs'] is! int ||
        (v['tailleOctets'] as int) < 0 ||
        (v['dureeMs'] as int) < 0) {
      invalide('video');
    }
    video = ReferenceVideo(
        nom: v['nom'] as String,
        tailleOctets: v['tailleOctets'] as int,
        dureeMs: v['dureeMs'] as int);
  }

  // Manifeste des clips, puis lecture et vérification de chacun.
  final manifeste = brut['clips'];
  if (manifeste is! List) invalide('clips');
  final clips = <String, Uint8List>{};
  for (final e in manifeste) {
    if (e is! Map ||
        e['chemin'] is! String ||
        e['tailleOctets'] is! int ||
        e['sha256'] is! String) {
      invalide('clips');
    }
    final chemin = e['chemin'] as String;
    if (!cheminRelatifSur(chemin)) {
      throw ErreurProjet(CodeErreurProjet.cheminDangereux,
          'chemin de clip dangereux : "$chemin"');
    }
    final entree = fichiers['$dossierClips$chemin'];
    if (entree == null) {
      throw ErreurProjet(
          CodeErreurProjet.clipManquant, 'clip absent : "$chemin"');
    }
    final donnees = lire(entree);
    if (donnees.length != e['tailleOctets'] ||
        sha256.convert(donnees).toString() !=
            (e['sha256'] as String).toLowerCase()) {
      throw ErreurProjet(
          CodeErreurProjet.integriteClip, 'clip altéré ou tronqué : "$chemin"');
    }
    clips[chemin] = donnees;
  }
  for (final nomEntree in fichiers.keys) {
    if (nomEntree == nomEntreeProjet) continue;
    if (!clips.containsKey(nomEntree.substring(dossierClips.length))) {
      throw ErreurProjet(CodeErreurProjet.entreeInattendue,
          'clip non déclaré dans le manifeste : "$nomEntree"');
    }
  }

  final stBrut = brut['sousTitres'];
  if (stBrut is! List) invalide('sousTitres');
  final sousTitres = <SousTitre>[];
  for (final s in stBrut) {
    if (s is! Map ||
        s['id'] is! String ||
        s['debutMs'] is! int ||
        s['finMs'] is! int ||
        s['texte'] is! String ||
        (s['clip'] != null && s['clip'] is! String)) {
      invalide('sousTitres');
    }
    final debut = s['debutMs'] as int;
    final fin = s['finMs'] as int;
    if (debut < 0 || fin < debut) invalide('sousTitres (temps)');
    final clip = s['clip'] as String?;
    if (clip != null) {
      if (!cheminRelatifSur(clip)) {
        throw ErreurProjet(CodeErreurProjet.cheminDangereux,
            'chemin de clip dangereux : "$clip"');
      }
      if (!clips.containsKey(clip)) {
        throw ErreurProjet(CodeErreurProjet.clipManquant,
            'clip référencé mais absent : "$clip"');
      }
    }
    sousTitres.add(SousTitre(
        id: s['id'] as String,
        debutMs: debut,
        finMs: fin,
        texte: s['texte'] as String,
        clipAudio: clip));
  }

  return ProjetImporte(
    projet: ProjetDictaSub(
      nom: nom,
      langues: List<String>.from(languesBrut),
      sousTitres: sousTitres,
      video: video,
    ),
    clips: clips,
    versionFichier: version,
  );
}
