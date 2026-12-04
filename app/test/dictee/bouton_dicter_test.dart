import 'dart:io';

import 'package:dictasub/dictee/bouton_dicter.dart';
import 'package:dictasub/dictee/clips.dart';
import 'package:dictasub/dictee/controleur_dictee.dart';
import 'package:dictasub/dictee/machine_bouton.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'aides.dart';

void main() {
  late Directory tmp;
  late EnregistreurSimule micro;
  late ControleurDictee c;
  var compteur = 0;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('dictasub_bouton');
    micro = EnregistreurSimule();
    c = ControleurDictee(
      enregistreur: micro,
      dossier: DossierClips(
        Directory('${tmp.path}/clips'),
        genererId: () => 'w${++compteur}',
      ),
      machine: MachineBoutonDicter(antiRebond: Duration.zero),
    );
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  /// Laisse tourner les vraies entrées-sorties jusqu'à ce que [condition]
  /// soit vraie (5 s au plus).
  Future<void> attendre(WidgetTester tester, bool Function() condition) async {
    for (var i = 0; i < 250 && !condition(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
  }

  Future<void> afficher(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(child: BoutonDicter(controleur: c)),
      ),
    ),
  );

  testWidgets('le bouton fait au moins 72 dp', (tester) async {
    await afficher(tester);
    final taille = tester.getSize(find.byKey(const ValueKey('bouton-dicter')));
    expect(taille.width, greaterThanOrEqualTo(72));
    expect(taille.height, greaterThanOrEqualTo(72));
    expect(find.text('Maintenez pour dicter'), findsOneWidget);
    expect(find.text('Maintenir'), findsOneWidget);
    expect(find.text('Appuyer'), findsOneWidget);
  });

  test('une taille inférieure à 72 dp est refusée', () {
    expect(() => BoutonDicter(controleur: c, taille: 60), throwsAssertionError);
  });

  final voix = genererSignal([const Passage.voix(1)]);

  Finder bouton() => find.byKey(const ValueKey('bouton-dicter'));

  testWidgets('maintenir : appui prolongé puis relâchement', (tester) async {
    await afficher(tester);
    final geste = await tester.startGesture(tester.getCenter(bouton()));
    await attendre(tester, () => micro.demarrages == 1);
    expect(c.etat, EtatDictee.enregistrement);
    expect(find.textContaining('relâchez'), findsOneWidget);

    micro.emettre(enOctets(voix));
    await attendre(tester, () => c.duree == const Duration(seconds: 1));
    expect(find.text('00:01,0'), findsOneWidget);

    await geste.up();
    await attendre(tester, () => c.dernierClip != null);
    expect(c.etat, EtatDictee.inactif);
    expect(c.dernierClip, isNotNull);
  });

  testWidgets('choix du mode puis appuyer / réappuyer', (tester) async {
    await afficher(tester);
    await tester.tap(find.text('Appuyer'));
    await tester.pump();
    expect(c.mode, ModeDictee.basculer);
    expect(find.text('Touchez pour dicter'), findsOneWidget);

    await tester.tap(bouton());
    await attendre(tester, () => micro.demarrages == 1);
    expect(c.etat, EtatDictee.enregistrement);
    micro.emettre(enOctets(voix));
    await attendre(tester, () => c.duree == const Duration(seconds: 1));

    await tester.tap(bouton());
    await attendre(tester, () => c.dernierClip != null);
    expect(c.etat, EtatDictee.inactif);
  });

  testWidgets('le choix du mode est bloqué pendant la dictée', (tester) async {
    await afficher(tester);
    await tester.tap(find.text('Appuyer'));
    await tester.pump();
    await tester.tap(bouton());
    await attendre(tester, () => micro.demarrages == 1);
    await tester.tap(find.text('Maintenir'));
    await tester.pump();
    expect(c.mode, ModeDictee.basculer);
    c.perteFocus();
    await attendre(
      tester,
      () =>
          c.etat == EtatDictee.erreur ||
          c.dernierClip != null ||
          c.message != null,
    );
  });

  testWidgets('permission refusée : message affiché', (tester) async {
    micro.permission = false;
    await afficher(tester);
    await tester.tap(bouton());
    await attendre(tester, () => c.etat == EtatDictee.erreur);
    expect(find.byKey(const ValueKey('message-dictee')), findsOneWidget);
    expect(
      find.textContaining('Autorisation du micro refusée'),
      findsOneWidget,
    );
  });

  testWidgets('passage en arrière-plan : arrêt propre', (tester) async {
    await afficher(tester);
    await tester.tap(find.text('Appuyer'));
    await tester.pump();
    await tester.tap(bouton());
    await attendre(tester, () => micro.demarrages == 1);
    micro.emettre(enOctets(voix));
    await attendre(tester, () => c.duree == const Duration(seconds: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await attendre(tester, () => c.dernierClip != null);
    expect(c.dernierClip, isNotNull);
    expect(c.etat, EtatDictee.inactif);
  });
}
