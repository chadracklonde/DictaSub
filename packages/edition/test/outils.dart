import 'package:edition/edition.dart';
import 'package:modele/modele.dart';
import 'package:test/test.dart';

SousTitre st(String id, int debut, int fin, [String texte = 'texte', String? clip]) =>
    SousTitre(id: id, debutMs: debut, finMs: fin, texte: texte, clipAudio: clip);

/// a 0-1000, b 1000-2000, c 3000-4000, d 4000-6000
Document exemple() => Document.depuis([
      st('a', 0, 1000, 'un', 'a.wav'),
      st('b', 1000, 2000, 'deux', 'b.wav'),
      st('c', 3000, 4000, 'trois', 'c.wav'),
      st('d', 4000, 6000, 'quatre', 'd.wav'),
    ]);

/// Vérifie les invariants d'un document.
void verifierInvariants(Document d) {
  final ids = <String>{};
  for (var i = 0; i < d.longueur; i++) {
    final s = d.sousTitres[i];
    expect(ids.add(s.id), isTrue, reason: 'id en double ${s.id}');
    expect(s.debutMs, greaterThanOrEqualTo(0));
    expect(s.finMs, greaterThanOrEqualTo(s.debutMs));
    if (i > 0) {
      final p = d.sousTitres[i - 1];
      expect(comparerSousTitres(p, s), lessThan(0), reason: 'non trié : $p, $s');
      expect(seChevauchent(p, s), isFalse, reason: 'chevauchement : $p, $s');
    }
  }
}

Succes succes(Resultat r) {
  expect(r, isA<Succes>(), reason: '$r');
  return r as Succes;
}

Conflit conflit(Resultat r) {
  expect(r, isA<Conflit>(), reason: '$r');
  return r as Conflit;
}

Map<String, (int, int)> temps(Document d) =>
    {for (final s in d.sousTitres) s.id: (s.debutMs, s.finMs)};
