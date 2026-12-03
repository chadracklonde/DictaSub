import 'dart:io';
import 'dart:math';

import 'package:lisibilite/lisibilite.dart';
import 'package:test/test.dart';

import 'aide_verification.dart';

const _motsFr = [
  'été', 'élève', 'à', 'où', 'Noël', 'cœur', 'garçon', 'naïve', 'être',
  "l'école", "aujourd'hui", 'peut-être', 'très', 'Kinshasa', 'Zoé', 'ça',
];
const _motsSw = [
  'habari', 'rafiki', 'asubuhi', 'tunashukuru', 'wananchi', 'mliotuonyesha',
  'shuleni', 'kijijini', 'ukarimu', 'watoto', 'changamoto', 'sote', 'ya',
];
const _motsSpeciaux = [
  'été', // accents combinants
  '\u{1F468}‍\u{1F469}‍\u{1F467}', // emoji famille
  '\u{1F1E8}\u{1F1E9}', // drapeau
  '«', '»', '?', '—',
  'supercalifragilisticexpialidocious-et-encore-un-mot-vraiment-beaucoup-trop-long',
];
const _ponctuations = ['', '', '', '', ',', '.', '?', '!', ';', ':', '…'];
const _blancs = [' ', ' ', ' ', '  ', '\n', '\t', '  '];

String _texteAleatoire(Random r, {required bool ponctue}) {
  final nb = switch (r.nextInt(10)) {
    0 => 0,
    1 => 1 + r.nextInt(3),
    < 8 => 5 + r.nextInt(120),
    _ => 300 + r.nextInt(900),
  };
  final langue = r.nextInt(4);
  final sb = StringBuffer();
  for (var i = 0; i < nb; i++) {
    final String mot;
    switch (langue) {
      case 0:
        mot = _motsFr[r.nextInt(_motsFr.length)];
      case 1:
        mot = _motsSw[r.nextInt(_motsSw.length)];
      case 2:
        mot = r.nextBool()
            ? _motsFr[r.nextInt(_motsFr.length)]
            : _motsSw[r.nextInt(_motsSw.length)];
      default:
        mot = r.nextInt(6) == 0
            ? _motsSpeciaux[r.nextInt(_motsSpeciaux.length)]
            : _motsFr[r.nextInt(_motsFr.length)];
    }
    sb.write(mot);
    if (ponctue) sb.write(_ponctuations[r.nextInt(_ponctuations.length)]);
    sb.write(_blancs[r.nextInt(_blancs.length)]);
  }
  return sb.toString();
}

// Pour une campagne plus large : GRAINE=5 ESSAIS=5000 dart test
final _graine = int.tryParse(Platform.environment['GRAINE'] ?? '') ?? 20261203;
final _essais = int.tryParse(Platform.environment['ESSAIS'] ?? '') ?? 400;

void main() {
  test('propriétés : propositions aléatoires respectent tous les invariants',
      () {
    final r = Random(_graine);
    for (var essai = 0; essai < _essais; essai++) {
      final config = ConfigurationLisibilite(
        maxLignes: 1 + r.nextInt(3),
        maxCaracteresParLigne:
            r.nextInt(5) == 0 ? 1 + r.nextInt(8) : 15 + r.nextInt(50),
        maxCaracteresParSeconde: 5 + r.nextInt(30).toDouble(),
      );
      final texte = _texteAleatoire(r, ponctue: r.nextInt(3) != 0);
      final debut = r.nextInt(5000000);
      final duree = switch (r.nextInt(6)) {
        0 => 0,
        1 => r.nextInt(5),
        2 => 1 + r.nextInt(100),
        _ => 1000 + r.nextInt(3600000),
      };
      final fin = debut + duree;
      final strategie = StrategieRepartition.values[r.nextInt(2)];
      final pauses = <IntervalleSilence>[];
      for (var i = 0, n = r.nextInt(40); i < n; i++) {
        final d = debut - 2000 + r.nextInt(duree + 4000);
        pauses.add(IntervalleSilence(d, d + r.nextInt(3000) - 200));
      }
      final contexte = 'essai $essai $config $debut-$fin $strategie '
          '${texte.length} car.';
      try {
        final p = proposerDecoupage(
          texte: texte,
          debutMs: debut,
          finMs: fin,
          config: config,
          strategie: strategie,
          pauses: pauses,
        );
        verifierProposition(p, texte, debut, fin, config);
      } catch (e) {
        fail('$contexte : $e');
      }
    }
  });

  test('propriété : le texte joint (sans blancs) est celui de la dictée', () {
    final r = Random(7);
    for (var i = 0; i < 100; i++) {
      final texte = _texteAleatoire(r, ponctue: true);
      final p = proposerDecoupage(texte: texte, debutMs: 0, finMs: 600000);
      expect(sansBlancs(p.segments.map((s) => s.texte).join()),
          sansBlancs(texte));
    }
  });

  test('propriété : la proposition est déterministe', () {
    final r = Random(99);
    for (var i = 0; i < 50; i++) {
      final texte = _texteAleatoire(r, ponctue: true);
      String resume() => proposerDecoupage(
              texte: texte,
              debutMs: 100,
              finMs: 900000,
              strategie: StrategieRepartition.pauses,
              pauses: const [IntervalleSilence(5000, 5400)])
          .segments
          .map((s) => '${s.debutMs}-${s.finMs}:${s.texte}')
          .join('|');
      expect(resume(), resume());
    }
  });

  test('propriété : un texte qui tient reste en un seul sous-titre', () {
    final r = Random(5);
    for (var i = 0; i < 100; i++) {
      final n = 1 + r.nextInt(80);
      final texte = List.generate(n, (_) => 'é').join();
      final p = proposerDecoupage(texte: texte, debutMs: 0, finMs: 30000);
      expect(p.segments, hasLength(1));
    }
  });
}
