import 'package:dictasub/onde/boucle.dart';
import 'package:dictasub/onde/fenetre.dart';
import 'package:dictasub/onde/format_temps.dart';
import 'package:dictasub/onde/source_onde_simulee.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('actionBoucle', () {
    ActionBoucle a(int pos, {bool boucle = false, bool ecoute = false}) =>
        actionBoucle(
          positionMs: pos,
          debutMs: 12400,
          finMs: 16800,
          boucle: boucle,
          ecoutePassage: ecoute,
        );

    test('lecture libre : jamais d\'action', () {
      expect(a(20000), ActionBoucle.aucune);
    });

    test('écoute du passage : pause automatique à la fin', () {
      expect(a(16000, ecoute: true), ActionBoucle.aucune);
      expect(a(16800, ecoute: true), ActionBoucle.mettreEnPause);
      expect(a(16950, ecoute: true), ActionBoucle.mettreEnPause);
    });

    test('boucle : retour au début à la fin', () {
      expect(a(16799, boucle: true), ActionBoucle.aucune);
      expect(a(16800, boucle: true), ActionBoucle.revenirAuDebut);
    });

    test('la boucle l\'emporte sur la pause automatique', () {
      expect(a(17000, boucle: true, ecoute: true), ActionBoucle.revenirAuDebut);
    });

    test('un passage vide ne déclenche rien', () {
      expect(
        actionBoucle(
          positionMs: 5,
          debutMs: 5,
          finMs: 5,
          boucle: true,
          ecoutePassage: true,
        ),
        ActionBoucle.aucune,
      );
    });
  });

  test('vitesses : 0,5×, 0,75×, 1×, 1,25× et cycle', () {
    expect(vitessesLecture.map(libelleVitesse), ['0,5×', '0,75×', '1×', '1,25×']);
    expect(vitessesLecture[indiceVitesseNormale], 1.0);
    expect(vitesseSuivante(3), 0);
    expect(vitesseSuivante(0), 1);
  });

  group('formaterTemps', () {
    test('mm:ss,d comme la maquette', () {
      expect(formaterTemps(12400), '00:12,4');
      expect(formaterTemps(2000), '00:02,0');
      expect(formaterTemps(0), '00:00,0');
    });
    test('arrondi au dixième avec retenue', () {
      expect(formaterTemps(59960), '01:00,0');
      expect(formaterTemps(12449), '00:12,4');
      expect(formaterTemps(12450), '00:12,5');
    });
    test('au-delà d\'une heure', () {
      expect(formaterTemps(3723400), '1:02:03,4');
      expect(formaterDuree(3723400), '1:02:03');
      expect(formaterDuree(90000), '01:30');
    });
    test('plage', () {
      expect(formaterPlage(12400, 16800), '00:12,4 → 00:16,8');
    });
  });

  group('debutFenetreOnde', () {
    test('première fenêtre : le passage au tiers, aligné sur la seconde', () {
      expect(
        debutFenetreOnde(
          courante: null,
          fenetreMs: 14000,
          positionMs: 12400,
          passageDebutMs: 12400,
        ),
        8000,
      );
    });
    test('la fenêtre ne bouge pas tant que tout reste visible', () {
      expect(
        debutFenetreOnde(
          courante: 8000,
          fenetreMs: 14000,
          positionMs: 20000,
          passageDebutMs: 12400,
        ),
        8000,
      );
    });
    test('la fenêtre suit quand la tête sort', () {
      expect(
        debutFenetreOnde(
          courante: 8000,
          fenetreMs: 14000,
          positionMs: 22500,
          passageDebutMs: 22000,
        ),
        17000,
      );
    });
    test('jamais avant zéro', () {
      expect(
        debutFenetreOnde(courante: null, fenetreMs: 14000, positionMs: 1000),
        0,
      );
    });
  });

  group('SourceOndeSimulee', () {
    const source = SourceOndeSimulee(dureeMs: 60000);

    test('renvoie le nombre demandé, entre 0 et 1, de façon stable', () async {
      final a = await source.pics(debutMs: 8000, finMs: 22000, nombre: 50);
      final b = await source.pics(debutMs: 8000, finMs: 22000, nombre: 50);
      expect(a, hasLength(50));
      expect(a, b);
      expect(a.every((v) => v >= 0 && v <= 1), isTrue);
    });

    test('les silences simulés sont à zéro, la parole non', () async {
      // 3500-4000 ms : silence du premier cycle.
      final silence = await source.pics(debutMs: 3600, finMs: 3900, nombre: 3);
      expect(silence, everyElement(0));
      final parole = await source.pics(debutMs: 500, finMs: 3000, nombre: 5);
      expect(parole.every((v) => v > 0), isTrue);
    });

    test('hors de la durée : zéro ; fenêtre vide : erreur', () async {
      final apres = await source.pics(debutMs: 70000, finMs: 71000, nombre: 4);
      expect(apres, everyElement(0));
      expect(
        () => source.pics(debutMs: 10, finMs: 10, nombre: 4),
        throwsArgumentError,
      );
      expect(
        () => source.pics(debutMs: 0, finMs: 10, nombre: 0),
        throwsArgumentError,
      );
    });
  });
}
