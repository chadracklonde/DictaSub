import 'package:dictasub/onde/calage.dart';
import 'package:flutter_test/flutter_test.dart';

/// Construit des pics de 100 ms : `P` = parole (0,8), `.` = silence (0).
List<double> pics(String motif) => [
  for (final c in motif.split('')) c == '.' ? 0.0 : 0.8,
];

void main() {
  group('reperer', () {
    test('trouve les silences assez longs et ignore les courts', () {
      // 100 ms par intervalle : silences aux indices 2-4 (300 ms) et 7 (100 ms).
      final s = reperer(
        pics: pics('PP...PP.PP'),
        debutFenetreMs: 1000,
        pasMs: 100,
      );
      expect(s, const [Silence(1200, 1500)]);
    });

    test('un silence qui touche le bord de la fenêtre est gardé', () {
      final s = reperer(
        pics: pics('...PPPP...'),
        debutFenetreMs: 0,
        pasMs: 100,
      );
      expect(s, const [Silence(0, 300), Silence(700, 1000)]);
    });

    test('un pas nul est refusé', () {
      expect(
        () => reperer(pics: const [0], debutFenetreMs: 0, pasMs: 0),
        throwsArgumentError,
      );
    });
  });

  group('proposerCalage', () {
    test('choisit le silence le plus proche et vise son centre', () {
      // Silences : 200-500 (centre 350) et 800-1200 (centre 1000).
      final p = pics('PP...PPP....PPP');
      final c = proposerCalage(
        pics: p,
        debutFenetreMs: 0,
        pasMs: 100,
        bordMs: 700,
      );
      expect(c!.silence, const Silence(800, 1200));
      expect(c.positionMs, 1000);
      expect(c.deplacementMs, 300);
    });

    test('une borne déjà dans un silence est ramenée à son centre', () {
      final c = proposerCalage(
        pics: pics('PP.....PP'),
        debutFenetreMs: 0,
        pasMs: 100,
        bordMs: 300,
      );
      expect(c!.silence, const Silence(200, 700));
      expect(c.positionMs, 450);
    });

    test('rien à moins du rayon : pas de proposition', () {
      final c = proposerCalage(
        pics: pics('PPPPPPPPPP...'),
        debutFenetreMs: 0,
        pasMs: 100,
        bordMs: 100,
        rayonMs: 500,
      );
      expect(c, isNull);
    });

    test('à égale distance, le silence le plus tôt l\'emporte', () {
      // Silences 100-300 et 700-900 ; borne à 500 : distance 200 des deux.
      final c = proposerCalage(
        pics: pics('P..PPPPP..P'),
        debutFenetreMs: 0,
        pasMs: 100,
        bordMs: 500,
      );
      expect(c!.silence, const Silence(100, 300));
    });

    test('sans silence du tout : pas de proposition', () {
      final c = proposerCalage(
        pics: pics('PPPPPPPP'),
        debutFenetreMs: 0,
        pasMs: 100,
        bordMs: 400,
      );
      expect(c, isNull);
    });

    test('le seuil et la durée minimale sont réglables', () {
      final faibles = [0.2, 0.2, 0.2, 0.9];
      expect(
        proposerCalage(pics: faibles, debutFenetreMs: 0, pasMs: 100, bordMs: 100),
        isNull,
      );
      final c = proposerCalage(
        pics: faibles,
        debutFenetreMs: 0,
        pasMs: 100,
        bordMs: 100,
        seuil: 0.3,
      );
      expect(c!.silence, const Silence(0, 300));
    });
  });
}
