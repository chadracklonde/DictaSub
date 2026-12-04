// Captures de comparaison avec la maquette `Main.dc.html` (390 × 844).
//
// Elles ne tournent que si la variable GOLDENS est définie, car le rendu
// dépend de la machine et de la police : Inter n'est pas embarquée, on
// charge Roboto (fournie avec le SDK Flutter) à sa place.
//
//   GOLDENS=1 flutter test test/ecrans/principal/goldens_test.dart --update-goldens
//
// Les images sont dans `goldens/`.
import 'dart:io';

import 'package:dictasub/ecrans/principal/ecran_principal.dart';
import 'package:dictasub/theme/theme_dictasub.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../dictee/aides.dart' as aides;
import 'banc.dart';

Future<void> _chargerPolices() async {
  final racine = Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter';
  final dossier = '$racine/bin/cache/artifacts/material_fonts';
  Future<ByteData> octets(String f) async =>
      ByteData.sublistView(await File('$dossier/$f').readAsBytes());
  final inter = FontLoader('Inter')
    ..addFont(octets('Roboto-Regular.ttf'))
    ..addFont(octets('Roboto-Medium.ttf'))
    ..addFont(octets('Roboto-Bold.ttf'));
  await inter.load();
  final icones = FontLoader('MaterialIcons')..addFont(octets('MaterialIcons-Regular.otf'));
  await icones.load();
}

void main() {
  final actif = Platform.environment.containsKey('GOLDENS');
  late Banc b;

  setUpAll(() async {
    if (actif) await _chargerPolices();
  });
  tearDown(() => b.liberer());

  Future<void> monter(WidgetTester t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: themeDictaSub(),
        home: EcranPrincipal(controleur: b.c),
      ),
    );
  }

  Future<void> Function(Duration) attente(WidgetTester t) =>
      (d) => t.runAsync(() => Future<void>.delayed(d)).then((_) => t.pump());

  testWidgets('inactif', (t) async {
    b = await Banc.creer(sousTitres: sousTitresMaquette);
    await b.ecouter(12400, 16800);
    await b.lecture.allerA(12400);
    await monter(t);
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(EcranPrincipal), matchesGoldenFile('goldens/inactif.png'));
  }, skip: !actif);

  testWidgets('enregistrement', (t) async {
    b = await Banc.creer(sousTitres: sousTitresMaquette);
    await monter(t);
    await b.ecouter(12400, 16800);
    final geste = await t.startGesture(t.getCenter(find.byKey(const ValueKey('bouton-dicter'))));
    await b.attendre(() => b.micro.demarrages == 1, attente: attente(t));
    b.micro.emettre(aides.enOctets(aides.genererSignal([const aides.Passage.voix(1)])));
    await b.attendre(() => b.c.dictee.duree >= const Duration(seconds: 1), attente: attente(t));
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(EcranPrincipal), matchesGoldenFile('goldens/enregistrement.png'));
    await geste.up();
    await b.attendre(() => !b.c.enRegistrement && !b.c.enSauvegarde, attente: attente(t));
    await t.runAsync(() => b.c.attendreTranscriptions());
  }, skip: !actif);

  testWidgets('edition', (t) async {
    b = await Banc.creer(sousTitres: sousTitresMaquette);
    await monter(t);
    await t.tap(find.textContaining('Bonjour et bienvenue'));
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(EcranPrincipal), matchesGoldenFile('goldens/edition.png'));
  }, skip: !actif);

  testWidgets('alerte de lisibilité', (t) async {
    b = await Banc.creer(sousTitres: sousTitresMaquette);
    await monter(t);
    await t.tap(find.textContaining('Voici une phrase fictive'));
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(EcranPrincipal), matchesGoldenFile('goldens/alerte.png'));
  }, skip: !actif);

  testWidgets('liste avec alerte', (t) async {
    b = await Banc.creer(sousTitres: sousTitresMaquette);
    await monter(t);
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(EcranPrincipal), matchesGoldenFile('goldens/liste.png'));
  }, skip: !actif);
}
