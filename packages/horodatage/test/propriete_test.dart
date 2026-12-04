// Test de propriété : des scénarios d'écoute générés (graine fixe) sont
// rejoués dans le suivi, et chaque sous-titre posé est comparé à une vérité
// terrain à 0,3 s près (critère des 50 segments du cahier des charges).
//
// La vérité terrain est calculée par le générateur, indépendamment du suivi :
// c'est le passage que la personne a réellement écouté. Les positions
// transmises au suivi sont bruitées (gigue du lecteur) pour que le test ne
// soit pas une simple égalité exacte.
import 'dart:math';

import 'package:horodatage/horodatage.dart';
import 'package:test/test.dart';

const toleranceMs = 300;
const nbScenarios = 100;
const segmentsParScenario = 10;

class Verite {
  Verite(this.id, this.debut, this.fin);
  final String id;
  final int debut;
  final int fin;
}

class Banc {
  Banc(int graine) : r = Random(graine);

  final Random r;
  final suivi = SuiviSegment();
  final verites = <Verite>[];
  int dernierTick = 0;
  int compteur = 0;
  int segmentsVerifies = 0;

  int entre(int a, int b) => b <= a ? a : a + r.nextInt(b - a + 1);

  /// Position vraie [vrai] transmise avec une gigue, jamais en arrière du
  /// dernier tick (le lecteur avance).
  int tick(int vrai) {
    final bruit = entre(-80, 80);
    final p = max(0, max(dernierTick, vrai + bruit));
    dernierTick = p;
    return p;
  }

  /// Lit de la position vraie [de] à [a] par pas variables, avec des
  /// pauses/reprises aléatoires qui ne doivent rien changer.
  void lit(int de, int a) {
    var t = de;
    while (t < a) {
      t = min(a, t + entre(100, 500));
      suivi.lecture(tick(t));
      if (r.nextInt(12) == 0) {
        suivi.pause();
        suivi.reprise();
      }
    }
  }

  /// Saut avec une imprécision d'atterrissage de ±50 ms.
  ResultatDeplacement saute(int vrai) {
    final p = max(0, vrai + entre(-50, 50));
    dernierTick = p;
    return suivi.saut(p);
  }

  void ecart(String quoi, int obtenu, int attendu, int scenario) {
    expect((obtenu - attendu).abs(), lessThanOrEqualTo(toleranceMs),
        reason: 'scénario $scenario : $quoi obtenu=$obtenu attendu=$attendu');
  }

  void joue(int scenario) {
    var t = 0; // début vrai du segment courant (fin du sous-titre précédent)
    var pos = 0; // position vraie du lecteur
    for (var i = 0; i < segmentsParScenario; i++) {
      var apresSaut = false;
      Bornes? passageSaute;

      // Saut en avant : le passage sauté reste sans sous-titre.
      if (i > 0 && r.nextInt(5) == 0) {
        final cible = max(pos, t) + entre(4000, 20000);
        final res = saute(cible);
        expect(res.nouveauSegment, isTrue, reason: 'scénario $scenario');
        passageSaute = res.passageSansSousTitre;
        expect(passageSaute, isNotNull, reason: 'scénario $scenario');
        ecart('début du passage sauté', passageSaute!.debutMs, t, scenario);
        ecart('fin du passage sauté', passageSaute.finMs, cible, scenario);
        pos = cible;
        apresSaut = true;
        t = cible;
      }
      final debutVrai = t;
      final finVraie = max(t + entre(2000, 15000), pos + 2000);

      // Retour en arrière avant le début, dans un passage sans sous-titre :
      // seulement après un saut en avant (sinon on relit un sous-titre posé).
      var extension = 0;
      var accepterExtension = false;
      if (apresSaut && r.nextInt(3) == 0) {
        final ecartSaut = debutVrai - verites.last.fin;
        extension = entre(800, min(3000, ecartSaut - 1000));
        accepterExtension = r.nextBool();
        pos = debutVrai - extension;
        saute(pos);
      } else if (i > 0 && !apresSaut && r.nextInt(4) == 0) {
        // Relecture de la fin du sous-titre précédent : n'étend rien.
        pos = debutVrai -
            entre(300, min(2000, debutVrai - verites.last.debut - 300));
        saute(pos);
      }

      // Écoute du segment, avec un éventuel retour interne et sa relecture.
      final reste = finVraie - pos;
      final milieu = pos + entre(reste ~/ 3, 2 * reste ~/ 3);
      lit(pos, milieu);
      if (r.nextInt(3) == 0) {
        final atterrissage = debutVrai + entre(0, milieu - debutVrai - 300);
        saute(atterrissage);
        lit(atterrissage, milieu);
      }
      lit(milieu, finVraie);
      pos = finVraie;

      // Dictée : sa durée ne passe nulle part dans l'API ; des ticks tardifs
      // sont ignorés.
      final manuelles = r.nextInt(10) == 0;
      Bornes? bornesManuelles;
      var debutAttendu = debutVrai;
      var finAttendue = finVraie;
      if (manuelles) {
        final longueur = finVraie - debutVrai;
        debutAttendu = debutVrai + entre(200, longueur ~/ 3);
        finAttendue = finVraie - entre(0, longueur ~/ 3);
        bornesManuelles = Bornes(debutAttendu, finAttendue);
      }
      // Retour dans le passage déjà écouté juste avant de dicter, dans la
      // partie qui sera sous-titrée (relire un passage resté sans sous-titre
      // étendrait le début : cas couverts à part).
      if (r.nextInt(4) == 0) {
        pos = debutAttendu + entre(0, finVraie - debutAttendu - 300);
        saute(pos);
      }
      suivi.debutDictee();
      for (var k = entre(0, 5); k > 0; k--) {
        suivi.lecture(dernierTick + entre(0, 5000));
      }
      var decision = suivi.finDictee(bornesManuelles: bornesManuelles);

      if (extension > 0 && !manuelles) {
        expect(decision, isA<ConfirmationRequise>(),
            reason: 'scénario $scenario : extension attendue');
        final c = decision as ConfirmationRequise;
        if (accepterExtension) {
          decision = c.etendre();
          debutAttendu = debutVrai - extension;
        } else {
          decision = c.garder();
        }
      }
      expect(decision, isA<BornesProposees>(),
          reason:
              'scénario $scenario : segment $i, décision $decision ${suivi.existants.isEmpty ? "" : suivi.existants.last} ext=$extension acc=$accepterExtension skip=$apresSaut man=$manuelles');
      final b = decision as BornesProposees;
      expect(b.idsARemplacer, isEmpty);
      ecart('début du segment $i', b.bornes.debutMs, debutAttendu, scenario);
      ecart('fin du segment $i', b.bornes.finMs, finAttendue, scenario);
      if (passageSaute != null) {
        expect(b.passagesSansSousTitre, isNotEmpty,
            reason: 'scénario $scenario : passage sauté non signalé');
      }

      final id = 's${compteur++}';
      suivi.valider(b, id: id);
      verites.add(Verite(id, debutAttendu, finAttendue));
      segmentsVerifies++;

      // Redictée occasionnelle d'un sous-titre existant : bornes inchangées.
      if (r.nextInt(5) == 0) {
        final v = verites[r.nextInt(verites.length)];
        final red = suivi.redicter(v.id);
        ecart('début de la redictée', red.bornes.debutMs, v.debut, scenario);
        ecart('fin de la redictée', red.bornes.finMs, v.fin, scenario);
      }

      t = finAttendue;
    }
  }
}

void main() {
  test('$nbScenarios scénarios générés : bornes à ${toleranceMs / 1000} s près',
      () {
    var total = 0;
    for (var s = 0; s < nbScenarios; s++) {
      final banc = Banc(1000 + s);
      banc.joue(s);
      total += banc.segmentsVerifies;
    }
    expect(total, nbScenarios * segmentsParScenario);
    expect(total, greaterThanOrEqualTo(50));
  });

  test('les scénarios sont reproductibles', () {
    String trace(int graine) {
      final banc = Banc(graine)..joue(0);
      return banc.suivi.existants.map((e) => e.bornes.toString()).join(';');
    }

    expect(trace(7), trace(7));
  });
}
