import 'package:characters/characters.dart';
import 'package:lisibilite/lisibilite.dart';
import 'package:test/test.dart';

import 'aide_verification.dart';

String _phrases(int n) => List.generate(
    n,
    (i) => 'Phrase numéro ${i + 1} : l\'été à Goma, c\'était très agréable '
        'pour les élèves.').join(' ');

void main() {
  const config = ConfigurationLisibilite();

  group('cas simples', () {
    test('un texte court reste en un seul sous-titre sur tout le passage', () {
      final p = proposerDecoupage(
          texte: 'Bonjour à tous.', debutMs: 1000, finMs: 4000);
      expect(p.decoupageNecessaire, isFalse);
      expect(p.segments.single.texte, 'Bonjour à tous.');
      expect(p.segments.single.debutMs, 1000);
      expect(p.segments.single.finMs, 4000);
      expect(p.respecteLesLimites, isTrue);
    });

    test('texte vide ou blanc : aucune proposition de segment', () {
      expect(proposerDecoupage(texte: '', debutMs: 0, finMs: 1000).segments,
          isEmpty);
      expect(
          proposerDecoupage(texte: ' \n\t ', debutMs: 0, finMs: 1000).segments,
          isEmpty);
    });

    test('un texte sur deux lignes est équilibré, sans être découpé', () {
      final p = proposerDecoupage(
          texte: 'Nous sommes arrivés hier soir à Kinshasa après une longue route',
          debutMs: 0,
          finMs: 6000);
      expect(p.decoupageNecessaire, isFalse);
      final lignes = p.segments.single.texte.split('\n');
      expect(lignes, hasLength(2));
      expect((lignes[0].length - lignes[1].length).abs(), lessThan(12));
    });

    test('bornes invalides : ArgumentError', () {
      expect(() => proposerDecoupage(texte: 'a', debutMs: 10, finMs: 5),
          throwsArgumentError);
      expect(() => proposerDecoupage(texte: 'a', debutMs: -1, finMs: 5),
          throwsArgumentError);
    });

    test('passage de durée nulle : un seul segment, alerte de vitesse', () {
      final p = proposerDecoupage(
          texte: _phrases(3), debutMs: 500, finMs: 500);
      expect(p.segments, hasLength(1));
      expect(p.segments.single.debutMs, 500);
      expect(p.segments.single.finMs, 500);
    });

    test('moins de 1 ms par segment : pas de découpage', () {
      final p = proposerDecoupage(texte: _phrases(4), debutMs: 0, finMs: 2);
      expect(p.segments, hasLength(1));
    });
  });

  group('coupures aux phrases puis aux ponctuations puis aux mots', () {
    test('coupe en fin de phrase quand c\'est possible', () {
      const texte = 'Je suis rentré tard hier soir à la maison. '
          'Ma mère m\'attendait avec un bon repas chaud. '
          'Nous avons mangé ensemble avant de dormir.';
      final p = proposerDecoupage(texte: texte, debutMs: 0, finMs: 12000);
      expect(p.decoupageNecessaire, isTrue);
      for (final s in p.segments.take(p.segments.length - 1)) {
        expect(s.texte.trimRight().endsWith('.'), isTrue,
            reason: 'coupure hors fin de phrase : ${s.texte}');
      }
      verifierProposition(p, texte, 0, 12000, config);
    });

    test('à défaut de phrase, coupe à la virgule', () {
      const texte = 'Quand nous sommes partis de la ville ce matin-là, '
          'il pleuvait beaucoup sur la route qui mène au village, '
          'et personne ne parlait dans la voiture';
      final p = proposerDecoupage(texte: texte, debutMs: 0, finMs: 12000);
      expect(p.decoupageNecessaire, isTrue);
      for (final s in p.segments.take(p.segments.length - 1)) {
        expect(s.texte.trimRight().endsWith(','), isTrue,
            reason: 'coupure hors virgule : ${s.texte}');
      }
      verifierProposition(p, texte, 0, 12000, config);
    });

    test('sans ponctuation : coupe entre deux mots, jamais dans un mot', () {
      final texte = List.generate(60, (i) => 'neno${i + 1}').join(' ');
      final p = proposerDecoupage(texte: texte, debutMs: 0, finMs: 30000);
      expect(p.decoupageNecessaire, isTrue);
      final mots = texte.split(' ').toSet();
      for (final s in p.segments) {
        for (final mot in s.texte.split(RegExp(r'\s+'))) {
          expect(mots, contains(mot));
        }
      }
      verifierProposition(p, texte, 0, 30000, config);
    });

    test('les abréviations et initiales ne sont pas des fins de phrase', () {
      const texte = 'M. Dupont et Mme. Kasongo ont rencontré Dr. Mwamba hier '
          'à Bukavu pour parler du projet commun de l\'école primaire.';
      final p = proposerDecoupage(texte: texte, debutMs: 0, finMs: 12000);
      for (final s in p.segments) {
        final m = RegExp(r'(^|\s)(M\.|Mme\.|Dr\.)\s*$').hasMatch(s.texte);
        expect(m, isFalse, reason: 'coupe après abréviation : ${s.texte}');
      }
      verifierProposition(p, texte, 0, 12000, config);
    });

    test('l\'espace insécable française reste collée à sa ponctuation', () {
      const texte = 'Est-ce que vous venez demain ? '
          'Oui, je viens avec mes amis de Goma ; ils sont très contents '
          'de cette occasion rare.';
      final p = proposerDecoupage(texte: texte, debutMs: 0, finMs: 12000);
      final tout = p.segments.map((s) => s.texte).join('\n');
      expect(tout, contains('demain ?'));
      expect(tout, contains('Goma ;'));
      verifierProposition(p, texte, 0, 12000, config);
    });

    test('un mot plus long qu\'une ligne est coupé entre graphèmes', () {
      final mot = 'é' * 100;
      final p = proposerDecoupage(texte: mot, debutMs: 0, finMs: 20000);
      expect(p.segments.map((s) => s.texte.replaceAll('\n', '')).join(), mot);
      for (final s in p.segments) {
        for (final l in s.texte.split('\n')) {
          expect(l.characters.length, lessThanOrEqualTo(42));
        }
      }
      verifierProposition(p, mot, 0, 20000, config);
    });

    test('ne coupe jamais un graphème (accent combinant, emoji composé)', () {
      final texte = List.generate(
          80,
          (i) => 'e\u0301te\u0301 \u{1F468}\u200D\u{1F469}\u200D\u{1F467} '
              '\u{1F1E8}\u{1F1E9}').join(' ');
      final p = proposerDecoupage(texte: texte, debutMs: 0, finMs: 60000);
      final rejoint = p.segments.map((s) => s.texte).join(' ');
      // Chaque segment ne contient que des graphèmes entiers du texte source.
      expect(rejoint.characters.where((c) => c.trim().isNotEmpty).toSet(),
          texte.characters.where((c) => c.trim().isNotEmpty).toSet());
      verifierProposition(p, texte, 0, 60000, config);
    });
  });

  group('proportionnelle', () {
    test('durées proportionnelles à la longueur du texte', () {
      // Deux phrases de 40 et 80 graphèmes sans espaces superflus.
      final a = '${'a' * 38}. ';
      final b = '${'b' * 20} ${'c' * 20} ${'d' * 20} ${'e' * 17}.';
      final texte = a + b;
      final p = proposerDecoupage(
          texte: texte,
          debutMs: 0,
          finMs: 12000,
          config: const ConfigurationLisibilite(
              maxLignes: 1, maxCaracteresParLigne: 85));
      expect(p.segments.length, greaterThanOrEqualTo(1));
      verifierProposition(p, texte, 0, 12000,
          const ConfigurationLisibilite(maxLignes: 1, maxCaracteresParLigne: 85));
    });

    test('deux segments égaux : coupe au milieu du passage', () {
      final texte = '${'a' * 40}. ${'b' * 40}.';
      final cfg = const ConfigurationLisibilite(
          maxLignes: 1, maxCaracteresParLigne: 45);
      final p = proposerDecoupage(
          texte: texte, debutMs: 2000, finMs: 12000, config: cfg);
      expect(p.segments, hasLength(2));
      expect(p.segments[0].finMs, 7000);
      expect(p.segments[1].debutMs, 7000);
      verifierProposition(p, texte, 2000, 12000, cfg);
    });

    test('segments de 1 sur 3 : 1/4 - 3/4 selon la longueur', () {
      final texte = '${'a' * 20}. ${'b' * 60}.';
      final cfg = const ConfigurationLisibilite(
          maxLignes: 1, maxCaracteresParLigne: 65);
      final p = proposerDecoupage(
          texte: texte, debutMs: 0, finMs: 8000, config: cfg);
      expect(p.segments, hasLength(2));
      // 21 graphèmes pour le premier, 61 pour le second (point compris).
      expect(p.segments[0].finMs, (8000 * 21 / 82).round());
    });
  });

  group('selon les pauses de la voix', () {
    final cfg = const ConfigurationLisibilite(
        maxLignes: 1, maxCaracteresParLigne: 45);
    final texte = '${'a' * 40}. ${'b' * 40}. ${'c' * 40}.';

    test('coupe au milieu des pauses proches de la proportion', () {
      // Passage 0-30000 ; pauses autour de 10000 et de 20000 (décalées).
      final p = proposerDecoupage(
        texte: texte,
        debutMs: 0,
        finMs: 30000,
        config: cfg,
        strategie: StrategieRepartition.pauses,
        pauses: const [
          IntervalleSilence(11000, 12000),
          IntervalleSilence(21000, 23000),
        ],
      );
      expect(p.strategie, StrategieRepartition.pauses);
      expect(p.segments, hasLength(3));
      expect(p.segments[0].finMs, 11500);
      expect(p.segments[1].finMs, 22000);
      verifierProposition(p, texte, 0, 30000, cfg);
    });

    test('pauses hors bornes ou mal ordonnées : ignorées ou recadrées', () {
      final p = proposerDecoupage(
        texte: texte,
        debutMs: 1000,
        finMs: 31000,
        config: cfg,
        strategie: StrategieRepartition.pauses,
        pauses: const [
          IntervalleSilence(22000, 24000),
          IntervalleSilence(0, 500), // avant le passage
          IntervalleSilence(40000, 50000), // après
          IntervalleSilence(12000, 13000),
          IntervalleSilence(12500, 13500), // chevauche la précédente
          IntervalleSilence(5000, 5000), // vide
        ],
      );
      verifierProposition(p, texte, 1000, 31000, cfg);
      expect(p.segments[0].finMs, 12750); // 12000-13500 fusionnées
      expect(p.segments[1].finMs, 23000);
    });

    test('pause trop éloignée de la proportion : on ne s\'y accroche pas', () {
      final p = proposerDecoupage(
        texte: texte,
        debutMs: 0,
        finMs: 30000,
        config: cfg,
        strategie: StrategieRepartition.pauses,
        pauses: const [IntervalleSilence(500, 800)], // près du début
      );
      verifierProposition(p, texte, 0, 30000, cfg);
      // Les coupes restent proches de 1/3 et 2/3 de la parole.
      expect(p.segments[0].finMs, inInclusiveRange(8000, 12000));
    });

    test('silence en tête et en queue : coupes sur l\'horloge de parole', () {
      final p = proposerDecoupage(
        texte: texte,
        debutMs: 0,
        finMs: 30000,
        config: cfg,
        strategie: StrategieRepartition.pauses,
        pauses: const [
          IntervalleSilence(0, 3000),
          IntervalleSilence(27000, 30000),
        ],
      );
      // Parole 3000-27000 : coupes à 1/3 et 2/3 de ces 24 s.
      expect(p.segments[0].finMs, 11000);
      expect(p.segments[1].finMs, 19000);
      verifierProposition(p, texte, 0, 30000, cfg);
    });

    test('sans pause ou passage tout en silence : repli proportionnel', () {
      final vide = proposerDecoupage(
          texte: texte,
          debutMs: 0,
          finMs: 30000,
          config: cfg,
          strategie: StrategieRepartition.pauses);
      final prop = proposerDecoupage(
          texte: texte, debutMs: 0, finMs: 30000, config: cfg);
      expect(vide.strategie, StrategieRepartition.proportionnelle);
      expect([for (final s in vide.segments) s.finMs],
          [for (final s in prop.segments) s.finMs]);

      final muet = proposerDecoupage(
          texte: texte,
          debutMs: 0,
          finMs: 30000,
          config: cfg,
          strategie: StrategieRepartition.pauses,
          pauses: const [IntervalleSilence(0, 30000)]);
      expect(muet.strategie, StrategieRepartition.proportionnelle);
      verifierProposition(muet, texte, 0, 30000, cfg);
    });

    test('moins de pauses que de coupes : les coupes restantes sont placées', () {
      final p = proposerDecoupage(
        texte: texte,
        debutMs: 0,
        finMs: 30000,
        config: cfg,
        strategie: StrategieRepartition.pauses,
        pauses: const [IntervalleSilence(9000, 10000)],
      );
      expect(p.segments, hasLength(3));
      expect(p.segments[0].finMs, 9500);
      verifierProposition(p, texte, 0, 30000, cfg);
    });
  });

  group('la proposition ne modifie rien', () {
    test('valeur de retour pure : deux appels donnent le même résultat', () {
      final texte = _phrases(6);
      final a = proposerDecoupage(texte: texte, debutMs: 0, finMs: 40000);
      final b = proposerDecoupage(texte: texte, debutMs: 0, finMs: 40000);
      expect([for (final s in a.segments) '${s.debutMs}|${s.finMs}|${s.texte}'],
          [for (final s in b.segments) '${s.debutMs}|${s.finMs}|${s.texte}']);
    });

    test('les alertes de vitesse restantes sont signalées, pas masquées', () {
      // 500 graphèmes en 5 s : 100 car./s, le découpage n\'y change rien.
      final texte = _phrases(8);
      final p = proposerDecoupage(texte: texte, debutMs: 0, finMs: 5000);
      expect(p.respecteLesLimites, isFalse);
      expect(p.alertes.every((a) => a.type == TypeAlerte.vitesseDeLecture),
          isTrue);
      verifierProposition(p, texte, 0, 5000, config);
    });

    test('durée suffisante : aucune alerte restante', () {
      final texte = _phrases(4);
      final p = proposerDecoupage(texte: texte, debutMs: 0, finMs: 60000);
      expect(p.alertes, isEmpty);
      expect(p.respecteLesLimites, isTrue);
    });
  });

  group('langues et textes extrêmes', () {
    test('français accentué avec guillemets et deux-points', () {
      const texte = '« Où êtes-vous allés cet été ? » demanda-t-elle. '
          '« À Lubumbashi, chez ma tante Zoé ; nous avons visité l\'église '
          'Saint-Étienne et le marché. » Ils sont ensuite rentrés à Bukavu '
          'par le lac, en pirogue.';
      final p = proposerDecoupage(texte: texte, debutMs: 0, finMs: 25000);
      expect(p.decoupageNecessaire, isTrue);
      verifierProposition(p, texte, 0, 25000, config);
    });

    test('swahili', () {
      const texte = 'Habari za asubuhi, rafiki zangu wapendwa. Leo tutazungumza '
          'kuhusu umuhimu wa elimu katika jamii yetu. Watoto wengi hawana '
          'nafasi ya kwenda shuleni, na hii ni changamoto kubwa sana kwetu '
          'sote. Tunaomba msaada wenu ili tuweze kujenga shule mpya kijijini.';
      final p = proposerDecoupage(texte: texte, debutMs: 3000, finMs: 33000);
      expect(p.decoupageNecessaire, isTrue);
      verifierProposition(p, texte, 3000, 33000, config);
      expect(p.respecteLesLimites, isTrue);
    });

    test('texte très long (une heure de dictée), temps rapide', () {
      final texte = _phrases(5000); // ~ 350 000 caractères
      final sw = Stopwatch()..start();
      final p = proposerDecoupage(
          texte: texte, debutMs: 0, finMs: 3600000);
      sw.stop();
      expect(p.segments.length, greaterThan(1000));
      verifierProposition(p, texte, 0, 3600000, config);
      expect(sw.elapsed, lessThan(const Duration(seconds: 20)));
    });

    test('texte très long sans aucune ponctuation ni majuscule', () {
      final texte = List.generate(8000, (i) => 'neno${i % 97}').join(' ');
      final p = proposerDecoupage(
          texte: texte,
          debutMs: 5000,
          finMs: 5000 + 8000 * 400,
          strategie: StrategieRepartition.pauses,
          pauses: [
            for (var t = 10000; t < 3000000; t += 7000)
              IntervalleSilence(t, t + 300)
          ]);
      verifierProposition(p, texte, 5000, 5000 + 8000 * 400, config);
    });

    test('limites réglées : 1 ligne de 20, coupures plus nombreuses', () {
      const cfg =
          ConfigurationLisibilite(maxLignes: 1, maxCaracteresParLigne: 20);
      final texte = _phrases(2);
      final p = proposerDecoupage(
          texte: texte, debutMs: 0, finMs: 30000, config: cfg);
      verifierProposition(p, texte, 0, 30000, cfg);
      expect(p.segments.length, greaterThan(4));
    });

    test('trois lignes autorisées : segments plus longs', () {
      const cfg = ConfigurationLisibilite(maxLignes: 3);
      final texte = _phrases(10);
      final p3 = proposerDecoupage(
          texte: texte, debutMs: 0, finMs: 90000, config: cfg);
      final p2 = proposerDecoupage(texte: texte, debutMs: 0, finMs: 90000);
      verifierProposition(p3, texte, 0, 90000, cfg);
      expect(p3.segments.length, lessThan(p2.segments.length));
    });

    test('espaces et retours à la ligne multiples dans la dictée', () {
      const texte = '  Un   deux\n\ntrois   quatre.\t Cinq  six  ';
      final p = proposerDecoupage(texte: texte, debutMs: 0, finMs: 5000);
      expect(p.segments.single.texte.replaceAll('\n', ' '),
          'Un deux trois quatre. Cinq six');
    });
  });
}
