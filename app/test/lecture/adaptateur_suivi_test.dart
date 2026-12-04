import 'package:dictasub/lecture/adaptateur_suivi.dart';
import 'package:dictasub/lecture/controleur_lecture.dart';
import 'package:dictasub/lecture/lecteur_simule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horodatage/horodatage.dart';

void main() {
  late LecteurSimule lecteur;
  late ControleurLecture c;
  late SuiviSegment suivi;
  late AdaptateurSuivi adaptateur;
  late List<ResultatDeplacement> deplacements;

  setUp(() async {
    lecteur = LecteurSimule();
    c = ControleurLecture(lecteur);
    suivi = SuiviSegment();
    deplacements = [];
    adaptateur = AdaptateurSuivi(c, suivi, surDeplacement: deplacements.add);
    await c.ouvrir('/video/test.mp4');
  });

  tearDown(() async {
    await adaptateur.liberer();
    c.dispose();
  });

  test('lecture normale : le segment s\'étend de 0 à la position', () async {
    await c.lire();
    for (final p in [500, 1000, 1500, 2000]) {
      lecteur.emettrePosition(p);
    }
    expect(suivi.debutSegmentMs, 0);
    expect(suivi.finSegmentMs, 2000);
    expect(suivi.positionMs, 2000);
    expect(deplacements, isEmpty);
  });

  test('pause puis reprise : même segment', () async {
    await c.lire();
    lecteur.emettrePosition(3000);
    await c.pause();
    expect(suivi.enPause, isTrue);
    await c.lire();
    expect(suivi.enPause, isFalse);
    lecteur.emettrePosition(3500);
    expect(suivi.debutSegmentMs, 0);
    expect(suivi.finSegmentMs, 3500);
  });

  test('saut en avant voulu : nouveau segment, passage sauté signalé',
      () async {
    await c.lire();
    lecteur.emettrePosition(2000);
    await c.allerA(60000);
    // Pris pour une avance continue, ce serait un segment de 0 à 60 s.
    expect(suivi.debutSegmentMs, 60000);
    expect(suivi.finSegmentMs, 60000);
    expect(deplacements.single.nouveauSegment, isTrue);
    expect(deplacements.single.passageSansSousTitre, Bornes(0, 60000));
    lecteur.emettrePosition(60500);
    expect(suivi.finSegmentMs, 60500);
  });

  test('saut en arrière voulu (reculer, rejeu) : même segment', () async {
    await c.lire();
    lecteur.emettrePosition(20000);
    await c.reculerLong();
    expect(suivi.debutSegmentMs, 0);
    expect(suivi.finSegmentMs, 20000);
    expect(suivi.positionMs, 10000);
    expect(deplacements.single.nouveauSegment, isFalse);
    lecteur.emettrePosition(10500);
    await c.rejouer();
    expect(suivi.positionMs, 5500);
    expect(suivi.finSegmentMs, 20000);
  });

  test('positions périmées après un saut n\'atteignent pas le suivi',
      () async {
    lecteur.repondreAuxSauts = false;
    await c.lire();
    lecteur.emettrePosition(2000);
    await c.allerA(60000);
    lecteur.emettrePosition(2100); // périmée : sans filtre, ce serait un saut
    expect(suivi.positionMs, 60000);
    expect(deplacements, hasLength(1));
  });

  test('saut pendant une dictée : appliqué ensuite comme un saut', () async {
    await c.lire();
    lecteur.emettrePosition(2000);
    await c.pause();
    suivi.debutDictee();
    await c.allerA(50000); // refusé par le suivi : gardé en attente
    expect(suivi.debutSegmentMs, 0);
    suivi.annulerDictee();
    await c.lire(); // Reprise : le saut en attente est appliqué d'abord
    expect(suivi.debutSegmentMs, 50000);
    expect(suivi.finSegmentMs, 50000);
    lecteur.emettrePosition(50400);
    expect(suivi.finSegmentMs, 50400);
  });

  test('après liberer, les événements ne parviennent plus au suivi',
      () async {
    await adaptateur.liberer();
    await c.lire();
    lecteur.emettrePosition(1000);
    expect(suivi.positionMs, 0);
    expect(suivi.enPause, isFalse);
  });
}
