import 'package:dictasub/dictee/machine_bouton.dart';
import 'package:dictasub/ecrans/principal/ecran_principal.dart';
import 'package:dictasub/ecrans/principal/touche.dart';
import 'package:dictasub/theme/theme_dictasub.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisibilite/lisibilite.dart';
import 'package:material_ui/material_ui.dart';

import '../../dictee/aides.dart' as aides;
import 'banc.dart';

void main() {
  late Banc b;

  tearDown(() => b.liberer());

  /// Écran de la maquette : 390 × 844.
  Future<void> monter(
    WidgetTester t, {
    void Function(String)? surExporter,
    bool animations = true,
  }) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: themeDictaSub(),
        builder: (context, enfant) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: !animations),
          child: enfant!,
        ),
        home: EcranPrincipal(controleur: b.c, surExporter: surExporter),
      ),
    );
  }

  /// Laisse tourner les vraies entrées-sorties (clips sur disque).
  Future<void> Function(Duration) attente(WidgetTester t) =>
      (d) => t.runAsync(() => Future<void>.delayed(d)).then((_) => t.pump());

  Finder bouton() => find.byKey(const ValueKey('bouton-dicter'));

  Future<void> ecouterPassage(WidgetTester t) async {
    await b.ecouter(12400, 16800);
    await t.pump();
  }

  group('état inactif', () {
    testWidgets('structure de la maquette', (t) async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await monter(t);
      expect(find.text('Vidéo exemple'), findsOneWidget);
      expect(find.text('En ligne'), findsOneWidget);
      expect(find.text('Exporter'), findsOneWidget);
      expect(find.text('Écouter'), findsOneWidget);
      expect(find.text('1×'), findsOneWidget);
      expect(find.text('Maintenir pour parler'), findsOneWidget);
      expect(find.text('Appuyer / réappuyer'), findsOneWidget);
      expect(find.text('Dicter'), findsOneWidget);
      expect(find.text('Passage aucun passage écouté'), findsOneWidget);
      expect(find.text('Sous-titres'), findsOneWidget);
      expect(find.textContaining('Bonjour et bienvenue'), findsOneWidget);
      expect(find.text('00:02,0 → 00:05,5'), findsOneWidget);
      expect(find.byKey(const ValueKey('badge-enregistrement')), findsNothing);
      expect(find.byKey(const ValueKey('video_simulee')), findsOneWidget);
    });

    testWidgets('le bouton Dicter fait 68 dp de haut, toutes les cibles au moins 44 dp', (t) async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await monter(t);
      expect(t.getSize(bouton()).height, 68);
      expect(t.getSize(bouton()).width, greaterThan(300));
      for (final e in t.widgetList<Touche>(find.byType(Touche))) {
        final taille = t.getSize(find.byWidget(e));
        expect(taille.height, greaterThanOrEqualTo(44), reason: '${e.libelle}');
        expect(taille.width, greaterThanOrEqualTo(44), reason: '${e.libelle}');
      }
    });

    testWidgets('chaque bouton à icône porte un libellé sémantique', (t) async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      final poignee = t.ensureSemantics();
      await monter(t);
      for (final libelle in [
        'Lecture',
        'Écouter le passage',
        'Boucle du segment',
        'Changer la vitesse de lecture, actuellement 1×',
        'Début moins 0,1 seconde',
        'Début plus 0,1 seconde',
        'Fin moins 0,1 seconde',
        'Fin plus 0,1 seconde',
        'Annuler la dernière action',
        'Exporter',
        'Mode du bouton Dicter',
        'Maintenir pour parler',
        'Forme d’onde avec le passage sélectionné',
        'En ligne, toucher pour simuler un changement',
      ]) {
        expect(find.bySemanticsLabel(libelle), findsOneWidget, reason: libelle);
      }
      poignee.dispose();
    });

    testWidgets('boucle : bouton à bascule, état annoncé et visible', (t) async {
      b = await Banc.creer();
      final poignee = t.ensureSemantics();
      await monter(t);
      expect(
        t.getSemantics(find.bySemanticsLabel('Boucle du segment')),
        matchesSemantics(
          label: 'Boucle du segment',
          isButton: true,
          hasToggledState: true,
          isToggled: false,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      await t.tap(find.bySemanticsLabel('Boucle du segment'));
      await t.pump();
      expect(b.c.enBoucle, isTrue);
      expect(find.byIcon(Icons.repeat_on), findsOneWidget);
      poignee.dispose();
    });

    testWidgets('vitesse : 1× → 1,25× → 0,5× → 0,75× → 1×', (t) async {
      b = await Banc.creer();
      await monter(t);
      final vues = <String>[];
      for (var i = 0; i < 4; i++) {
        await t.tap(find.textContaining(RegExp(r'^\d[,\d]*×$')));
        await t.pump();
        vues.add(
          t.widgetList<Text>(find.textContaining('×')).map((x) => x.data).whereType<String>().single,
        );
      }
      expect(vues, ['1,25×', '0,5×', '0,75×', '1×']);
      expect(b.lecteur.vitesse, 1.0);
    });

    testWidgets('indicateur réseau : un toucher simule hors ligne', (t) async {
      b = await Banc.creer();
      await monter(t);
      await t.tap(find.text('En ligne'));
      await t.pump();
      expect(find.text('Hors ligne'), findsOneWidget);
      expect(b.connexion.value, isFalse);
    });

    testWidgets('menu Exporter : SRT et VTT', (t) async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await monter(t);
      expect(find.text('Fichier SRT'), findsNothing);
      await t.tap(find.text('Exporter'));
      await t.pump();
      expect(find.text('Fichier SRT'), findsOneWidget);
      expect(find.text('Fichier VTT'), findsOneWidget);
      await t.tap(find.text('Fichier VTT'));
      await t.pump();
      expect(find.text('Fichier VTT'), findsNothing);
      expect(find.text('Export VTT prêt (simulation)'), findsOneWidget);
    });

    testWidgets('« réduire les animations » : durée nulle', (t) async {
      b = await Banc.creer();
      await monter(t, animations: false);
      expect(t.widget<AnimatedContainer>(bouton()).duration, Duration.zero);
      await monter(t, animations: true);
      expect(t.widget<AnimatedContainer>(bouton()).duration, isNot(Duration.zero));
    });

    testWidgets('raccourcis clavier : espace lit, L boucle, V vitesse', (t) async {
      b = await Banc.creer();
      await monter(t);
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pump();
      expect(b.lecteur.lectureEnCours, isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.keyL);
      expect(b.c.enBoucle, isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.keyV);
      expect(b.c.vitesse, 1.25);
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      expect(b.lecteur.lectureEnCours, isFalse);
    });
  });

  group('enregistrement', () {
    testWidgets('texte, icône et badge : pas seulement du rouge', (t) async {
      b = await Banc.creer();
      await monter(t);
      await ecouterPassage(t);
      expect(find.text('Passage 00:12,4 → 00:16,8'), findsOneWidget);

      final geste = await t.startGesture(t.getCenter(bouton()));
      await b.attendre(() => b.micro.demarrages == 1, attente: attente(t));
      await t.pump();

      expect(find.text('Enregistrement · vidéo en pause'), findsOneWidget);
      expect(find.text('Relâcher pour terminer'), findsOneWidget);
      expect(find.byIcon(Icons.stop_rounded), findsOneWidget);
      expect(find.byIcon(Icons.mic), findsNothing);
      expect(b.lecteur.lectureEnCours, isFalse);
      expect(find.textContaining('Dictée 00:00,0'), findsOneWidget);
      // Les boutons de lecture sont désactivés pendant la dictée.
      final lecture = t.widget<Touche>(find.widgetWithIcon(Touche, Icons.play_arrow));
      expect(lecture.surAppui, isNull);

      b.micro.emettre(aides.enOctets(aides.genererSignal([const aides.Passage.voix(1)])));
      await b.attendre(() => b.c.dictee.duree >= const Duration(seconds: 1), attente: attente(t));
      await geste.up();
      await b.attendre(() => !b.c.enRegistrement && !b.c.enSauvegarde, attente: attente(t));
      await t.runAsync(() => b.c.attendreTranscriptions());
      await t.pump();

      expect(find.text('Enregistrement · vidéo en pause'), findsNothing);
      // Dans la liste et, la lecture étant sur le passage, sur la vidéo.
      expect(find.text('Ceci est la traduction dictée du passage.'), findsNWidgets(2));
      expect(find.text('00:12,4 → 00:16,8'), findsOneWidget);
      expect(find.text('Texte transcrit · horodatage du passage écouté'), findsOneWidget);
      // Le sous-titre est aussi affiché sur la vidéo.
      b.lecteur.emettrePosition(13000);
      await t.pump();
      expect(find.byKey(const ValueKey('sous-titre-affiche')), findsOneWidget);
    });

    testWidgets('mode « appuyer / réappuyer » : libellé Arrêter', (t) async {
      b = await Banc.creer();
      await monter(t);
      await t.tap(find.text('Appuyer / réappuyer'));
      await t.pump();
      expect(b.c.modeDictee, ModeDictee.basculer);
      await ecouterPassage(t);
      await t.tap(bouton());
      await b.attendre(() => b.micro.demarrages == 1, attente: attente(t));
      await t.pump();
      expect(find.text('Arrêter'), findsOneWidget);
      // Le mode ne change pas pendant l'enregistrement.
      expect(t.widget<Touche>(find.widgetWithText(Touche, 'Maintenir pour parler')).surAppui, isNull);
      await t.runAsync(() async {
        b.micro.emettre(aides.enOctets(aides.genererSignal([const aides.Passage.voix(1)])));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await t.tap(bouton());
      await b.attendre(() => !b.c.enRegistrement && !b.c.enSauvegarde, attente: attente(t));
      await t.runAsync(() => b.c.attendreTranscriptions());
      await t.pump();
      expect(b.c.document.longueur, 1);
    });
  });

  group('édition d\'un sous-titre', () {
    testWidgets('toucher un sous-titre ouvre le panneau, les bornes restent', (t) async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await monter(t);
      await t.tap(find.textContaining('Bonjour et bienvenue'));
      await t.pump();
      expect(find.byKey(const ValueKey('champ-texte')), findsOneWidget);
      expect(find.text('Texte du sous-titre · 00:02,0 → 00:05,5'), findsOneWidget);
      expect(
        find.text('Lisibilité correcte. Corriger le texte ne change pas l’horodatage.'),
        findsOneWidget,
      );
      expect(find.text('Redicter'), findsWidgets);
      expect(find.text('Terminé'), findsOneWidget);
      // Passage affiché = celui du sous-titre ; vidéo en pause à son début.
      expect(find.text('Passage 00:02,0 → 00:05,5'), findsOneWidget);
      expect(b.lecteur.positionCourante, 2000);

      await t.enterText(find.byKey(const ValueKey('champ-texte')), 'Bonjour à tous.');
      await t.pump(const Duration(milliseconds: 200));
      expect(b.c.document.parId('a')!.texte, 'Bonjour à tous.');
      await t.tap(find.text('Terminé'));
      await t.pump();
      expect(find.byKey(const ValueKey('champ-texte')), findsNothing);
      expect(find.text('Bonjour à tous.'), findsWidgets);
      final s = b.c.document.parId('a')!;
      expect((s.debutMs, s.finMs), (2000, 5500));
    });

    testWidgets('boutons − et + : la borne bouge de 0,1 s', (t) async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await monter(t);
      await t.tap(find.textContaining('Bonjour et bienvenue'));
      await t.pump();
      await t.tap(find.bySemanticsLabel('Début plus 0,1 seconde'));
      await t.pump();
      expect(find.textContaining('00:02,1 → 00:05,5'), findsWidgets);
    });

    testWidgets('annuler défait le réglage', (t) async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await monter(t);
      await t.tap(find.textContaining('Bonjour et bienvenue'));
      await t.pump();
      await t.tap(find.bySemanticsLabel('Fin plus 0,1 seconde'));
      await t.pump();
      expect(b.c.document.parId('a')!.finMs, 5600);
      await t.tap(find.widgetWithIcon(Touche, Icons.undo));
      await t.pump();
      expect(b.c.document.parId('a')!.finMs, 5500);
    });
  });

  group('alerte de lisibilité', () {
    testWidgets('dans la liste : icône + texte', (t) async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await monter(t);
      expect(find.textContaining('Lisibilité :'), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
      expect(find.textContaining('caractères'), findsWidgets);
    });

    testWidgets('dans le panneau : message du paquet lisibilite', (t) async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await monter(t);
      await t.tap(find.textContaining('Voici une phrase fictive'));
      await t.pump();
      final aide = t.widget<Text>(find.byKey(const ValueKey('aide-lisibilite'))).data!;
      expect(aide, startsWith('Alerte de lisibilité : '));
      expect(aide, contains('caractères'));
      // La frappe met l'alerte à jour tout de suite.
      await t.enterText(find.byKey(const ValueKey('champ-texte')), 'Court.');
      await t.pump();
      expect(
        find.text('Lisibilité correcte. Corriger le texte ne change pas l’horodatage.'),
        findsOneWidget,
      );
      await t.pump(const Duration(milliseconds: 100));
    });

    testWidgets('limites réglables : une limite plus large supprime l\'alerte', (t) async {
      b = await Banc.creer(
        sousTitres: sousTitresMaquette,
        config: const ConfigurationLisibilite(maxCaracteresParLigne: 100, maxCaracteresParSeconde: 40),
      );
      expect(b.c.alertesDe(sousTitresMaquette[1]), isEmpty);
      await monter(t);
      expect(find.textContaining('Lisibilité :'), findsNothing);
    });
  });

  group('décision de la règle d\'horodatage', () {
    testWidgets('chevauchement : question affichée, rien de posé avant la réponse', (t) async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await monter(t);
      await b.ecouter(4000, 8000);
      await t.pump();
      final geste = await t.startGesture(t.getCenter(bouton()));
      await b.attendre(() => b.micro.demarrages == 1, attente: attente(t));
      b.micro.emettre(aides.enOctets(aides.genererSignal([const aides.Passage.voix(1)])));
      await b.attendre(() => b.c.dictee.duree >= const Duration(seconds: 1), attente: attente(t));
      await geste.up();
      await b.attendre(() => !b.c.enRegistrement && !b.c.enSauvegarde, attente: attente(t));
      await t.pump();
      expect(find.byKey(const ValueKey('carte-decision')), findsOneWidget);
      expect(find.text('Chevauchement'), findsOneWidget);
      expect(find.text('Annuler'), findsOneWidget);
      expect(b.c.document.longueur, 2);
      await t.tap(find.text('Annuler'));
      await t.pump();
      expect(find.byKey(const ValueKey('carte-decision')), findsNothing);
      expect(b.c.document.longueur, 2);
    });
  });
}
