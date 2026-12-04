import 'package:dictasub/dictee/machine_bouton.dart' show ModeDictee;
import 'package:dictasub/ecrans/reglages/ecran_reglages.dart';
import 'package:dictasub/reglages/compteur_depense.dart';
import 'package:dictasub/reglages/preferences.dart';
import 'package:dictasub/reglages/service_reglages.dart';
import 'package:dictasub/theme/theme_dictasub.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../reglages/aides_reglages.dart';

class ModeleFaux implements GestionModeleLocal {
  bool installe = false;
  bool echec = false;
  @override
  Future<bool> estInstalle() async => installe;
  @override
  Future<void> installer() async {
    if (echec) throw StateError('x');
    installe = true;
  }

  @override
  Future<void> retirer() async => installe = false;
}

Future<ServiceReglages> monter(
  WidgetTester tester, {
  CompteurFactice? compteur,
  ModeleFaux? modele,
  VoidCallback? onRetour,
  String? cleInitiale,
  PreferencesDictaSub? preferences,
}) async {
  tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final c = creerService(compteur: compteur);
  if (cleInitiale != null) await c.coffre.ecrire(cleInitiale);
  await c.service.charger();
  if (preferences != null) await c.service.modifier(preferences);
  await tester.pumpWidget(
    MaterialApp(
      theme: themeDictaSub(),
      home: EcranReglages(
        service: c.service,
        onRetour: onRetour,
        modeleLocal: modele,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return c.service;
}

void main() {
  testWidgets('réglages par défaut du cahier des charges', (tester) async {
    await monter(tester);
    expect(find.text('Réglages'), findsOneWidget);
    expect(
      find.textContaining('En ligne s’il y a Internet, sinon sur l’appareil'),
      findsOneWidget,
    );
    expect(
      find.text('Aucune clé enregistrée : seul le mode local fonctionne.'),
      findsOneWidget,
    );
    expect(find.text('Effacer la clé'), findsNothing);
    expect(
      find.textContaining('Parlez tant que vous maintenez'),
      findsOneWidget,
    );
    // Lisibilité : 2 lignes, 42 caractères, 17 car./s.
    final textes = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data);
    expect(textes, containsAll(['2', '42', '17']));
    expect(find.text('Modèle hors ligne'), findsNothing);
  });

  testWidgets('choisir le moteur et le mode Dicter persiste', (tester) async {
    final s = await monter(tester);
    await tester.tap(find.text('Local seul'));
    await tester.pumpAndSettle();
    expect(s.preferences.moteur, MoteurTranscription.localImpose);
    expect(
      find.text('Rien n’est envoyé : tout est transcrit sur l’appareil.'),
      findsOneWidget,
    );
    await tester.tap(find.text('En ligne'));
    await tester.pumpAndSettle();
    expect(s.preferences.moteur, MoteurTranscription.enLigne);

    await tester.tap(find.text('Appuyer, réappuyer'));
    await tester.pumpAndSettle();
    expect(s.preferences.modeDicter, ModeDictee.basculer);
  });

  testWidgets(
    'pas, rejeu et lisibilité : plus et moins, bornes, remise à zéro',
    (tester) async {
      final s = await monter(tester);
      await tester.tap(
        find.bySemanticsLabel('Augmenter : Pas court (secondes)'),
      );
      await tester.pumpAndSettle();
      expect(s.preferences.pasCourtS, 6);
      await tester.tap(
        find.bySemanticsLabel('Diminuer : Rejeu du dernier passage (secondes)'),
      );
      await tester.pumpAndSettle();
      expect(s.preferences.rejeuS, 4);

      await tester.tap(find.bySemanticsLabel('Augmenter : Lignes au plus'));
      await tester.pumpAndSettle();
      expect(s.preferences.lisibilite.maxLignes, 3);
      await tester.tap(
        find.bySemanticsLabel('Diminuer : Caractères par ligne'),
      );
      await tester.pumpAndSettle();
      expect(s.preferences.lisibilite.maxCaracteresParLigne, 41);
      await tester.tap(
        find.bySemanticsLabel('Augmenter : Caractères par seconde'),
      );
      await tester.pumpAndSettle();
      expect(s.preferences.lisibilite.maxCaracteresParSeconde, 18);

      await tester.ensureVisible(find.text('Revenir aux valeurs standard'));
      await tester.tap(find.text('Revenir aux valeurs standard'));
      await tester.pumpAndSettle();
      expect(s.preferences.lisibilite.maxLignes, 2);
      expect(s.preferences.lisibilite.maxCaracteresParLigne, 42);
      expect(s.preferences.lisibilite.maxCaracteresParSeconde, 17);
    },
  );

  group('clé d’accès', () {
    testWidgets(
      'masquée par défaut, affichage possible, jamais affichée ensuite',
      (tester) async {
        final s = await monter(tester);
        EditableText champ() => tester.widget<EditableText>(
          find.descendant(
            of: find.byType(TextField).first,
            matching: find.byType(EditableText),
          ),
        );
        expect(champ().obscureText, isTrue);
        expect(champ().autocorrect, isFalse);
        expect(champ().enableSuggestions, isFalse);

        await tester.enterText(find.byType(TextField).first, cleFactice);
        await tester.tap(find.byTooltip('Afficher la clé'));
        await tester.pump();
        expect(champ().obscureText, isFalse);
        await tester.tap(find.byTooltip('Masquer la clé'));
        await tester.pump();
        expect(champ().obscureText, isTrue);

        await tester.tap(find.text('Enregistrer').first);
        await tester.pumpAndSettle();
        expect(s.aCle, isTrue);
        expect(await s.cleAcces(), cleFactice);
        expect(
          find.text('Une clé est enregistrée dans le stockage sécurisé.'),
          findsOneWidget,
        );
        expect(find.textContaining('Clé enregistrée'), findsOneWidget);
        expect(find.textContaining(cleFactice), findsNothing);
        expect(find.text('Effacer la clé'), findsOneWidget);
      },
    );

    testWidgets('saisie vide : erreur sans écho de la clé', (tester) async {
      final s = await monter(tester);
      await tester.tap(find.text('Enregistrer').first);
      await tester.pumpAndSettle();
      expect(find.text('Collez d’abord la clé dans le champ.'), findsOneWidget);
      expect(s.aCle, isFalse);
    });

    testWidgets('les espaces collés sont retirés dès la saisie', (
      tester,
    ) async {
      await monter(tester);
      await tester.enterText(find.byType(TextField).first, 'ab cd');
      final champ = tester.widget<TextField>(find.byType(TextField).first);
      expect(champ.controller!.text, 'abcd');
    });

    testWidgets(
      'effacer la clé : confirmation, annulation possible, puis retrait',
      (tester) async {
        final s = await monter(tester, cleInitiale: cleFactice);
        await tester.ensureVisible(find.text('Effacer la clé'));
        await tester.tap(find.text('Effacer la clé'));
        await tester.pumpAndSettle();
        expect(find.text('Effacer la clé d’accès ?'), findsOneWidget);
        await tester.tap(find.text('Annuler'));
        await tester.pumpAndSettle();
        expect(s.aCle, isTrue);

        await tester.tap(find.text('Effacer la clé'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TextButton, 'Effacer la clé'));
        await tester.pumpAndSettle();
        expect(s.aCle, isFalse);
        expect(find.text('Clé effacée de cet appareil.'), findsOneWidget);
        expect(
          find.text('Aucune clé enregistrée : seul le mode local fonctionne.'),
          findsOneWidget,
        );
      },
    );
  });

  group('plafond de dépense', () {
    testWidgets('saisie, enregistrement et dépense actuelle', (tester) async {
      final s = await monter(tester, compteur: CompteurFactice(2.5));
      expect(find.text('Plafond de dépense (€)'), findsOneWidget);
      await tester.enterText(find.byType(TextField).at(1), '10,5');
      await tester.tap(find.text('Enregistrer').at(1));
      await tester.pumpAndSettle();
      expect(s.preferences.plafondDepense, 10.5);
      expect(find.text('Plafond enregistré : 10,5 €.'), findsOneWidget);
      expect(find.text('Dépense actuelle : 2,5 € sur 10,5 €'), findsOneWidget);
      expect(find.textContaining('Plafond atteint'), findsNothing);
    });

    testWidgets('montant invalide refusé', (tester) async {
      final s = await monter(tester, compteur: CompteurFactice(0));
      await tester.enterText(find.byType(TextField).at(1), '0');
      await tester.tap(find.text('Enregistrer').at(1));
      await tester.pumpAndSettle();
      expect(find.textContaining('montant supérieur à 0'), findsOneWidget);
      expect(s.preferences.plafondDepense, isNull);
    });

    testWidgets('plafond atteint : bandeau avec texte', (tester) async {
      final s = await monter(
        tester,
        compteur: CompteurFactice(12),
        preferences: const PreferencesDictaSub(plafondDepense: 10),
      );
      expect(
        find.textContaining(
          'Plafond atteint : la transcription en ligne est suspendue',
        ),
        findsOneWidget,
      );
      expect(find.text('Dépense actuelle : 12 € sur 10 €'), findsOneWidget);
      expect(s.etatPlafond, EtatPlafond.atteint);
    });

    testWidgets(
      'plafond fixé sans compteur branché : avertissement explicite',
      (tester) async {
        await monter(
          tester,
          preferences: const PreferencesDictaSub(plafondDepense: 10),
        );
        expect(
          find.textContaining('Aucun suivi de dépense n’est branché'),
          findsOneWidget,
        );
      },
    );

    testWidgets('champ vidé puis enregistré : plafond retiré', (tester) async {
      final s = await monter(
        tester,
        compteur: CompteurFactice(1),
        preferences: const PreferencesDictaSub(plafondDepense: 10),
      );
      await tester.enterText(find.byType(TextField).at(1), '');
      await tester.tap(find.text('Enregistrer').at(1));
      await tester.pumpAndSettle();
      expect(s.preferences.plafondDepense, isNull);
      expect(find.textContaining('Plafond retiré'), findsOneWidget);
    });
  });

  group('modèle hors ligne', () {
    testWidgets('télécharger puis retirer', (tester) async {
      final m = ModeleFaux();
      await monter(tester, modele: m);
      expect(
        find.text('Non installé · nécessaire sans Internet'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Télécharger'));
      await tester.tap(find.text('Télécharger'));
      await tester.pumpAndSettle();
      expect(find.text('Installé'), findsOneWidget);
      await tester.tap(find.text('Retirer'));
      await tester.pumpAndSettle();
      expect(m.installe, isFalse);
    });

    testWidgets('échec du téléchargement : message avec action possible', (
      tester,
    ) async {
      final m = ModeleFaux()..echec = true;
      await monter(tester, modele: m);
      await tester.ensureVisible(find.text('Télécharger'));
      await tester.tap(find.text('Télécharger'));
      await tester.pumpAndSettle();
      expect(find.textContaining('réessayez'), findsOneWidget);
      expect(find.text('Télécharger'), findsOneWidget);
    });
  });

  testWidgets('accessibilité : retour étiqueté et cibles d’au moins 44 dp', (
    tester,
  ) async {
    var retours = 0;
    await monter(tester, onRetour: () => retours++);
    await tester.tap(find.byTooltip('Retour'));
    expect(retours, 1);
    for (final f in [
      find.byTooltip('Retour'),
      find.byTooltip('Afficher la clé'),
      find.bySemanticsLabel('Augmenter : Lignes au plus'),
      find.bySemanticsLabel('Diminuer : Lignes au plus'),
      find.widgetWithText(FilledButton, 'Enregistrer').first,
    ]) {
      final t = tester.getSize(f.first);
      expect(t.height, greaterThanOrEqualTo(44), reason: '$f');
      expect(t.width, greaterThanOrEqualTo(44), reason: '$f');
    }
  });

  testWidgets('la clé ne figure dans aucun libellé d’accessibilité', (
    tester,
  ) async {
    final poignee = tester.ensureSemantics();
    await monter(tester, cleInitiale: cleFactice);
    expect(find.bySemanticsLabel(RegExp(cleFactice)), findsNothing);
    poignee.dispose();
  });
}
