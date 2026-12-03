import 'package:horodatage/horodatage.dart';
import 'package:test/test.dart';

/// Lit de [de] à [a] par pas de 250 ms (la position doit déjà être en [de]).
void joue(SuiviSegment s, int a, {int pas = 250}) {
  var p = s.positionMs;
  while (p < a) {
    p = p + pas > a ? a : p + pas;
    s.lecture(p);
  }
}

/// Dictée complète : début, fin, décision.
DecisionDictee dicte(SuiviSegment s, {Bornes? manuelles}) {
  s.debutDictee();
  return s.finDictee(bornesManuelles: manuelles);
}

BornesProposees propose(DecisionDictee d) {
  expect(d, isA<BornesProposees>(), reason: '$d');
  return d as BornesProposees;
}

void main() {
  group('Début et fin', () {
    test('premier segment : début = 0, fin = position la plus avancée', () {
      final s = SuiviSegment();
      joue(s, 4200);
      final b = propose(dicte(s));
      expect(b.bornes, Bornes(0, 4200));
      expect(b.idsARemplacer, isEmpty);
    });

    test('début du segment suivant = fin du précédent', () {
      final s = SuiviSegment();
      joue(s, 4200);
      s.valider(propose(dicte(s)), id: 'a');
      expect(s.debutSegmentMs, 4200);
      joue(s, 9000);
      expect(propose(dicte(s)).bornes, Bornes(4200, 9000));
    });

    test('la fin est la position la plus avancée, pas la position finale', () {
      final s = SuiviSegment();
      joue(s, 8000);
      s.saut(3000); // retour dans le segment
      expect(propose(dicte(s)).bornes, Bornes(0, 8000));
    });

    test('position initiale non nulle : le segment commence là', () {
      final s = SuiviSegment(positionInitialeMs: 5000);
      joue(s, 7000);
      expect(propose(dicte(s)).bornes, Bornes(5000, 7000));
    });

    test('le moment et la durée de la dictée ne changent pas les bornes', () {
      Bornes calcule(int ticksPendantDictee) {
        final s = SuiviSegment();
        joue(s, 6000);
        s.debutDictee();
        // La dictée peut durer longtemps : des ticks tardifs sont ignorés.
        for (var i = 0; i < ticksPendantDictee; i++) {
          s.lecture(6000 + i * 100);
        }
        return propose(s.finDictee()).bornes;
      }

      expect(calcule(0), Bornes(0, 6000));
      expect(calcule(500), Bornes(0, 6000));
    });

    test('aperçu : mêmes bornes que la décision, sans rien changer', () {
      final s = SuiviSegment();
      joue(s, 3000);
      final apercu = propose(s.apercu());
      expect(apercu.bornes, Bornes(0, 3000));
      expect(s.enDictee, isFalse);
      expect(propose(dicte(s)).bornes, apercu.bornes);
    });
  });

  group('Pause et reprise', () {
    test('pause puis reprise : même segment', () {
      final s = SuiviSegment();
      joue(s, 2000);
      s.pause();
      expect(s.enPause, isTrue);
      s.reprise();
      expect(s.enPause, isFalse);
      joue(s, 5000);
      expect(propose(dicte(s)).bornes, Bornes(0, 5000));
    });

    test('dictée pendant la pause : bornes jusqu\'à la position de pause', () {
      final s = SuiviSegment();
      joue(s, 3300);
      s.pause();
      expect(propose(dicte(s)).bornes, Bornes(0, 3300));
    });

    test('plusieurs pauses ne créent pas de nouveau segment', () {
      final s = SuiviSegment();
      for (var i = 1; i <= 5; i++) {
        joue(s, i * 1000);
        s.pause();
        s.reprise();
      }
      expect(propose(dicte(s)).bornes, Bornes(0, 5000));
    });
  });

  group('Retour en arrière', () {
    test('retour dans le segment : les bornes couvrent le passage', () {
      final s = SuiviSegment();
      joue(s, 10000);
      expect(s.saut(6000).nouveauSegment, isFalse);
      joue(s, 8000);
      expect(propose(dicte(s)).bornes, Bornes(0, 10000));
    });

    test('retour au début exact du segment : pas d\'extension', () {
      final s = SuiviSegment();
      joue(s, 4000);
      s.valider(propose(dicte(s)), id: 'a');
      joue(s, 8000);
      s.saut(4000);
      joue(s, 6000);
      expect(propose(dicte(s)).bornes, Bornes(4000, 8000));
    });

    test('retour avant le début, réécouté : confirmation requise', () {
      final s = SuiviSegment();
      joue(s, 4000);
      s.valider(propose(dicte(s)), id: 'a');
      s.synchroniserExistants(const []); // pas de chevauchement ici
      joue(s, 8000);
      s.saut(3000);
      joue(s, 8000);
      final d = dicte(s);
      expect(d, isA<ConfirmationRequise>());
      final c = d as ConfirmationRequise;
      expect(c.bornesEtendues, Bornes(3000, 8000));
      expect(c.bornesSansExtension, Bornes(4000, 8000));
    });

    test('confirmation acceptée : début étendu', () {
      final s = SuiviSegment(positionInitialeMs: 4000);
      joue(s, 8000);
      s.saut(3000);
      joue(s, 4000);
      s.saut(8000); // retour à la fin déjà atteinte
      final c = dicte(s) as ConfirmationRequise;
      expect(propose(c.etendre()).bornes, Bornes(3000, 8000));
    });

    test('confirmation refusée : début d\'origine conservé', () {
      final s = SuiviSegment(positionInitialeMs: 4000);
      joue(s, 8000);
      s.saut(3000);
      joue(s, 4000);
      final c = dicte(s) as ConfirmationRequise;
      expect(propose(c.garder()).bornes, Bornes(4000, 8000));
    });

    test('confirmation annulée : rien n\'est posé', () {
      final s = SuiviSegment(positionInitialeMs: 4000);
      joue(s, 8000);
      s.saut(3000);
      joue(s, 4000);
      final c = dicte(s) as ConfirmationRequise;
      expect(c.annuler(), isA<Annulation>());
    });

    test('retour avant le début sans avance après : garder impossible', () {
      final s = SuiviSegment(positionInitialeMs: 4000);
      s.saut(2000);
      joue(s, 3000);
      final c = dicte(s) as ConfirmationRequise;
      expect(c.bornesSansExtension, isNull);
      expect(c.bornesEtendues, Bornes(2000, 4000));
      expect(c.garder, throwsStateError);
    });

    test('un saut en arrière sans relecture n\'étend pas le début', () {
      final s = SuiviSegment(positionInitialeMs: 4000);
      joue(s, 8000);
      s.saut(1000); // pas relu
      expect(propose(dicte(s)).bornes, Bornes(4000, 8000));
    });

    test('relire un sous-titre déjà posé n\'étend pas le début', () {
      final s = SuiviSegment();
      joue(s, 4000);
      s.valider(propose(dicte(s)), id: 'a');
      s.saut(3000);
      joue(s, 4000);
      expect(dicte(s), isA<ChoixPassageRequis>());
      s.saut(2000);
      joue(s, 8000);
      expect(propose(dicte(s)).bornes, Bornes(4000, 8000));
    });

    test('retour dans un passage resté sans sous-titre : extension proposée',
        () {
      final s = SuiviSegment(
          existants: [SegmentExistant('a', Bornes(0, 2000))],
          positionInitialeMs: 4000);
      joue(s, 6000);
      s.saut(1000); // dans a : le départ compte à partir de 2000
      joue(s, 6000);
      final c = dicte(s) as ConfirmationRequise;
      expect(c.bornesEtendues, Bornes(2000, 6000));
      expect(c.bornesSansExtension, Bornes(4000, 6000));
    });

    test('l\'extension ne subsiste pas après la pose du sous-titre', () {
      final s = SuiviSegment(positionInitialeMs: 4000);
      joue(s, 8000);
      s.saut(3000);
      joue(s, 4000);
      final c = dicte(s) as ConfirmationRequise;
      s.valider(propose(c.etendre()), id: 'a');
      // La lecture reprend en 4000, dans le sous-titre posé : pas d'extension.
      joue(s, 12000);
      expect(propose(dicte(s)).bornes, Bornes(8000, 12000));
    });
  });

  group('Saut en avant', () {
    test('nouveau segment et passage sans sous-titre signalé', () {
      final s = SuiviSegment();
      joue(s, 4000);
      s.valider(propose(dicte(s)), id: 'a');
      final r = s.saut(10000);
      expect(r.nouveauSegment, isTrue);
      expect(r.passageSansSousTitre, Bornes(4000, 10000));
      expect(s.passagesSansSousTitre, [Bornes(4000, 10000)]);
      joue(s, 13000);
      final b = propose(dicte(s));
      expect(b.bornes, Bornes(10000, 13000));
      expect(b.passagesSansSousTitre, [Bornes(4000, 10000)]);
    });

    test('saut en avant sans avoir dicté : l\'écoute abandonnée est signalée',
        () {
      final s = SuiviSegment();
      joue(s, 3000);
      final r = s.saut(9000);
      expect(r.passageSansSousTitre, Bornes(0, 9000));
    });

    test('saut dans le passage déjà écouté : même segment', () {
      final s = SuiviSegment();
      joue(s, 9000);
      s.saut(2000);
      final r = s.saut(9000); // pile à la fin déjà atteinte
      expect(r.nouveauSegment, isFalse);
      expect(r.passageSansSousTitre, isNull);
    });

    test('dictée juste après un saut en avant : choix du passage requis', () {
      final s = SuiviSegment();
      joue(s, 4000);
      s.valider(propose(dicte(s)), id: 'a');
      s.saut(10000);
      expect(dicte(s), isA<ChoixPassageRequis>());
    });

    test('le passage sauté disparaît une fois sous-titré', () {
      final s = SuiviSegment();
      s.saut(5000);
      expect(s.passagesSansSousTitre, [Bornes(0, 5000)]);
      s.synchroniserExistants([SegmentExistant('x', Bornes(0, 5000))]);
      expect(s.passagesSansSousTitre, isEmpty);
    });

    test('passage sauté à moitié couvert : le reste est signalé', () {
      final s = SuiviSegment();
      s.saut(5000);
      s.synchroniserExistants([SegmentExistant('x', Bornes(0, 2000))]);
      expect(s.passagesSansSousTitre, [Bornes(2000, 5000)]);
    });

    test('retour avant le saut puis avance : le segment avancé reste le même',
        () {
      final s = SuiviSegment();
      joue(s, 6000);
      s.saut(2000);
      joue(s, 7000);
      expect(propose(dicte(s)).bornes, Bornes(0, 7000));
    });
  });

  group('Bornes manuelles', () {
    test('priment sur le calcul', () {
      final s = SuiviSegment();
      joue(s, 8000);
      final b = propose(dicte(s, manuelles: Bornes(1000, 5000)));
      expect(b.bornes, Bornes(1000, 5000));
    });

    test('priment même sans nouvelle écoute', () {
      final s = SuiviSegment();
      expect(propose(dicte(s, manuelles: Bornes(2000, 3000))).bornes,
          Bornes(2000, 3000));
    });

    test('priment même avec un retour avant le début (pas de confirmation)',
        () {
      final s = SuiviSegment(positionInitialeMs: 4000);
      joue(s, 8000);
      s.saut(3000);
      joue(s, 4000);
      expect(propose(dicte(s, manuelles: Bornes(3500, 6000))).bornes,
          Bornes(3500, 6000));
    });

    test('le chevauchement reste vérifié', () {
      final s = SuiviSegment(
          existants: [SegmentExistant('a', Bornes(0, 4000))],
          positionInitialeMs: 4000);
      expect(
          dicte(s, manuelles: Bornes(3000, 6000)), isA<ChevauchementDetecte>());
    });

    test('bornes invalides refusées', () {
      expect(() => Bornes(5000, 5000), throwsArgumentError);
      expect(() => Bornes(6000, 5000), throwsArgumentError);
      expect(() => Bornes(-1, 5000), throwsArgumentError);
    });

    test('après des bornes manuelles, le segment suivant part de leur fin', () {
      final s = SuiviSegment();
      joue(s, 8000);
      s.valider(propose(dicte(s, manuelles: Bornes(1000, 5000))), id: 'a');
      expect(s.debutSegmentMs, 5000);
    });
  });

  group('Chevauchement', () {
    SuiviSegment avecExistants() => SuiviSegment(
          existants: [
            SegmentExistant('a', Bornes(0, 4000)),
            SegmentExistant('b', Bornes(4000, 8000)),
          ],
          positionInitialeMs: 8000,
        );

    test('deux bornes qui se touchent ne se chevauchent pas', () {
      final s = avecExistants();
      joue(s, 11000);
      expect(propose(dicte(s)).bornes, Bornes(8000, 11000));
    });

    test('jamais silencieux : résultat explicite avec conflits', () {
      final s = avecExistants();
      final d = dicte(s, manuelles: Bornes(3000, 6000));
      expect(d, isA<ChevauchementDetecte>());
      final c = d as ChevauchementDetecte;
      expect(c.conflits.map((e) => e.id), ['a', 'b']);
      expect(c.bornes, Bornes(3000, 6000));
    });

    test('remplacer : demande la suppression des conflits', () {
      final s = avecExistants();
      final c = dicte(s, manuelles: Bornes(3000, 6000)) as ChevauchementDetecte;
      final b = c.remplacer();
      expect(b.bornes, Bornes(3000, 6000));
      expect(b.idsARemplacer, ['a', 'b']);
      s.valider(b, id: 'c');
      expect(s.existants.map((e) => e.id), ['c']);
    });

    test('ajuster : réduit au passage libre (chevauchement au début)', () {
      final s = SuiviSegment(
          existants: [SegmentExistant('a', Bornes(0, 4000))],
          positionInitialeMs: 0);
      final c = dicte(s, manuelles: Bornes(3000, 6000)) as ChevauchementDetecte;
      expect(c.ajustementPossible, isTrue);
      expect(c.ajuster().bornes, Bornes(4000, 6000));
      expect(c.ajuster().idsARemplacer, isEmpty);
    });

    test('ajuster : réduit au passage libre (chevauchement à la fin)', () {
      final s =
          SuiviSegment(existants: [SegmentExistant('b', Bornes(5000, 9000))]);
      final c = dicte(s, manuelles: Bornes(3000, 6000)) as ChevauchementDetecte;
      expect(c.ajuster().bornes, Bornes(3000, 5000));
    });

    test('ajuster impossible : l\'existant est au milieu', () {
      final s =
          SuiviSegment(existants: [SegmentExistant('m', Bornes(4000, 5000))]);
      final c = dicte(s, manuelles: Bornes(3000, 6000)) as ChevauchementDetecte;
      expect(c.ajustementPossible, isFalse);
      expect(c.ajuster, throwsStateError);
    });

    test('ajuster impossible : nouvelles bornes dans l\'existant', () {
      final s =
          SuiviSegment(existants: [SegmentExistant('m', Bornes(0, 10000))]);
      final c = dicte(s, manuelles: Bornes(3000, 6000)) as ChevauchementDetecte;
      expect(c.ajustementPossible, isFalse);
    });

    test('annuler : rien n\'est posé', () {
      final s = avecExistants();
      final c = dicte(s, manuelles: Bornes(3000, 6000)) as ChevauchementDetecte;
      expect(c.annuler(), isA<Annulation>());
      expect(s.existants.length, 2);
    });

    test('chevauchement calculé : l\'écoute déborde sur un sous-titre posé',
        () {
      final s = SuiviSegment(existants: [
        SegmentExistant('a', Bornes(0, 4000)),
        SegmentExistant('b', Bornes(9000, 12000)),
      ], positionInitialeMs: 4000);
      joue(s, 11000);
      final c = dicte(s) as ChevauchementDetecte;
      expect(c.bornes, Bornes(4000, 11000));
      expect(c.conflits.map((e) => e.id), ['b']);
      expect(c.ajuster().bornes, Bornes(4000, 9000));
      expect(c.remplacer().idsARemplacer, ['b']);
    });

    test('valider avec un identifiant déjà pris est refusé', () {
      final s = SuiviSegment(
          existants: [SegmentExistant('a', Bornes(0, 4000))],
          positionInitialeMs: 4000);
      joue(s, 6000);
      expect(() => s.valider(propose(dicte(s)), id: 'a'), throwsArgumentError);
    });
  });

  group('Redictée', () {
    test('le texte change, les bornes restent', () {
      final s = SuiviSegment(existants: [
        SegmentExistant('a', Bornes(1000, 3000)),
        SegmentExistant('b', Bornes(3000, 6500)),
      ], positionInitialeMs: 6500);
      final r = s.redicter('a');
      expect(r.id, 'a');
      expect(r.bornes, Bornes(1000, 3000));
    });

    test('ne touche pas au segment d\'écoute en cours', () {
      final s = SuiviSegment(
          existants: [SegmentExistant('a', Bornes(0, 3000))],
          positionInitialeMs: 3000);
      joue(s, 5000);
      s.redicter('a');
      expect(s.debutSegmentMs, 3000);
      expect(s.finSegmentMs, 5000);
      expect(propose(dicte(s)).bornes, Bornes(3000, 5000));
    });

    test('identifiant inconnu refusé', () {
      expect(() => SuiviSegment().redicter('zzz'), throwsArgumentError);
    });

    test('suit les bornes ajustées à la main (synchronisation)', () {
      final s =
          SuiviSegment(existants: [SegmentExistant('a', Bornes(0, 3000))]);
      s.synchroniserExistants([SegmentExistant('a', Bornes(500, 3500))]);
      expect(s.redicter('a').bornes, Bornes(500, 3500));
    });
  });

  group('Dictée sans nouvelle écoute', () {
    test('au tout début : choix du passage requis', () {
      final s = SuiviSegment();
      final d = dicte(s);
      expect(d, isA<ChoixPassageRequis>());
      expect((d as ChoixPassageRequis).dernierSousTitre, isNull);
    });

    test('juste après un sous-titre posé : on demande quel passage', () {
      final s = SuiviSegment();
      joue(s, 4000);
      s.valider(propose(dicte(s)), id: 'a');
      final d = dicte(s) as ChoixPassageRequis;
      expect(d.dernierSousTitre?.id, 'a');
      expect(d.positionMs, 4000);
    });

    test('le choix de l\'utilisateur donne des bornes manuelles', () {
      final s = SuiviSegment();
      joue(s, 4000);
      s.valider(propose(dicte(s)), id: 'a');
      final d = dicte(s) as ChoixPassageRequis;
      final suite = d.choisir(Bornes(4000, 6000));
      expect(propose(suite).bornes, Bornes(4000, 6000));
    });

    test('le choix d\'un passage déjà sous-titré est un chevauchement', () {
      final s = SuiviSegment();
      joue(s, 4000);
      s.valider(propose(dicte(s)), id: 'a');
      final d = dicte(s) as ChoixPassageRequis;
      expect(d.choisir(Bornes(1000, 3000)), isA<ChevauchementDetecte>());
    });

    test('annuler le choix : rien n\'est posé', () {
      final s = SuiviSegment();
      expect((dicte(s) as ChoixPassageRequis).annuler(), isA<Annulation>());
    });

    test('deux dictées de suite sans écoute : toujours demandé', () {
      final s = SuiviSegment();
      joue(s, 3000);
      s.valider(propose(dicte(s)), id: 'a');
      expect(dicte(s), isA<ChoixPassageRequis>());
      expect(dicte(s), isA<ChoixPassageRequis>());
    });
  });

  group('États et erreurs', () {
    test('finDictee sans debutDictee', () {
      expect(SuiviSegment().finDictee, throwsStateError);
    });

    test('debutDictee deux fois', () {
      final s = SuiviSegment()..debutDictee();
      expect(s.debutDictee, throwsStateError);
    });

    test('saut pendant la dictée refusé', () {
      final s = SuiviSegment()..debutDictee();
      expect(() => s.saut(100), throwsStateError);
    });

    test('lecture pendant la dictée ignorée', () {
      final s = SuiviSegment();
      joue(s, 2000);
      s.debutDictee();
      s.lecture(5000);
      expect(s.positionMs, 2000);
      expect(s.finSegmentMs, 2000);
    });

    test('annulerDictee conserve l\'écoute', () {
      final s = SuiviSegment();
      joue(s, 2000);
      s.debutDictee();
      s.annulerDictee();
      expect(propose(dicte(s)).bornes, Bornes(0, 2000));
    });

    test('valider pendant la dictée refusé', () {
      final s = SuiviSegment();
      joue(s, 2000);
      final b = propose(dicte(s));
      s.debutDictee();
      expect(() => s.valider(b, id: 'a'), throwsStateError);
    });

    test('une lecture en arrière est traitée comme un saut', () {
      final s = SuiviSegment();
      joue(s, 5000);
      final r = s.lecture(1000);
      expect(r.nouveauSegment, isFalse);
      expect(s.positionMs, 1000);
      expect(s.finSegmentMs, 5000);
    });

    test('position négative refusée', () {
      expect(() => SuiviSegment().saut(-1), throwsArgumentError);
      expect(() => SuiviSegment().lecture(-1), throwsArgumentError);
    });
  });
}
