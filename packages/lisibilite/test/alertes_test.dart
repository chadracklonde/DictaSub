import 'package:lisibilite/lisibilite.dart';
import 'package:test/test.dart';

void main() {
  group('comptage des caractères (graphèmes)', () {
    test('accents précomposés et décomposés comptent pour un', () {
      expect(compterCaracteres('é'), 1); // U+00E9
      expect(compterCaracteres('é'), 1); // e + accent combinant
      expect(compterCaracteres('élève à Noël'), 12);
      expect(compterCaracteres('ÇA VA ?'), 7);
    });

    test('emoji composés, drapeaux et familles comptent pour un', () {
      expect(compterCaracteres('👨‍👩‍👧'), 1);
      expect(compterCaracteres('🇨🇩'), 1);
      expect(compterCaracteres('👍🏽'), 1);
      expect(compterCaracteres('Bonjour 🇨🇩!'), 10);
    });

    test('swahili et ponctuation française', () {
      expect(compterCaracteres('Habari za asubuhi, rafiki yangu?'), 32);
      expect(compterCaracteres('« Quoi ? »'), 10);
    });
  });

  group('nombre de lignes', () {
    test('deux lignes : pas d\'alerte', () {
      expect(analyserLisibilite(texte: 'Bonjour\ntout le monde', dureeMs: 5000),
          isEmpty);
    });

    test('trois lignes : alerte avec valeur et limite', () {
      final a = analyserLisibilite(texte: 'un\ndeux\ntrois', dureeMs: 5000);
      expect(a, hasLength(1));
      expect(a.single.type, TypeAlerte.nombreDeLignes);
      expect(a.single.valeur, 3);
      expect(a.single.limite, 2);
      expect(a.single.message, '3 lignes (maximum 2)');
    });

    test('retours à la ligne en début et fin ignorés, \\r\\n accepté', () {
      expect(
          analyserLisibilite(texte: '\n\nun\r\ndeux\r\n\n', dureeMs: 5000),
          isEmpty);
    });

    test('texte vide ou blanc : aucune alerte, même sur durée nulle', () {
      expect(analyserLisibilite(texte: '', dureeMs: 0), isEmpty);
      expect(analyserLisibilite(texte: '  \n ', dureeMs: 0), isEmpty);
    });
  });

  group('longueur de ligne', () {
    test('42 caractères exactement : accepté, 43 : alerte', () {
      final l42 = 'a' * 42;
      expect(analyserLisibilite(texte: l42, dureeMs: 10000), isEmpty);
      final a = analyserLisibilite(texte: '${l42}b', dureeMs: 10000);
      expect(a, hasLength(1));
      expect(a.single.type, TypeAlerte.longueurDeLigne);
      expect(a.single.valeur, 43);
      expect(a.single.limite, 42);
      expect(a.single.ligne, 1);
      expect(a.single.message, 'Ligne 1 : 43 caractères (maximum 42)');
    });

    test('compte les graphèmes, pas les points de code', () {
      // 42 « é » décomposés = 84 points de code UTF-16 mais 42 graphèmes.
      final ligne = 'é' * 42;
      expect(ligne.length, 84);
      expect(analyserLisibilite(texte: ligne, dureeMs: 10000), isEmpty);
    });

    test('42 emoji composés passent, 43 non', () {
      expect(analyserLisibilite(texte: '👨‍👩‍👧' * 42, dureeMs: 20000), isEmpty);
      expect(
          analyserLisibilite(texte: '👨‍👩‍👧' * 43, dureeMs: 20000)
              .map((a) => a.type),
          [TypeAlerte.longueurDeLigne]);
    });

    test('indique le numéro de la ligne fautive', () {
      final a = analyserLisibilite(
          texte: 'court\n${'x' * 50}', dureeMs: 20000);
      expect(a.single.ligne, 2);
      expect(a.single.valeur, 50);
    });
  });

  group('vitesse de lecture', () {
    test('17 car./s exactement : accepté', () {
      expect(analyserLisibilite(texte: 'a' * 17, dureeMs: 1000), isEmpty);
      expect(analyserLisibilite(texte: 'a' * 34, dureeMs: 2000), isEmpty);
    });

    test('au-dessus : alerte avec valeur mesurée et limite', () {
      final a = analyserLisibilite(texte: 'a' * 36, dureeMs: 2000);
      expect(a, hasLength(1));
      expect(a.single.type, TypeAlerte.vitesseDeLecture);
      expect(a.single.valeur, closeTo(18, 1e-9));
      expect(a.single.limite, 17);
      expect(a.single.message,
          'Lecture trop rapide : 18 caractères par seconde (maximum 17)');
    });

    test('les espaces comptent, pas les retours à la ligne', () {
      // « ab cd » = 5 graphèmes ; sur 2 lignes, « ab\ncd » = 4.
      expect(
          analyserLisibilite(
              texte: 'ab cd',
              dureeMs: 1000,
              config: const ConfigurationLisibilite(maxCaracteresParSeconde: 4)),
          hasLength(1));
      expect(
          analyserLisibilite(
              texte: 'ab\ncd',
              dureeMs: 1000,
              config: const ConfigurationLisibilite(maxCaracteresParSeconde: 4)),
          isEmpty);
    });

    test('durée nulle avec texte : alerte de vitesse infinie', () {
      final a = analyserLisibilite(texte: 'Oui', dureeMs: 0);
      expect(a.single.type, TypeAlerte.vitesseDeLecture);
      expect(a.single.valeur, double.infinity);
      expect(a.single.message, contains('Durée nulle'));
    });

    test('valeur décimale affichée avec une virgule', () {
      final a = analyserLisibilite(texte: 'a' * 25, dureeMs: 1400);
      expect(a.single.message, contains('17,9'));
    });
  });

  group('configuration réglable', () {
    const stricte = ConfigurationLisibilite(
        maxLignes: 1, maxCaracteresParLigne: 20, maxCaracteresParSeconde: 10);

    test('valeurs par défaut du cahier des charges', () {
      const c = ConfigurationLisibilite();
      expect(c.maxLignes, 2);
      expect(c.maxCaracteresParLigne, 42);
      expect(c.maxCaracteresParSeconde, 17);
    });

    test('plusieurs alertes cumulées, chacune avec sa limite', () {
      final a = analyserLisibilite(
          texte: '${'x' * 25}\n${'y' * 5}', dureeMs: 1000, config: stricte);
      expect(a.map((e) => e.type), [
        TypeAlerte.nombreDeLignes,
        TypeAlerte.longueurDeLigne,
        TypeAlerte.vitesseDeLecture,
      ]);
      expect(a[0].limite, 1);
      expect(a[1].limite, 20);
      expect(a[2].limite, 10);
      expect(a[2].valeur, closeTo(30, 1e-9));
    });

    test('copieAvec et égalité', () {
      final c = const ConfigurationLisibilite().copieAvec(maxLignes: 3);
      expect(c.maxLignes, 3);
      expect(c.maxCaracteresParLigne, 42);
      expect(c, const ConfigurationLisibilite(maxLignes: 3));
    });
  });

  group('textes réels', () {
    test('français accentué, 2 lignes de 38 caractères sur 5 s : correct', () {
      final a = analyserLisibilite(
          texte: 'Nous sommes arrivés à l\'école hier soir,\n'
              'après une longue journée à Kinshasa.',
          dureeMs: 5000);
      expect(a, isEmpty);
    });

    test('swahili : ligne trop longue repérée', () {
      final a = analyserLisibilite(
          texte:
              'Tunashukuru sana kwa ukarimu wenu wote mliotuonyesha jana usiku',
          dureeMs: 6000);
      expect(a.map((e) => e.type), [TypeAlerte.longueurDeLigne]);
      expect(a.single.valeur, 63);
    });
  });
}
