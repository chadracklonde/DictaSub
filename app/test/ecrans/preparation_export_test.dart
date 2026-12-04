import 'dart:convert';
import 'dart:typed_data';

import 'package:dictasub/ecrans/exporter/preparation_export.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formats/formats.dart';
import 'package:lisibilite/lisibilite.dart';
import 'package:modele/modele.dart';

SousTitre st(String id, int d, int f, String t, {String? clip}) =>
    SousTitre(id: id, debutMs: d, finMs: f, texte: t, clipAudio: clip);

void main() {
  const config = ConfigurationLisibilite();

  group('analyserAvantExport', () {
    test('rien à signaler', () {
      final a = analyserAvantExport(
        [st('a', 0, 2000, 'Bonjour'), st('b', 2000, 4000, 'Salut')],
        config: config,
        dureeVideoMs: 4000,
      );
      expect(a.aucun, isTrue);
    });

    test('compte vides, alertes de lisibilité et passages sans sous-titre', () {
      final a = analyserAvantExport(
        [
          st('a', 0, 1000, 'x' * 60), // trop long et trop rapide
          st('b', 1000, 3000, '   '), // vide
          st('c', 20000, 22000, 'Fin'), // trou de 17 s avant
        ],
        config: config,
        dureeVideoMs: 40000,
      );
      expect(a.sousTitresEnAlerte, 1);
      expect(a.sousTitresVides, 1);
      expect(a.passagesSansSousTitre.length, 2);
      expect(a.passagesSansSousTitre.first.debutMs, 1000);
      expect(a.passagesSansSousTitre.first.finMs, 20000);
      expect(a.passagesSansSousTitre.last.debutMs, 22000);
      expect(a.passagesSansSousTitre.last.finMs, 40000);
    });

    test('le seuil de passage sans sous-titre est réglable', () {
      final liste = [st('a', 0, 1000, 'A'), st('b', 3000, 4000, 'B')];
      expect(analyserAvantExport(liste, config: config).aucun, isTrue);
      expect(
        analyserAvantExport(
          liste,
          config: config,
          seuilTrouMs: 1500,
        ).passagesSansSousTitre,
        hasLength(1),
      );
    });

    test('un sous-titre vide ne comble pas un trou', () {
      final a = analyserAvantExport([
        st('a', 0, 1000, 'A'),
        st('v', 1000, 9000, ''),
        st('b', 9000, 10000, 'B'),
      ], config: config);
      expect(a.passagesSansSousTitre, hasLength(1));
    });

    test('la configuration de lisibilité des réglages est utilisée', () {
      final liste = [st('a', 0, 1000, 'x' * 30)];
      expect(analyserAvantExport(liste, config: config).sousTitresEnAlerte, 1);
      expect(
        analyserAvantExport(
          liste,
          config: const ConfigurationLisibilite(maxCaracteresParSeconde: 40),
        ).sousTitresEnAlerte,
        0,
      );
    });
  });

  group('decalerPourExport', () {
    test('décale début et fin sans toucher aux originaux', () {
      final src = [st('a', 1000, 2000, 'A')];
      final r = decalerPourExport(src, 500);
      expect(r.sousTitres.single.debutMs, 1500);
      expect(r.sousTitres.single.finMs, 2500);
      expect(src.single.debutMs, 1000);
    });

    test('début négatif ramené à 0 ; fin avant 0 écartée', () {
      final r = decalerPourExport([
        st('a', 200, 2000, 'A'),
        st('b', 0, 300, 'B'),
      ], -500);
      expect(r.sousTitres.single.debutMs, 0);
      expect(r.sousTitres.single.finMs, 1500);
      expect(r.tronques, 1);
      expect(r.ecartes, 1);
    });
  });

  group('preparerExport', () {
    final liste = [
      st('a', 1000, 2500, 'Élève à Kinshasa'),
      st('b', 3000, 4000, 'Ok'),
    ];

    test('SRT : accents UTF-8 sans BOM, temps décalés', () async {
      final p = await preparerExport(
        format: FormatExport.srt,
        nomProjet: 'Vidéo exemple',
        sousTitres: liste,
        decalageMs: 100,
      );
      expect(p.fichier.nom, 'Vidéo exemple.srt');
      final texte = utf8.decode(p.fichier.octets);
      expect(texte.codeUnitAt(0), isNot(0xFEFF));
      expect(texte, contains('00:00:01,100 --> 00:00:02,600'));
      expect(texte, contains('Élève à Kinshasa'));
    });

    test('VTT : en-tête WEBVTT', () async {
      final p = await preparerExport(
        format: FormatExport.vtt,
        nomProjet: 'v',
        sousTitres: liste,
      );
      expect(p.fichier.nom, 'v.vtt');
      expect(utf8.decode(p.fichier.octets), startsWith('WEBVTT'));
    });

    test('projet : zip relu, sans décalage, avec clips', () async {
      final avecClip = [st('a', 1000, 2500, 'Texte', clip: 'a.wav')];
      final p = await preparerExport(
        format: FormatExport.projet,
        nomProjet: 'Mon projet',
        sousTitres: avecClip,
        decalageMs: 900, // ignoré pour le projet
        chargerClips: () async => {
          'a.wav': Uint8List.fromList([9, 8, 7]),
        },
      );
      expect(p.fichier.nom, 'Mon projet.dictasub');
      final relu = importerProjet(p.fichier.octets);
      expect(relu.projet.sousTitres.single.debutMs, 1000);
      expect(relu.clips['a.wav'], [9, 8, 7]);
    });

    test('projet : clip manquant lève ArgumentError', () {
      expect(
        () => preparerExport(
          format: FormatExport.projet,
          nomProjet: 'p',
          sousTitres: [st('a', 0, 1, 'T', clip: 'absent.wav')],
        ),
        throwsArgumentError,
      );
    });
  });

  test('nomFichierSur neutralise les caractères dangereux', () {
    expect(nomFichierSur('a/b:c*?'), 'a_b_c__');
    expect(nomFichierSur('  ..  '), 'sous-titres');
    expect(nomFichierSur(''), 'sous-titres');
    expect(nomFichierSur('x' * 200).length, 80);
  });
}
