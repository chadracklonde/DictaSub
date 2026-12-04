import 'dart:convert';
import 'dart:typed_data';

import 'package:formats/formats.dart';
import 'package:lisibilite/lisibilite.dart';
import 'package:modele/modele.dart';

/// Contenu proposé à l'export (EF16, EF24).
enum FormatExport { srt, vtt, projet }

/// Fichier prêt à être écrit ou partagé.
class FichierExport {
  const FichierExport({
    required this.nom,
    required this.octets,
    required this.typeMime,
  });

  final String nom;
  final Uint8List octets;
  final String typeMime;
}

/// Résultat de la préparation d'un fichier.
class PreparationExport {
  const PreparationExport({
    required this.fichier,
    this.ecartes = 0,
    this.tronques = 0,
  });

  final FichierExport fichier;

  /// Sous-titres sortis du fichier : décalage les plaçant avant 0 s.
  final int ecartes;

  /// Sous-titres dont le début a été ramené à 0 s par le décalage.
  final int tronques;
}

/// Intervalle de la vidéo où aucun sous-titre n'est posé.
class PassageSansSousTitre {
  const PassageSansSousTitre(this.debutMs, this.finMs);
  final int debutMs;
  final int finMs;
  int get dureeMs => finMs - debutMs;
}

/// Points à signaler avant l'export. Aucun ne bloque l'export.
class AvertissementsExport {
  const AvertissementsExport({
    this.sousTitresVides = 0,
    this.sousTitresEnAlerte = 0,
    this.passagesSansSousTitre = const [],
  });

  /// Sous-titres sans texte : omis des fichiers SRT et VTT.
  final int sousTitresVides;

  /// Sous-titres dépassant au moins une limite de lisibilité.
  final int sousTitresEnAlerte;

  final List<PassageSansSousTitre> passagesSansSousTitre;

  bool get aucun =>
      sousTitresVides == 0 &&
      sousTitresEnAlerte == 0 &&
      passagesSansSousTitre.isEmpty;
}

/// Seuil par défaut au-delà duquel un trou entre deux sous-titres est signalé.
/// Valeur de départ à confirmer sur le terrain (voir `docs/ecarts-ui.md`).
const int seuilPassageSansSousTitreParDefautMs = 4000;

/// Analyse les sous-titres avant export. [dureeVideoMs] permet de signaler
/// aussi la fin de la vidéo restée sans sous-titre.
AvertissementsExport analyserAvantExport(
  List<SousTitre> sousTitres, {
  required ConfigurationLisibilite config,
  int? dureeVideoMs,
  int seuilTrouMs = seuilPassageSansSousTitreParDefautMs,
}) {
  var vides = 0;
  var enAlerte = 0;
  final poses = <SousTitre>[];
  for (final s in sousTitres) {
    if (s.texte.trim().isEmpty) {
      vides++;
      continue;
    }
    poses.add(s);
    if (analyserLisibilite(
      texte: s.texte,
      dureeMs: s.dureeMs,
      config: config,
    ).isNotEmpty) {
      enAlerte++;
    }
  }
  poses.sort((a, b) => a.debutMs.compareTo(b.debutMs));
  final trous = <PassageSansSousTitre>[];
  var curseur = 0;
  for (final s in poses) {
    if (s.debutMs - curseur > seuilTrouMs) {
      trous.add(PassageSansSousTitre(curseur, s.debutMs));
    }
    if (s.finMs > curseur) curseur = s.finMs;
  }
  if (dureeVideoMs != null && dureeVideoMs - curseur > seuilTrouMs) {
    trous.add(PassageSansSousTitre(curseur, dureeVideoMs));
  }
  return AvertissementsExport(
    sousTitresVides: vides,
    sousTitresEnAlerte: enAlerte,
    passagesSansSousTitre: trous,
  );
}

/// Applique un décalage au seul fichier exporté (le projet n'est pas modifié).
/// Un début négatif est ramené à 0 ; un sous-titre qui finit avant 0 est écarté.
({List<SousTitre> sousTitres, int ecartes, int tronques}) decalerPourExport(
  List<SousTitre> sousTitres,
  int decalageMs,
) {
  if (decalageMs == 0) {
    return (sousTitres: sousTitres, ecartes: 0, tronques: 0);
  }
  final sortie = <SousTitre>[];
  var ecartes = 0;
  var tronques = 0;
  for (final s in sousTitres) {
    final fin = s.finMs + decalageMs;
    if (fin <= 0) {
      ecartes++;
      continue;
    }
    var debut = s.debutMs + decalageMs;
    if (debut < 0) {
      debut = 0;
      tronques++;
    }
    sortie.add(s.avecTemps(debutMs: debut, finMs: fin));
  }
  return (sousTitres: sortie, ecartes: ecartes, tronques: tronques);
}

/// Nom de fichier sûr déduit du nom du projet.
String nomFichierSur(String nomProjet) {
  final propre = nomProjet
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceAll(RegExp(r'^\.+|\.+$'), '');
  if (propre.isEmpty) return 'sous-titres';
  return propre.length > 80 ? propre.substring(0, 80).trim() : propre;
}

/// Produit le fichier à écrire. [clips] n'est lu que pour le fichier projet.
///
/// Lève [ArgumentError] si le fichier projet référence un clip absent.
Future<PreparationExport> preparerExport({
  required FormatExport format,
  required String nomProjet,
  required List<SousTitre> sousTitres,
  int decalageMs = 0,
  ProjetDictaSub? projet,
  Future<Map<String, Uint8List>> Function()? chargerClips,
}) async {
  final base = nomFichierSur(nomProjet);
  switch (format) {
    case FormatExport.srt:
    case FormatExport.vtt:
      final d = decalerPourExport(sousTitres, decalageMs);
      final texte = format == FormatExport.srt
          ? exporterSrt(d.sousTitres)
          : exporterVtt(d.sousTitres);
      return PreparationExport(
        fichier: FichierExport(
          nom: '$base.${format == FormatExport.srt ? 'srt' : 'vtt'}',
          octets: Uint8List.fromList(utf8.encode(texte)),
          typeMime: format == FormatExport.srt
              ? 'application/x-subrip'
              : 'text/vtt',
        ),
        ecartes: d.ecartes,
        tronques: d.tronques,
      );
    case FormatExport.projet:
      final clips = chargerClips == null
          ? <String, Uint8List>{}
          : await chargerClips();
      final p =
          projet ?? ProjetDictaSub(nom: nomProjet, sousTitres: sousTitres);
      return PreparationExport(
        fichier: FichierExport(
          nom: '$base.dictasub',
          octets: exporterProjet(p, clips),
          typeMime: 'application/zip',
        ),
      );
  }
}
