import 'package:edition/edition.dart';
import 'package:test/test.dart';

import 'outils.dart';

void main() {
  group('Document', () {
    test('trie et valide', () {
      final d = Document.depuis([st('b', 2000, 3000), st('a', 0, 1000)]);
      expect(d.sousTitres.map((s) => s.id), ['a', 'b']);
      expect(() => Document.depuis([st('a', 0, 1000), st('b', 500, 1500)]), throwsArgumentError);
      expect(() => Document.depuis([st('a', 0, 1000), st('a', 2000, 3000)]), throwsArgumentError);
    });

    test('des sous-titres qui se touchent ne se chevauchent pas', () {
      expect(seChevauchent(st('a', 0, 1000), st('b', 1000, 2000)), isFalse);
      expect(seChevauchent(st('a', 0, 1001), st('b', 1000, 2000)), isTrue);
      expect(seChevauchent(st('a', 0, 5000), st('b', 1000, 1000)), isTrue);
      expect(seChevauchent(st('a', 1000, 1000), st('b', 1000, 1000)), isTrue);
    });

    test('la liste est non modifiable', () {
      expect(() => exemple().sousTitres.add(st('x', 9000, 9500)), throwsUnsupportedError);
    });
  });

  group('ajusterBornes (EF9)', () {
    test('succès, voisins collés acceptés', () {
      final s = succes(exemple().ajusterBornes('b', finMs: 3000));
      expect(s.document.parId('b')!.finMs, 3000);
      verifierInvariants(s.document);
      expect(s.entree.type, TypeOperation.ajusterBornes);
    });

    test('le texte et le clip ne changent pas', () {
      final s = succes(exemple().ajusterBornes('c', debutMs: 2500));
      expect(s.document.parId('c')!.texte, 'trois');
      expect(s.document.parId('c')!.clipAudio, 'c.wav');
    });

    test('ne modifie pas le document de départ', () {
      final d = exemple();
      d.ajusterBornes('b', finMs: 3000);
      expect(d, exemple());
    });

    test('refus : inconnu, négatif, fin avant début, sans effet', () {
      final d = exemple();
      expect((d.ajusterBornes('zz', finMs: 1) as Invalide).motif, MotifInvalide.idInconnu);
      expect((d.ajusterBornes('a', debutMs: -1) as Invalide).motif, MotifInvalide.tempsNegatif);
      expect((d.ajusterBornes('c', debutMs: 3900, finMs: 3800) as Invalide).motif,
          MotifInvalide.finAvantDebut);
      expect((d.ajusterBornes('a', debutMs: 0) as Invalide).motif, MotifInvalide.sansEffet);
    });

    test('chevauchement : conflit explicite, document intact', () {
      final d = exemple();
      final c = conflit(d.ajusterBornes('b', finMs: 3500));
      expect(c.concernes.map((s) => s.id), ['c']);
      expect(c.document, d);
    });

    test('conflit sur le début : le précédent est concerné', () {
      final c = conflit(exemple().ajusterBornes('c', debutMs: 1500));
      expect(c.concernes.map((s) => s.id), ['b']);
    });

    test('conflit avec plusieurs voisins', () {
      final c = conflit(exemple().ajusterBornes('b', finMs: 5000));
      expect(c.concernes.map((s) => s.id), ['c', 'd']);
    });
  });

  group('résolutions de conflit', () {
    test('remplacer supprime les sous-titres chevauchés', () {
      final c = conflit(exemple().ajusterBornes('b', finMs: 3500));
      final s = succes(c.resoudre(Resolution.remplacer));
      expect(s.document.parId('c'), isNull);
      expect(s.document.parId('b')!.finMs, 3500);
      verifierInvariants(s.document);
      expect(s.entree.avant['c']!.texte, 'trois');
      expect(s.entree.apres['c'], isNull);
    });

    test('ajusterVoisins raccourcit le voisin', () {
      final c = conflit(exemple().ajusterBornes('b', finMs: 3500));
      final s = succes(c.resoudre(Resolution.ajusterVoisins));
      expect(s.document.parId('b')!.finMs, 3500);
      expect(s.document.parId('c')!.debutMs, 3500);
      expect(s.document.parId('c')!.finMs, 4000);
      expect(s.document.parId('c')!.texte, 'trois');
      verifierInvariants(s.document);
    });

    test('ajusterVoisins raccourcit la fin du précédent', () {
      final c = conflit(exemple().ajusterBornes('c', debutMs: 1500));
      final s = succes(c.resoudre(Resolution.ajusterVoisins));
      expect(s.document.parId('b')!.finMs, 1500);
    });

    test('ajusterVoisins impossible si un voisin est recouvert : conflit réduit', () {
      final c = conflit(exemple().ajusterBornes('b', finMs: 4500));
      // c (3000-4000) serait entièrement recouvert ; d (4000-6000) peut être raccourci.
      final r = conflit(c.resoudre(Resolution.ajusterVoisins));
      expect(r.irreductibles.map((s) => s.id), ['c']);
      expect(r.concernes.map((s) => s.id), ['c', 'd']);
      expect(r.document, exemple());
      final s = succes(r.resoudre(Resolution.remplacer));
      expect(s.document.sousTitres.map((x) => x.id), ['a', 'b']);
    });

    test('ajusterVoisins impossible si le voisin serait coupé en deux', () {
      final c = conflit(exemple().inserer(st('n', 3200, 3400)));
      final r = conflit(c.resoudre(Resolution.ajusterVoisins));
      expect(r.irreductibles.map((s) => s.id), ['c']);
    });

    test('ajusterElement réduit le sous-titre modifié', () {
      final c = conflit(exemple().ajusterBornes('b', finMs: 3500));
      final s = succes(c.resoudre(Resolution.ajusterElement));
      expect(s.document.parId('b')!.finMs, 3000);
      expect(s.document.parId('c')!.debutMs, 3000);
      verifierInvariants(s.document);
    });

    test('ajusterElement sur le début', () {
      final c = conflit(exemple().ajusterBornes('c', debutMs: 1500));
      final s = succes(c.resoudre(Resolution.ajusterElement));
      expect(s.document.parId('c')!.debutMs, 2000);
    });

    test('ajusterElement impossible si le sous-titre serait vidé', () {
      final c = conflit(exemple().inserer(st('n', 3200, 3400)));
      conflit(c.resoudre(Resolution.ajusterElement));
    });

    test('ajusterElement non applicable à un décalage de plusieurs sous-titres', () {
      final c = conflit(exemple().decaler(1500, depuisIndex: 1, jusquaIndex: 3));
      expect(c.resolutionsPossibles, isNot(contains(Resolution.ajusterElement)));
      final r = c.resoudre(Resolution.ajusterElement);
      expect(r, isA<Invalide>());
    });

    test('annuler = ne rien appliquer : le document de départ reste valable', () {
      final d = exemple();
      final c = conflit(d.ajusterBornes('b', finMs: 3500));
      expect(c.document, d);
    });
  });

  group('décalage en bloc (EF10)', () {
    test('tout décaler vers l\'avant', () {
      final s = succes(exemple().decaler(1000));
      expect(temps(s.document)['a'], (1000, 2000));
      expect(temps(s.document)['d'], (5000, 7000));
      verifierInvariants(s.document);
    });

    test('plage d\'index vers l\'avant : conflit avec le suivant non décalé', () {
      final c = conflit(exemple().decaler(1500, depuisIndex: 0, jusquaIndex: 2));
      expect(c.concernes.map((s) => s.id), ['c']);
    });

    test('plage d\'index jusqu\'à la fin : pas de conflit', () {
      final s = succes(exemple().decaler(500, depuisIndex: 2));
      expect(temps(s.document)['c'], (3500, 4500));
      expect(temps(s.document)['b'], (1000, 2000));
    });

    test('décalage négatif de la fin de liste', () {
      final s = succes(exemple().decaler(-1000, depuisIndex: 2));
      expect(temps(s.document)['c'], (2000, 3000));
    });

    test('décalage négatif trop grand : refusé sans borner', () {
      final r = exemple().decaler(-1);
      expect((r as Invalide).motif, MotifInvalide.tempsNegatif);
    });

    test('borner conserve les durées et les écarts', () {
      final d = Document.depuis([st('a', 500, 900), st('b', 1000, 1500)]);
      final s = succes(d.decaler(-2000, borner: true));
      expect(temps(s.document), {'a': (0, 400), 'b': (500, 1000)});
    });

    test('borner sans marge : sans effet', () {
      final r = exemple().decaler(-10, borner: true);
      expect((r as Invalide).motif, MotifInvalide.sansEffet);
    });

    test('par temps', () {
      final s = succes(exemple().decalerParTemps(2000, depuisMs: 3000));
      expect(temps(s.document)['c'], (5000, 6000));
      expect(temps(s.document)['d'], (6000, 8000));
      final s2 = succes(exemple().decalerParTemps(-1000, depuisMs: 3000, jusquaMs: 4500));
      expect(temps(s2.document)['c'], (2000, 3000));
      expect(temps(s2.document)['d'], (3000, 5000));
    });

    test('par temps : sélection vide', () {
      final r = exemple().decalerParTemps(10, depuisMs: 99999);
      expect((r as Invalide).motif, MotifInvalide.selectionVide);
    });

    test('index hors limites, delta nul', () {
      expect((exemple().decaler(10, depuisIndex: 3, jusquaIndex: 9) as Invalide).motif,
          MotifInvalide.indexHorsLimites);
      expect((exemple().decaler(10, depuisIndex: -1) as Invalide).motif,
          MotifInvalide.indexHorsLimites);
      expect((exemple().decaler(10, depuisIndex: 3, jusquaIndex: 2) as Invalide).motif,
          MotifInvalide.indexHorsLimites);
      expect((exemple().decaler(0) as Invalide).motif, MotifInvalide.sansEffet);
    });

    test('conflit de décalage : remplacer, ajusterVoisins', () {
      final d = exemple();
      final c = conflit(d.decaler(1500, depuisIndex: 1, jusquaIndex: 2));
      expect(c.concernes.map((s) => s.id), ['c']);
      final v = succes(c.resoudre(Resolution.ajusterVoisins));
      expect(temps(v.document)['b'], (2500, 3500));
      expect(temps(v.document)['c'], (3500, 4000));
      final r = succes(c.resoudre(Resolution.remplacer));
      expect(r.document.parId('c'), isNull);
    });

    test('décaler ne change ni textes ni clips', () {
      final s = succes(exemple().decaler(250));
      expect(s.document.sousTitres.map((x) => x.texte), ['un', 'deux', 'trois', 'quatre']);
      expect(s.document.sousTitres.map((x) => x.clipAudio), ['a.wav', 'b.wav', 'c.wav', 'd.wav']);
    });
  });

  group('texte et redictée (EF12, EF13) : temps inchangés', () {
    test('corrigerTexte garde les temps, l\'id et le clip', () {
      final d = exemple();
      final s = succes(d.corrigerTexte('c', 'Trois !'));
      expect(temps(s.document), temps(d));
      expect(s.document.parId('c')!.texte, 'Trois !');
      expect(s.document.parId('c')!.clipAudio, 'c.wav');
    });

    test('redicter garde les temps, change texte et clip', () {
      final d = exemple();
      final s = succes(d.redicter('c', texte: 'nouveau', clipAudio: 'c2.wav'));
      expect(temps(s.document), temps(d));
      expect(s.document.parId('c')!.texte, 'nouveau');
      expect(s.document.parId('c')!.clipAudio, 'c2.wav');
      expect(s.entree.type, TypeOperation.redicter);
    });

    test('redicter sans clip', () {
      final s = succes(exemple().redicter('c', texte: 'x', clipAudio: null));
      expect(s.document.parId('c')!.clipAudio, isNull);
    });

    test('jamais de conflit, même entre voisins collés', () {
      final d = exemple();
      for (final s in d.sousTitres) {
        succes(d.corrigerTexte(s.id, '${s.texte}!'));
        succes(d.redicter(s.id, texte: 'r', clipAudio: 'r.wav'));
      }
    });

    test('refus : inconnu, identique', () {
      final d = exemple();
      expect((d.corrigerTexte('zz', 'x') as Invalide).motif, MotifInvalide.idInconnu);
      expect((d.corrigerTexte('a', 'un') as Invalide).motif, MotifInvalide.sansEffet);
      expect((d.redicter('zz', texte: 'x', clipAudio: null) as Invalide).motif,
          MotifInvalide.idInconnu);
      expect((d.redicter('a', texte: 'un', clipAudio: 'a.wav') as Invalide).motif,
          MotifInvalide.sansEffet);
    });

    test('un sous-titre de durée nulle garde ses temps', () {
      final d = Document.depuis([st('z', 500, 500, 'zéro')]);
      final s = succes(d.corrigerTexte('z', 'autre'));
      expect(temps(s.document), {'z': (500, 500)});
    });
  });

  group('supprimer et insérer', () {
    test('supprimer', () {
      final s = succes(exemple().supprimer('b'));
      expect(s.document.sousTitres.map((x) => x.id), ['a', 'c', 'd']);
      expect(s.entree.avant['b'], isNotNull);
      expect(s.entree.apres['b'], isNull);
      expect((exemple().supprimer('zz') as Invalide).motif, MotifInvalide.idInconnu);
    });

    test('insérer dans un trou, à la bonne place', () {
      final s = succes(exemple().inserer(st('n', 2000, 3000, 'nouveau')));
      expect(s.document.sousTitres.map((x) => x.id), ['a', 'b', 'n', 'c', 'd']);
      verifierInvariants(s.document);
    });

    test('insérer en tête et en fin', () {
      final d = Document.depuis([st('b', 1000, 2000)]);
      expect(succes(d.inserer(st('a', 0, 1000))).document.sousTitres.first.id, 'a');
      expect(succes(d.inserer(st('c', 2000, 3000))).document.sousTitres.last.id, 'c');
    });

    test('insérer dans un document vide', () {
      succes(Document.vide().inserer(st('a', 0, 10)));
    });

    test('insérer qui chevauche : conflit puis résolutions', () {
      final d = exemple();
      final c = conflit(d.inserer(st('n', 1500, 3500)));
      expect(c.concernes.map((s) => s.id), ['b', 'c']);
      final e = succes(c.resoudre(Resolution.ajusterVoisins));
      expect(temps(e.document)['b'], (1000, 1500));
      expect(temps(e.document)['c'], (3500, 4000));
      final el = succes(c.resoudre(Resolution.ajusterElement));
      expect(temps(el.document)['n'], (2000, 3000));
      final r = succes(c.resoudre(Resolution.remplacer));
      expect(r.document.sousTitres.map((x) => x.id), ['a', 'n', 'd']);
    });

    test('refus : id existant', () {
      expect((exemple().inserer(st('a', 7000, 8000)) as Invalide).motif,
          MotifInvalide.idDejaPresent);
    });
  });

  group('historique (EF23)', () {
    test('annuler et rétablir une opération', () {
      var e = Edition(exemple());
      final avant = e.document;
      e = e.appliquer(succes(e.document.supprimer('b')));
      expect(e.document.parId('b'), isNull);
      e = e.annuler()!;
      expect(e.document, avant);
      expect(e.peutRetablir, isTrue);
      e = e.retablir()!;
      expect(e.document.parId('b'), isNull);
    });

    test('annuler un conflit résolu par remplacement restitue les supprimés', () {
      var e = Edition(exemple());
      final c = conflit(e.document.ajusterBornes('b', finMs: 5000));
      e = e.appliquer(succes(c.resoudre(Resolution.remplacer)));
      expect(e.document.longueur, 2);
      expect(e.annuler()!.document, exemple());
    });

    test('rien à annuler / rétablir', () {
      final e = Edition(exemple());
      expect(e.annuler(), isNull);
      expect(e.retablir(), isNull);
      expect(e.peutAnnuler, isFalse);
    });

    test('une nouvelle opération vide le rétablissement', () {
      var e = Edition(exemple());
      e = e.appliquer(succes(e.document.supprimer('a')));
      e = e.annuler()!;
      e = e.appliquer(succes(e.document.supprimer('b')));
      expect(e.peutRetablir, isFalse);
    });

    test('pile bornée : les plus anciennes sont oubliées', () {
      var e = Edition(Document.vide(), historique: Historique(limite: 3));
      for (var i = 0; i < 6; i++) {
        e = e.appliquer(succes(e.document.inserer(st('s$i', i * 1000, i * 1000 + 500))));
      }
      expect(e.historique.passe.length, 3);
      var n = 0;
      while (e.peutAnnuler) {
        e = e.annuler()!;
        n++;
      }
      expect(n, 3);
      expect(e.document.sousTitres.map((s) => s.id), ['s0', 's1', 's2']);
    });

    test('un résultat périmé est refusé', () {
      final e = Edition(exemple());
      final s = succes(e.document.supprimer('b'));
      final e2 = e.appliquer(s);
      expect(() => e2.appliquer(s), throwsStateError);
    });

    test('l\'entrée décrit l\'opération', () {
      final s = succes(exemple().decaler(100));
      expect(s.entree.description, contains('Décaler'));
      expect(s.entree.ids.length, 4);
    });
  });
}
