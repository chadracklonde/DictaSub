import 'package:modele/modele.dart';

import 'temps.dart';

/// Exporte les sous-titres en WebVTT (UTF-8, en-tête `WEBVTT`).
///
/// Horodatage `HH:MM:SS.mmm`. Les caractères `&`, `<` et `>` sont échappés
/// (`&amp;`, `&lt;`, `&gt;`) comme l'exige le format. Même règles que
/// [exporterSrt] pour l'ordre, les textes vides et les lignes vides.
String exporterVtt(List<SousTitre> sousTitres, {String finDeLigne = '\n'}) {
  final indexes = List<int>.generate(sousTitres.length, (i) => i);
  indexes.sort((a, b) {
    final c = sousTitres[a].debutMs.compareTo(sousTitres[b].debutMs);
    return c != 0 ? c : a.compareTo(b);
  });
  final sb = StringBuffer('WEBVTT$finDeLigne$finDeLigne');
  var n = 0;
  for (final i in indexes) {
    final s = sousTitres[i];
    final texte = texteSansLigneVide(s.texte);
    if (texte.isEmpty) continue;
    n++;
    final echappe = texte
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;');
    sb.write('$n$finDeLigne');
    sb.write('${formaterTemps(s.debutMs, '.')} --> '
        '${formaterTemps(s.finMs, '.')}$finDeLigne');
    sb.write('${echappe.replaceAll('\n', finDeLigne)}$finDeLigne$finDeLigne');
  }
  return sb.toString();
}
