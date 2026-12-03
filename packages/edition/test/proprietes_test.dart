import 'dart:math';

import 'package:edition/edition.dart';
import 'package:modele/modele.dart';
import 'package:test/test.dart';

import 'outils.dart';

/// Tests de propriété : des suites aléatoires d'opérations (graine fixe donc
/// reproductibles) vérifient les invariants du document et de l'historique.

const _graines = 300;
const _pas = 40;

Document documentAleatoire(Random r) {
  final n = r.nextInt(12);
  var t = r.nextInt(3) == 0 ? 0 : r.nextInt(2000);
  final liste = <SousTitre>[];
  for (var i = 0; i < n; i++) {
    final duree = r.nextInt(4) == 0 ? 0 : 1 + r.nextInt(3000);
    liste.add(st('s$i', t, t + duree, 'texte $i', r.nextBool() ? 'clip$i.wav' : null));
    t += duree + (r.nextBool() && duree > 0 ? 0 : 1 + r.nextInt(2500));
  }
  return Document.depuis(liste);
}

String? idAleatoire(Random r, Document d) =>
    d.estVide ? null : d.sousTitres[r.nextInt(d.longueur)].id;

int tempsAleatoire(Random r, Document d) {
  final borne = d.estVide ? 5000 : d.sousTitres.last.finMs + 3000;
  return r.nextInt(borne);
}

var _compteur = 0;

/// Une opération au hasard.
Resultat operationAleatoire(Random r, Document d) {
  final id = idAleatoire(r, d) ?? 'inexistant';
  switch (r.nextInt(9)) {
    case 0:
      return d.ajusterBornes(id,
          debutMs: r.nextBool() ? tempsAleatoire(r, d) : null,
          finMs: r.nextBool() ? tempsAleatoire(r, d) : null);
    case 1:
      return d.decaler(r.nextInt(4000) - 2000,
          depuisIndex: d.estVide ? 0 : r.nextInt(d.longueur),
          borner: r.nextBool());
    case 2:
      final a = tempsAleatoire(r, d);
      return d.decalerParTemps(r.nextInt(4000) - 2000,
          depuisMs: a, jusquaMs: r.nextBool() ? a + r.nextInt(8000) : null, borner: r.nextBool());
    case 3:
      return d.corrigerTexte(id, 'texte ${r.nextInt(5)}');
    case 4:
      return d.redicter(id, texte: 'redicté ${r.nextInt(5)}', clipAudio: 'r${r.nextInt(5)}.wav');
    case 5:
      return d.supprimer(id);
    default:
      final debut = tempsAleatoire(r, d);
      return d.inserer(st('n${_compteur++}', debut, debut + r.nextInt(3000), 'neuf'));
  }
}

/// Applique une opération ; sur conflit, choisit au hasard une résolution (ou abandonne).
Edition pas(Random r, Edition e) {
  var res = operationAleatoire(r, e.document);
  for (var essai = 0; essai < 3 && res is Conflit; essai++) {
    final avantConflit = res.document;
    expect(avantConflit, e.document, reason: 'un conflit ne doit rien changer');
    expect(res.concernes, isNotEmpty);
    for (final c in res.concernes) {
      expect(e.document.sousTitres, contains(c));
    }
    if (r.nextInt(4) == 0) return e; // l'appelant annule
    res = res.resoudre(res.resolutionsPossibles[r.nextInt(res.resolutionsPossibles.length)]);
  }
  if (res is Succes) {
    verifierInvariants(res.document);
    return e.appliquer(res);
  }
  return e;
}

void main() {
  group('propriétés', () {
    test('invariants : trié, sans chevauchement, sans temps négatif après toute opération', () {
      for (var g = 0; g < _graines; g++) {
        final r = Random(g);
        var e = Edition(documentAleatoire(r), historique: Historique(limite: 1000));
        for (var i = 0; i < _pas; i++) {
          e = pas(r, e);
          verifierInvariants(e.document);
        }
      }
    });

    test('annuler après n\'importe quelle suite d\'opérations restitue l\'état initial', () {
      for (var g = 0; g < _graines; g++) {
        final r = Random(1000 + g);
        final initial = documentAleatoire(r);
        var e = Edition(initial, historique: Historique(limite: 1000));
        final etats = <Document>[initial];
        for (var i = 0; i < _pas; i++) {
          final suivant = pas(r, e);
          if (!identical(suivant, e)) etats.add(suivant.document);
          e = suivant;
        }
        // Chaque annulation redonne exactement l'état précédent.
        for (var k = etats.length - 2; k >= 0; k--) {
          e = e.annuler()!;
          expect(e.document, etats[k], reason: 'graine $g, annulation vers l\'état $k');
        }
        expect(e.document, initial);
        expect(e.peutAnnuler, isFalse);
        // Et tout rétablir redonne l'état final.
        for (var k = 1; k < etats.length; k++) {
          e = e.retablir()!;
          expect(e.document, etats[k], reason: 'graine $g, rétablissement vers l\'état $k');
        }
        expect(e.peutRetablir, isFalse);
      }
    });

    test('corrigerTexte / redicter ne changent aucun temps, ni l\'ordre, ni les ids', () {
      for (var g = 0; g < _graines; g++) {
        final r = Random(2000 + g);
        var d = documentAleatoire(r);
        for (var i = 0; i < _pas && !d.estVide; i++) {
          final id = idAleatoire(r, d)!;
          final avant = temps(d);
          final ordre = d.sousTitres.map((s) => s.id).toList();
          final res = r.nextBool()
              ? d.corrigerTexte(id, 'x${r.nextInt(1 << 20)}')
              : d.redicter(id, texte: 'y${r.nextInt(1 << 20)}', clipAudio: 'c${r.nextInt(99)}.wav');
          expect(res, isA<Succes>());
          final s = res as Succes;
          expect(temps(s.document), avant);
          expect(s.document.sousTitres.map((x) => x.id).toList(), ordre);
          expect(s.entree.avant[id]!.debutMs, s.entree.apres[id]!.debutMs);
          expect(s.entree.avant[id]!.finMs, s.entree.apres[id]!.finMs);
          expect(s.entree.ids.toList(), [id]);
          d = s.document;
        }
      }
    });

    test('texte/redictée mêlés à d\'autres opérations : les temps ne bougent que par bornes ou décalage', () {
      for (var g = 0; g < _graines; g++) {
        final r = Random(3000 + g);
        var e = Edition(documentAleatoire(r), historique: Historique(limite: 1000));
        for (var i = 0; i < _pas; i++) {
          final avant = temps(e.document);
          final suivant = pas(r, e);
          if (identical(suivant, e) || suivant.historique.passe.isEmpty) {
            e = suivant;
            continue;
          }
          final type = suivant.historique.passe.last.type;
          if (type == TypeOperation.corrigerTexte || type == TypeOperation.redicter) {
            expect(temps(suivant.document), avant);
          }
          e = suivant;
        }
      }
    });

    test('un conflit laisse le document intact et toute résolution réussie donne un document valide', () {
      var conflits = 0, resolus = 0;
      for (var g = 0; g < _graines; g++) {
        final r = Random(4000 + g);
        final d = documentAleatoire(r);
        for (var i = 0; i < _pas; i++) {
          final res = operationAleatoire(r, d);
          if (res is! Conflit) continue;
          conflits++;
          expect(res.document, d);
          for (final resolution in Resolution.values) {
            final s = res.resoudre(resolution);
            if (s is Succes) {
              resolus++;
              verifierInvariants(s.document);
              // l'historique de la résolution est réversible
              expect(s.document.annulerEntree(s.entree), d);
            } else if (s is Conflit) {
              expect(s.document, d);
              expect(s.irreductibles, isNotEmpty);
            }
          }
          // remplacer aboutit toujours
          expect(res.resoudre(Resolution.remplacer), isA<Succes>());
        }
      }
      expect(conflits, greaterThan(200), reason: 'le générateur doit produire des conflits');
      expect(resolus, greaterThan(100));
    });

    test('historique borné : on annule exactement `limite` étapes et on retrouve l\'état d\'il y a `limite` étapes', () {
      for (var g = 0; g < 100; g++) {
        final r = Random(5000 + g);
        final limite = 1 + r.nextInt(8);
        var e = Edition(documentAleatoire(r), historique: Historique(limite: limite));
        final etats = <Document>[e.document];
        for (var i = 0; i < 30; i++) {
          final suivant = pas(r, e);
          if (!identical(suivant, e)) etats.add(suivant.document);
          e = suivant;
          expect(e.historique.passe.length, lessThanOrEqualTo(limite));
        }
        final attendu = min(limite, etats.length - 1);
        var n = 0;
        while (e.peutAnnuler) {
          e = e.annuler()!;
          n++;
        }
        expect(n, attendu);
        expect(e.document, etats[etats.length - 1 - attendu]);
      }
    });

    test('décaler puis décaler en sens inverse redonne le document (sans conflit ni plafond)', () {
      for (var g = 0; g < _graines; g++) {
        final r = Random(6000 + g);
        final d = documentAleatoire(r);
        if (d.estVide) continue;
        final delta = 1 + r.nextInt(5000);
        final res = d.decaler(delta);
        expect(res, isA<Succes>());
        final retour = (res as Succes).document.decaler(-delta);
        expect((retour as Succes).document, d);
      }
    });

    test('les opérations ne modifient jamais le document reçu', () {
      for (var g = 0; g < _graines; g++) {
        final r = Random(7000 + g);
        final d = documentAleatoire(r);
        final copie = Document.depuis(d.sousTitres);
        for (var i = 0; i < 10; i++) {
          operationAleatoire(r, d);
        }
        expect(d, copie);
      }
    });
  });
}
