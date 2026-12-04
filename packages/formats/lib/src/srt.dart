import 'package:modele/modele.dart';

import 'temps.dart';

/// Exporte les sous-titres en SRT (UTF-8 à écrire par l'appelant, sans BOM).
///
/// - Triés par début (ordre stable), numérotés à partir de 1.
/// - Horodatage `HH:MM:SS,mmm`.
/// - [finDeLigne] est utilisée partout, y compris entre les lignes d'un
///   sous-titre et à la fin du fichier (défaut `\n`).
/// - Un sous-titre au texte vide est omis (un bloc vide terminerait le fichier
///   pour certains lecteurs). Les lignes vides à l'intérieur d'un texte sont
///   supprimées, car elles terminent un bloc en SRT.
String exporterSrt(List<SousTitre> sousTitres, {String finDeLigne = '\n'}) {
  final indexes = List<int>.generate(sousTitres.length, (i) => i);
  indexes.sort((a, b) {
    final c = sousTitres[a].debutMs.compareTo(sousTitres[b].debutMs);
    return c != 0 ? c : a.compareTo(b);
  });
  final sb = StringBuffer();
  var n = 0;
  for (final i in indexes) {
    final s = sousTitres[i];
    final texte = texteSansLigneVide(s.texte);
    if (texte.isEmpty) continue;
    n++;
    sb.write('$n$finDeLigne');
    sb.write('${formaterTemps(s.debutMs, ',')} --> '
        '${formaterTemps(s.finMs, ',')}$finDeLigne');
    sb.write('${texte.replaceAll('\n', finDeLigne)}$finDeLigne$finDeLigne');
  }
  return sb.toString();
}

/// Une ligne du fichier SRT qui n'a pas pu être rattachée à un sous-titre.
/// Son contenu est conservé pour que l'utilisateur ne perde jamais de texte.
class LigneIgnoree {
  const LigneIgnoree(this.numeroLigne, this.contenu, this.raison);

  /// Numéro de ligne dans le fichier, à partir de 1.
  final int numeroLigne;
  final String contenu;
  final String raison;

  @override
  String toString() => 'ligne $numeroLigne ($raison) : "$contenu"';
}

/// Résultat de [importerSrt].
class ResultatImportSrt {
  const ResultatImportSrt({
    required this.sousTitres,
    required this.ignorees,
    required this.avertissements,
    required this.balisesRetirees,
  });

  final List<SousTitre> sousTitres;

  /// Lignes non rattachées à un sous-titre (texte orphelin, numéro isolé...).
  final List<LigneIgnoree> ignorees;

  /// Corrections faites (fin avant début ramenée au début, par exemple).
  final List<String> avertissements;

  /// Nombre de balises de style retirées (`<i>`, `{\an8}`...).
  final int balisesRetirees;

  /// Vrai si rien n'a été ignoré ni corrigé.
  bool get propre => ignorees.isEmpty && avertissements.isEmpty;
}

final _reTemps = RegExp(
  r'^\s*(?:(\d+):)?(\d{1,2}):(\d{1,2})[,.](\d{1,3})\s*-->\s*'
  r'(?:(\d+):)?(\d{1,2}):(\d{1,2})[,.](\d{1,3})(?:\s.*)?$',
);
final _reNumero = RegExp(r'^\s*\d+\s*$');
final _reBalise = RegExp(
  r'</?(?:b|i|u|s|em|strong|font|c|v|ruby|rt|span)(?:\s[^>]*)?>|\{\\[^}]*\}',
  caseSensitive: false,
);

int _ms(String? h, String m, String s, String frac) {
  final f = int.parse(frac.padRight(3, '0'));
  return ((int.tryParse(h ?? '0') ?? 0) * 3600 +
              int.parse(m) * 60 +
              int.parse(s)) *
          1000 +
      f;
}

/// Importe un fichier SRT en gardant ses temps.
///
/// Tolère : BOM, CRLF/LF/CR, virgule ou point, millisecondes sur 1 à 3
/// chiffres, lignes vides multiples, numéros absents ou faux (ignorés : seuls
/// les temps comptent), balises simples (retirées, texte conservé).
/// Tout ce qui ne peut pas être rattaché est listé dans
/// [ResultatImportSrt.ignorees], jamais perdu en silence.
///
/// [genererId] fabrique l'identifiant de chaque sous-titre (défaut `srt-N`).
ResultatImportSrt importerSrt(String contenu,
    {String Function(int index)? genererId}) {
  final id = genererId ?? (i) => 'srt-$i';
  var src = contenu;
  if (src.startsWith('﻿')) src = src.substring(1);
  final lignes =
      src.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');

  final sousTitres = <SousTitre>[];
  final ignorees = <LigneIgnoree>[];
  final avertissements = <String>[];
  var balises = 0;

  int? debut;
  int? fin;
  var ligneTemps = 0;
  var texte = <(int, String)>[];
  (int, String)? numeroEnAttente;

  void fermer() {
    if (debut == null) return;
    var f = fin!;
    if (f < debut!) {
      avertissements.add('ligne $ligneTemps : fin avant le début, '
          'ramenée au début');
      f = debut!;
    }
    final brut = texte.map((t) => t.$2).join('\n');
    final propre = brut.replaceAllMapped(_reBalise, (_) {
      balises++;
      return '';
    });
    sousTitres.add(SousTitre(
      id: id(sousTitres.length + 1),
      debutMs: debut!,
      finMs: f,
      texte: texteSansLigneVide(propre),
    ));
    debut = null;
    fin = null;
    texte = <(int, String)>[];
  }

  void ignorerNumero() {
    final n = numeroEnAttente;
    if (n != null) {
      ignorees
          .add(LigneIgnoree(n.$1, n.$2, 'numéro non suivi d\'un horodatage'));
    }
    numeroEnAttente = null;
  }

  for (var i = 0; i < lignes.length; i++) {
    final l = lignes[i];
    final m = _reTemps.firstMatch(l);
    if (m != null) {
      // Pas de ligne vide avant ce bloc : un dernier numéro collé au texte
      // précédent est pris pour l'index du bloc qui commence. Signalé.
      if (debut != null &&
          texte.isNotEmpty &&
          _reNumero.hasMatch(texte.last.$2)) {
        final t = texte.removeLast();
        ignorees.add(LigneIgnoree(
            t.$1, t.$2.trim(), 'pris pour le numéro du sous-titre suivant'));
      }
      fermer();
      numeroEnAttente = null; // numéro normal, consommé
      ligneTemps = i + 1;
      debut = _ms(m[1], m[2]!, m[3]!, m[4]!);
      fin = _ms(m[5], m[6]!, m[7]!, m[8]!);
      continue;
    }
    if (l.trim().isEmpty) {
      fermer();
      continue;
    }
    if (debut != null) {
      texte.add((i + 1, l));
    } else if (_reNumero.hasMatch(l)) {
      ignorerNumero();
      numeroEnAttente = (i + 1, l.trim());
    } else {
      ignorerNumero();
      ignorees.add(LigneIgnoree(i + 1, l, 'texte hors de tout sous-titre'));
    }
  }
  fermer();
  ignorerNumero();

  return ResultatImportSrt(
    sousTitres: sousTitres,
    ignorees: ignorees,
    avertissements: avertissements,
    balisesRetirees: balises,
  );
}
