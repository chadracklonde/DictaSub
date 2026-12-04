import 'dart:io';

import 'package:dictasub/dictee/clips.dart';
import 'package:dictasub/dictee/controleur_dictee.dart';
import 'package:dictasub/dictee/machine_bouton.dart';
import 'package:dictasub/ecrans/corriger/controleur_corriger.dart';
import 'package:dictasub/ecrans/corriger/ecran_corriger.dart';
import 'package:dictasub/theme/theme_dictasub.dart';
import 'package:edition/edition.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../dictee/aides.dart' as dictee;
import 'aides.dart';

void main() {
  late ControleurCorriger c;
  var retours = 0;

  setUp(() => retours = 0);

  Future<void> afficher(WidgetTester tester, ControleurCorriger controleur) async {
    c = controleur;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeDictaSub(),
        home: EcranCorriger(controleur: c, surRetour: () => retours++),
      ),
    );
  }

  Finder cle(String k) => find.byKey(ValueKey(k));

  testWidgets('texte normal : bornes, champ étiqueté, statistiques, pas d’alerte', (tester) async {
    await afficher(tester, controleurDeTest());
    expect(find.text('Corriger'), findsOneWidget);
    expect(find.text('Texte du sous-titre'), findsWidgets);
    expect(find.text('Texte normal.'), findsOneWidget);
    expect(tester.widget<Text>(cle('valeur-début')).data, '00:30,0');
    expect(tester.widget<Text>(cle('valeur-fin')).data, '00:40,0');
    expect(find.text('Caractères (84 au plus)'), findsOneWidget);
    expect(find.textContaining('Lecture trop rapide'), findsNothing);
    expect(cle('carte-decoupage'), findsNothing);
    // « Annuler l'action » est présent mais inactif au départ.
    expect(tester.widget<OutlinedButton>(cle('annuler')).onPressed, isNull);
  });

  testWidgets('cibles tactiles d’au moins 44 dp et étiquettes d’accessibilité', (tester) async {
    final poignee = tester.ensureSemantics();
    await afficher(tester, controleurDeTest());
    for (final k in [
      'retour', 'début-moins', 'début-plus', 'fin-moins', 'fin-plus',
      'annuler', 'supprimer', 'redicter',
    ]) {
      final t = tester.getSize(cle(k));
      expect(t.width, greaterThanOrEqualTo(44), reason: k);
      expect(t.height, greaterThanOrEqualTo(44), reason: k);
    }
    expect(find.bySemanticsLabel('Début moins 0,1 seconde'), findsOneWidget);
    expect(find.bySemanticsLabel('Fin plus 0,1 seconde'), findsOneWidget);
    expect(find.bySemanticsLabel('Retour'), findsOneWidget);
    expect(find.bySemanticsLabel('Annuler l’action'), findsOneWidget);
    poignee.dispose();
  });

  testWidgets('ajuster les bornes de 0,1 s met à jour l’affichage', (tester) async {
    await afficher(tester, controleurDeTest());
    await tester.tap(cle('début-plus'));
    await tester.tap(cle('fin-moins'));
    await tester.pump();
    expect(tester.widget<Text>(cle('valeur-début')).data, '00:30,1');
    expect(tester.widget<Text>(cle('valeur-fin')).data, '00:39,9');
  });

  testWidgets('correction au clavier : enregistrée en quittant le champ, temps inchangés', (tester) async {
    await afficher(tester, controleurDeTest());
    await tester.enterText(cle('champ-texte'), 'Texte corrigé.');
    await tester.pump();
    await tester.tap(cle('supprimer')); // une autre action valide le texte d'abord
    await tester.pump();
    c.annuler(); // annule la suppression
    await tester.pump();
    final s = c.edition.document.parId('b')!;
    expect(s.texte, 'Texte corrigé.');
    expect(s.debutMs, 30000);
    expect(s.finMs, 40000);
  });

  testWidgets('lecture trop rapide : alerte en toutes lettres, avec icône', (tester) async {
    await afficher(tester, controleurDeTest(id: 'v'));
    expect(find.textContaining('Lecture trop rapide'), findsOneWidget);
    expect(find.textContaining('Raccourcissez le texte'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsWidgets);
    expect(find.textContaining('dépassé'), findsOneWidget);
    expect(cle('carte-decoupage'), findsNothing);
  });

  testWidgets('trop long : découpage proposé, appliqué seulement après acceptation', (tester) async {
    await afficher(tester, controleurDeTest());
    await tester.enterText(cle('champ-texte'), texteLong);
    await tester.pump();
    expect(cle('carte-decoupage'), findsOneWidget);
    expect(find.text('Texte trop long : découpage proposé'), findsOneWidget);
    expect(c.edition.document.longueur, 4, reason: 'rien d’appliqué d’office');
    await tester.ensureVisible(cle('accepter-decoupage'));
      await tester.pump();
    await tester.tap(cle('accepter-decoupage'));
    await tester.pump();
    expect(c.phase, PhaseCorriger.decoupe);
    expect(c.edition.document.longueur, greaterThan(4));
    expect(find.textContaining('Le passage contient maintenant'), findsOneWidget);
    expect(cle('annuler-dans-notice'), findsOneWidget);
  });

  testWidgets('après suppression : message, annulation par le bouton d’en-tête', (tester) async {
    await afficher(tester, controleurDeTest());
    await tester.tap(cle('supprimer'));
    await tester.pump();
    expect(find.textContaining('Sous-titre supprimé'), findsOneWidget);
    expect(cle('champ-texte'), findsNothing);
    expect(tester.widget<FilledButton>(cle('redicter')).onPressed, isNull);
    expect(tester.widget<OutlinedButton>(cle('supprimer')).onPressed, isNull);
    await tester.tap(cle('annuler'));
    await tester.pump();
    expect(find.text('Texte normal.'), findsOneWidget);
    expect(c.edition.document.parId('b'), isNotNull);
  });

  testWidgets('après annulation : texte et bornes d’origine, Rétablir proposé', (tester) async {
    await afficher(tester, controleurDeTest());
    await tester.tap(cle('début-plus'));
    await tester.pump();
    await tester.tap(cle('annuler'));
    await tester.pump();
    expect(tester.widget<Text>(cle('valeur-début')).data, '00:30,0');
    expect(find.text('Action annulée.'), findsOneWidget);
    await tester.tap(cle('retablir'));
    await tester.pump();
    expect(tester.widget<Text>(cle('valeur-début')).data, '00:30,1');
    expect(cle('retablir'), findsNothing);
  });

  testWidgets('suppression annulée via le bouton du message', (tester) async {
    await afficher(tester, controleurDeTest());
    await tester.tap(cle('supprimer'));
    await tester.pump();
    await tester.tap(cle('annuler-dans-notice'));
    await tester.pump();
    expect(c.phase, PhaseCorriger.edition);
    expect(find.text('Texte normal.'), findsOneWidget);
  });

  group('conflit de chevauchement', () {
    Future<void> provoquer(WidgetTester tester) async {
      await afficher(tester, controleurDeTest());
      await tester.tap(cle('fin-plus'));
      await tester.pump();
    }

    testWidgets('jamais silencieux : choix remplacer / ajuster / annuler', (tester) async {
      await provoquer(tester);
      expect(cle('panneau-conflit'), findsOneWidget);
      expect(find.text('Chevauchement avec un autre sous-titre'), findsOneWidget);
      expect(find.textContaining('Voisin de droite.'), findsOneWidget);
      expect(cle('resolution-remplacer'), findsOneWidget);
      expect(cle('resolution-ajusterVoisins'), findsOneWidget);
      expect(cle('resolution-ajusterElement'), findsOneWidget);
      expect(cle('resolution-abandonner'), findsOneWidget);
      expect(tester.widget<Text>(cle('valeur-fin')).data, '00:40,0');
      // Les actions sur le sous-titre sont suspendues pendant le choix.
      expect(tester.widget<FilledButton>(cle('redicter')).onPressed, isNull);
    });

    testWidgets('ajuster les voisins applique et se laisse annuler', (tester) async {
      await provoquer(tester);
      await tester.ensureVisible(cle('resolution-ajusterVoisins'));
      await tester.pump();
      await tester.tap(cle('resolution-ajusterVoisins'));
      await tester.pump();
      expect(cle('panneau-conflit'), findsNothing);
      expect(tester.widget<Text>(cle('valeur-fin')).data, '00:40,1');
      await tester.tap(cle('annuler'));
      await tester.pump();
      expect(tester.widget<Text>(cle('valeur-fin')).data, '00:40,0');
      expect(c.edition.document.parId('c')!.debutMs, 40000);
    });

    testWidgets('annuler l’opération ne change rien', (tester) async {
      await provoquer(tester);
      await tester.ensureVisible(cle('resolution-abandonner'));
      await tester.pump();
      await tester.tap(cle('resolution-abandonner'));
      await tester.pump();
      expect(cle('panneau-conflit'), findsNothing);
      expect(find.textContaining('rien n’a changé'), findsOneWidget);
      expect(c.peutAnnuler, isFalse);
    });
  });

  testWidgets('le bouton Retour enregistre le texte puis navigue', (tester) async {
    await afficher(tester, controleurDeTest());
    await tester.enterText(cle('champ-texte'), 'Dernier mot.');
    await tester.tap(cle('retour'));
    await tester.pump();
    expect(retours, 1);
    expect(c.edition.document.parId('b')!.texte, 'Dernier mot.');
  });

  group('redictée avec le vrai bouton Dicter', () {
    late Directory tmp;
    late dictee.EnregistreurSimule micro;
    late ControleurDictee controleurDictee;
    late TranscripteurFactice transcripteur;

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('dictasub_corriger');
      micro = dictee.EnregistreurSimule();
      var n = 0;
      controleurDictee = ControleurDictee(
        enregistreur: micro,
        dossier: DossierClips(Directory('${tmp.path}/clips'), genererId: () => 'w${++n}'),
        machine: MachineBoutonDicter(antiRebond: Duration.zero),
      );
      transcripteur = TranscripteurFactice('Texte redicté.');
    });
    tearDown(() {
      tmp.deleteSync(recursive: true);
    });

    Future<void> attendre(WidgetTester tester, bool Function() ok) async {
      for (var i = 0; i < 250 && !ok(); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
    }

    testWidgets('dicter, transcrire, remplacer le texte sans toucher aux temps', (tester) async {
      var n = 0;
      final controleur = ControleurCorriger(
        edition: Edition(documentDeTest()),
        idSousTitre: 'b',
        transcripteur: transcripteur,
        dictee: controleurDictee,
        genererId: () => 'x${++n}',
      );
      await afficher(tester, controleur);
      await tester.tap(cle('redicter'));
      await tester.pump();
      expect(cle('panneau-redictee'), findsOneWidget);
      expect(find.textContaining('Passage conservé : 00:30,0 → 00:40,0'), findsOneWidget);

      final geste = await tester.startGesture(tester.getCenter(cle('bouton-dicter')));
      await attendre(tester, () => micro.demarrages == 1);
      micro.emettre(
        dictee.enOctets(dictee.genererSignal([const dictee.Passage.voix(1)])),
      );
      await attendre(tester, () => controleurDictee.duree == const Duration(seconds: 1));
      await geste.up();
      await attendre(tester, () => c.phase == PhaseCorriger.edition);

      expect(transcripteur.appels.length, 1);
      expect(c.phase, PhaseCorriger.edition);
      final s = c.edition.document.parId('b')!;
      expect(s.texte, 'Texte redicté.');
      expect(s.debutMs, 30000);
      expect(s.finMs, 40000);
      expect(find.textContaining('Texte redicté. Le sous-titre garde son passage'), findsOneWidget);
    });

    testWidgets('transcription impossible : message, clip gardé, réessayer', (tester) async {
      transcripteur.echec = Exception('hors ligne');
      final controleur = ControleurCorriger(
        edition: Edition(documentDeTest()),
        idSousTitre: 'b',
        transcripteur: transcripteur,
        dictee: controleurDictee,
      );
      await afficher(tester, controleur);
      await tester.tap(cle('redicter'));
      await tester.pump();
      await tester.runAsync(() => controleur.traiterClip(clipDeTest()));
      await tester.pump();
      expect(find.textContaining('Votre dictée est conservée'), findsOneWidget);
      expect(cle('reessayer'), findsOneWidget);
      transcripteur.echec = null;
      await tester.tap(cle('reessayer'));
      await tester.pump();
      await tester.pump();
      expect(c.phase, PhaseCorriger.edition);
      expect(c.edition.document.parId('b')!.texte, 'Texte redicté.');
    });

    testWidgets('annuler la redictée revient à l’édition', (tester) async {
      final controleur = ControleurCorriger(
        edition: Edition(documentDeTest()),
        idSousTitre: 'b',
        transcripteur: transcripteur,
        dictee: controleurDictee,
      );
      await afficher(tester, controleur);
      await tester.tap(cle('redicter'));
      await tester.pump();
      await tester.tap(cle('annuler-redictee'));
      await tester.pump();
      expect(c.phase, PhaseCorriger.edition);
      expect(find.text('Texte normal.'), findsOneWidget);
    });
  });
}
