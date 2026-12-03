import 'dart:convert';

import 'package:formats/formats.dart';
import 'package:modele/modele.dart';
import 'package:test/test.dart';

const _exemples = <SousTitre>[
  SousTitre(id: 'a', debutMs: 0, finMs: 1500, texte: 'Bonjour à tous, ça va ?'),
  SousTitre(
      id: 'b',
      debutMs: 1500,
      finMs: 3999,
      texte: 'Habari za asubuhi, rafiki yangu!\nKaribu sana.'),
  SousTitre(id: 'c', debutMs: 4000, finMs: 4000, texte: 'Œuvre « été » – 😀🎉'),
  SousTitre(
      id: 'd',
      debutMs: 3600000 + 61001,
      finMs: 7200000,
      texte: 'a < b & c > d "ok" <3'),
  SousTitre(id: 'e', debutMs: 360000000, finMs: 360000999, texte: '100 heures'),
];

void main() {
  group('exporterSrt', () {
    test('format, numérotation, temps', () {
      final s = exporterSrt(_exemples.sublist(0, 2));
      expect(
          s,
          '1\n00:00:00,000 --> 00:00:01,500\nBonjour à tous, ça va ?\n\n'
          '2\n00:00:01,500 --> 00:00:03,999\nHabari za asubuhi, rafiki yangu!\nKaribu sana.\n\n');
    });

    test('fin de ligne cohérente CRLF', () {
      final s = exporterSrt(_exemples, finDeLigne: '\r\n');
      expect(s.replaceAll('\r\n', ''), isNot(contains('\n')));
      expect(s.replaceAll('\r\n', ''), isNot(contains('\r')));
      expect(s.endsWith('\r\n\r\n'), isTrue);
    });

    test(
        'trie par début, omet les textes vides, supprime lignes vides internes',
        () {
      final s = exporterSrt(const [
        SousTitre(
            id: '2', debutMs: 2000, finMs: 3000, texte: 'deux\n\n\ntrois'),
        SousTitre(id: '1', debutMs: 0, finMs: 1000, texte: 'un'),
        SousTitre(id: 'v', debutMs: 1000, finMs: 2000, texte: '  \n '),
      ]);
      expect(
          s,
          '1\n00:00:00,000 --> 00:00:01,000\nun\n\n'
          '2\n00:00:02,000 --> 00:00:03,000\ndeux\ntrois\n\n');
    });

    test('liste vide', () => expect(exporterSrt(const []), ''));
  });

  group('exporterVtt', () {
    test('en-tête, point décimal, échappement', () {
      final v = exporterVtt([_exemples[3]]);
      expect(v.startsWith('WEBVTT\n\n'), isTrue);
      expect(v, contains('01:01:01.001 --> 02:00:00.000'));
      expect(v, contains('a &lt; b &amp; c &gt; d "ok" &lt;3'));
    });
  });

  group('importerSrt', () {
    test('aller-retour identique (hors id)', () {
      final r = importerSrt(exporterSrt(_exemples));
      expect(r.propre, isTrue);
      expect(r.sousTitres.length, _exemples.length);
      for (var i = 0; i < _exemples.length; i++) {
        expect(r.sousTitres[i].debutMs, _exemples[i].debutMs);
        expect(r.sousTitres[i].finMs, _exemples[i].finMs);
        expect(r.sousTitres[i].texte, _exemples[i].texte,
            reason: 'sous-titre $i');
      }
    });

    test('aller-retour en CRLF et avec BOM', () {
      final r = importerSrt('﻿${exporterSrt(_exemples, finDeLigne: '\r\n')}');
      expect(r.sousTitres.map((s) => s.texte), _exemples.map((s) => s.texte));
      expect(r.sousTitres.first.debutMs, 0);
    });

    test('aller-retour double (export, import, export identique)', () {
      final a = exporterSrt(_exemples);
      final b = exporterSrt(importerSrt(a).sousTitres);
      expect(b, a);
    });

    test('virgule ou point, millisecondes courtes, heures absentes', () {
      final r = importerSrt(
          '1\n00:00:01.5 --> 00:00:02,25\nx\n\n2\n01:02,003 --> 01:03.4\ny\n');
      expect(r.sousTitres[0].debutMs, 1500);
      expect(r.sousTitres[0].finMs, 2250);
      expect(r.sousTitres[1].debutMs, 62003);
      expect(r.sousTitres[1].finMs, 63400);
    });

    test(
        'numéros absents ou faux, lignes vides multiples, sans ligne vide entre blocs',
        () {
      final r = importerSrt('''
7
00:00:01,000 --> 00:00:02,000
un


\n\n
00:00:03,000 --> 00:00:04,000
deux
99
00:00:05,000 --> 00:00:06,000
trois
''');
      expect(r.sousTitres.map((s) => s.texte), ['un', 'deux', 'trois']);
      // Le « 99 » collé au texte est signalé, pas avalé en silence.
      expect(r.ignorees.length, 1);
      expect(r.ignorees.single.contenu, '99');
    });

    test('balises simples retirées, texte gardé', () {
      final r = importerSrt(
          '1\n00:00:00,000 --> 00:00:01,000\n<i>Salut</i> <font color="#fff">toi</font> {\\an8}!\n');
      expect(r.sousTitres.single.texte, 'Salut toi !');
      expect(r.balisesRetirees, 5);
    });

    test('texte orphelin et numéro isolé signalés avec leur contenu', () {
      final r = importerSrt('''
1
00:00:00,000 --> 00:00:01,000
ok

texte perdu
2
''');
      expect(r.sousTitres.length, 1);
      expect(r.ignorees.map((i) => i.contenu), ['texte perdu', '2']);
      expect(r.ignorees.first.numeroLigne, 5);
      expect(r.propre, isFalse);
    });

    test('fin avant début : corrigée avec avertissement', () {
      final r = importerSrt('1\n00:00:05,000 --> 00:00:02,000\nx\n');
      expect(r.sousTitres.single.finMs, 5000);
      expect(r.avertissements, hasLength(1));
    });

    test('texte vide conservé pour être redicté', () {
      final r = importerSrt(
          '1\n00:00:00,000 --> 00:00:02,000\n\n2\n00:00:02,000 --> 00:00:03,000\nx\n');
      expect(r.sousTitres.length, 2);
      expect(r.sousTitres[0].texte, '');
    });

    test('ne perd aucun texte : tout le texte du fichier se retrouve', () {
      const brut =
          'n\'importe quoi\n1\n00:00:00,000 --> 00:00:01,000\nvrai\n\nfin orpheline\n';
      final r = importerSrt(brut);
      final tout = [
        ...r.sousTitres.map((s) => s.texte),
        ...r.ignorees.map((i) => i.contenu)
      ].join(' ');
      for (final mot in ['n\'importe quoi', 'vrai', 'fin orpheline']) {
        expect(tout, contains(mot));
      }
    });

    test('fichier vide', () {
      final r = importerSrt('');
      expect(r.sousTitres, isEmpty);
      expect(r.ignorees, isEmpty);
    });

    test('genererId', () {
      final r = importerSrt(exporterSrt(_exemples), genererId: (i) => 'x$i');
      expect(r.sousTitres.first.id, 'x1');
    });
  });

  test('octets UTF-8 corrects', () {
    final octets = utf8.encode(exporterSrt(_exemples));
    expect(utf8.decode(octets), exporterSrt(_exemples));
    expect(octets.take(3), isNot([0xEF, 0xBB, 0xBF]));
  });
}
