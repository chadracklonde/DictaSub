import 'dart:async';

import 'package:dictasub/ecrans/exporter/ecran_exporter.dart';
import 'package:dictasub/ecrans/exporter/ecriture_export.dart';
import 'package:dictasub/ecrans/exporter/preparation_export.dart';
import 'package:dictasub/theme/theme_dictasub.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisibilite/lisibilite.dart';
import 'package:material_ui/material_ui.dart';
import 'package:modele/modele.dart';

class EcritureFausse implements EcritureExport {
  final enregistres = <FichierExport>[];
  final partages = <FichierExport>[];
  Completer<ResultatEcriture>? attente;
  Object? erreurEnregistrer;
  Object? erreurPartager;
  ResultatEcriture resultat = const Ecrit('/doc/fichier');

  @override
  Future<ResultatEcriture> enregistrer(FichierExport f) async {
    enregistres.add(f);
    if (attente != null) return attente!.future;
    if (erreurEnregistrer != null) throw erreurEnregistrer!;
    return resultat;
  }

  @override
  Future<ResultatEcriture> partager(FichierExport f) async {
    partages.add(f);
    if (erreurPartager != null) throw erreurPartager!;
    return const Ecrit();
  }
}

SousTitre st(String id, int d, int f, String t) =>
    SousTitre(id: id, debutMs: d, finMs: f, texte: t);

Future<void> monter(
  WidgetTester tester,
  EcritureFausse ecriture, {
  List<SousTitre>? sousTitres,
  VoidCallback? onVoirAlertes,
  VoidCallback? onRetour,
  bool animationsReduites = false,
}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: themeDictaSub(),
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(disableAnimations: animationsReduites),
        child: child!,
      ),
      home: EcranExporter(
        nomProjet: 'Vidéo exemple',
        sousTitres:
            sousTitres ??
            [st('a', 0, 2000, 'Bonjour'), st('b', 2000, 4000, 'Salut')],
        lisibilite: const ConfigurationLisibilite(),
        ecriture: ecriture,
        dureeVideoMs: 4000,
        onVoirAlertes: onVoirAlertes,
        onRetour: onRetour,
      ),
    ),
  );
}

void main() {
  testWidgets(
    'état initial : SRT choisi, pas d’avertissement, bouton d’export',
    (tester) async {
      await monter(tester, EcritureFausse());
      expect(find.text('Exporter'), findsOneWidget);
      expect(find.text('Exporter en SRT'), findsOneWidget);
      expect(find.textContaining('alerte'), findsNothing);
      expect(find.text('Vous pouvez exporter quand même.'), findsNothing);
      expect(find.textContaining('2 sous-titres'), findsOneWidget);
    },
  );

  testWidgets(
    'changer de format met à jour le bouton ; le projet désactive le décalage',
    (tester) async {
      await monter(tester, EcritureFausse());
      await tester.tap(find.text('Sous-titres VTT'));
      await tester.pump();
      expect(find.text('Exporter en VTT'), findsOneWidget);
      await tester.tap(find.text('Fichier projet'));
      await tester.pump();
      expect(find.text('Exporter le projet'), findsOneWidget);
      expect(
        find.textContaining('ne s’applique qu’aux fichiers SRT et VTT'),
        findsOneWidget,
      );
      // Les boutons de décalage sont désactivés.
      await tester.tap(find.bySemanticsLabel('Retarder de 0,1 seconde'));
      await tester.pump();
      expect(find.text('0,0 s'), findsOneWidget);
    },
  );

  testWidgets('export réussi : progression, message de succès, partage', (
    tester,
  ) async {
    final e = EcritureFausse()..attente = Completer();
    await monter(tester, e);
    await tester.tap(find.text('Exporter en SRT'));
    await tester.pump();
    expect(find.text('Export en cours…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    // Un second appui pendant l'export n'envoie rien de plus.
    await tester.tap(find.text('Export en cours…'), warnIfMissed: false);
    await tester.pump();
    expect(e.enregistres, hasLength(1));

    e.attente!.complete(const Ecrit('/doc/Vidéo exemple.srt'));
    await tester.pumpAndSettle();
    expect(find.text('Export réussi'), findsOneWidget);
    expect(
      find.textContaining('Fichier enregistré : Vidéo exemple.srt'),
      findsOneWidget,
    );
    expect(e.enregistres.single.nom, 'Vidéo exemple.srt');

    await tester.tap(find.text('Partager'));
    await tester.pumpAndSettle();
    expect(e.partages.single.nom, 'Vidéo exemple.srt');
    expect(find.textContaining('Fichier partagé'), findsOneWidget);
  });

  testWidgets('export en échec : message avec action, puis réessai réussi', (
    tester,
  ) async {
    final e = EcritureFausse()
      ..erreurEnregistrer = const ErreurEcritureExport('Disque plein.');
    await monter(tester, e);
    await tester.tap(find.text('Exporter en SRT'));
    await tester.pumpAndSettle();
    expect(find.text('Export impossible'), findsOneWidget);
    expect(find.textContaining('Disque plein.'), findsOneWidget);
    expect(find.text('Réessayer l’export'), findsOneWidget);
    expect(find.text('Partager'), findsNothing);

    e.erreurEnregistrer = null;
    await tester.tap(find.text('Réessayer l’export'));
    await tester.pumpAndSettle();
    expect(find.text('Export réussi'), findsOneWidget);
    expect(e.enregistres, hasLength(2));
  });

  testWidgets('erreur inattendue : message générique sans détail technique', (
    tester,
  ) async {
    final e = EcritureFausse()
      ..erreurEnregistrer = StateError('secret interne');
    await monter(tester, e);
    await tester.tap(find.text('Exporter en SRT'));
    await tester.pumpAndSettle();
    expect(find.text('Export impossible'), findsOneWidget);
    expect(find.textContaining('secret interne'), findsNothing);
  });

  testWidgets('sélecteur fermé : annulation neutre, pas d’échec', (
    tester,
  ) async {
    final e = EcritureFausse()..resultat = const Annule();
    await monter(tester, e);
    await tester.tap(find.text('Exporter en SRT'));
    await tester.pumpAndSettle();
    expect(find.text('Export annulé'), findsOneWidget);
    expect(find.text('Export impossible'), findsNothing);
    expect(find.text('Exporter en SRT'), findsOneWidget);
  });

  testWidgets('échec du partage : message avec solution', (tester) async {
    final e = EcritureFausse()..erreurPartager = StateError('x');
    await monter(tester, e);
    await tester.tap(find.text('Exporter en SRT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Partager'));
    await tester.pumpAndSettle();
    expect(find.text('Export impossible'), findsOneWidget);
    expect(find.textContaining('gestionnaire de fichiers'), findsOneWidget);
  });

  testWidgets('avertissements : alertes, vides et passages sans sous-titre', (
    tester,
  ) async {
    var ouvert = 0;
    final e = EcritureFausse();
    await monter(
      tester,
      e,
      onVoirAlertes: () => ouvert++,
      sousTitres: [
        st('a', 0, 1000, 'x' * 60),
        st('b', 1000, 2000, ''),
        st('c', 20000, 22000, 'Fin'),
      ],
    );
    expect(
      find.textContaining('1 sous-titre en alerte de lisibilité'),
      findsOneWidget,
    );
    expect(find.textContaining('1 sous-titre vide'), findsOneWidget);
    expect(find.textContaining('passage'), findsWidgets);
    expect(
      find.text('Voir et corriger avant d’exporter (facultatif)'),
      findsOneWidget,
    );

    await tester.tap(
      find.text('Voir et corriger avant d’exporter (facultatif)'),
    );
    expect(ouvert, 1);

    // L'export reste possible malgré les avertissements.
    await tester.tap(find.text('Exporter en SRT'));
    await tester.pumpAndSettle();
    expect(find.text('Export réussi'), findsOneWidget);
  });

  testWidgets('décalage : pas de 0,1 s appliqué au fichier exporté', (
    tester,
  ) async {
    final e = EcritureFausse();
    await monter(tester, e);
    await tester.tap(find.bySemanticsLabel('Retarder de 0,1 seconde'));
    await tester.tap(find.bySemanticsLabel('Retarder de 0,1 seconde'));
    await tester.pump();
    expect(find.text('+0,2 s'), findsOneWidget);
    await tester.tap(find.text('Exporter en SRT'));
    await tester.pumpAndSettle();
    final texte = String.fromCharCodes(e.enregistres.single.octets);
    expect(texte, contains('00:00:00,200 --> 00:00:02,200'));
  });

  testWidgets('animations réduites : pas de roue animée pendant l’export', (
    tester,
  ) async {
    final e = EcritureFausse()..attente = Completer();
    await monter(tester, e, animationsReduites: true);
    await tester.tap(find.text('Exporter en SRT'));
    await tester.pump();
    expect(find.text('Export en cours…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    e.attente!.complete(const Ecrit());
    await tester.pumpAndSettle();
  });

  testWidgets('accessibilité : retour étiqueté, cibles d’au moins 44 dp', (
    tester,
  ) async {
    var retours = 0;
    await monter(tester, EcritureFausse(), onRetour: () => retours++);
    final poignee = tester.ensureSemantics();
    expect(find.byTooltip('Retour'), findsOneWidget);
    expect(find.bySemanticsLabel('Avancer de 0,1 seconde'), findsOneWidget);
    await tester.tap(find.byTooltip('Retour'));
    expect(retours, 1);
    for (final f in [
      find.byTooltip('Retour'),
      find.widgetWithText(FilledButton, 'Exporter en SRT'),
      find.bySemanticsLabel('Retarder de 0,1 seconde'),
    ]) {
      final taille = tester.getSize(f.first);
      expect(taille.width, greaterThanOrEqualTo(44), reason: '$f');
      expect(taille.height, greaterThanOrEqualTo(44), reason: '$f');
    }
    poignee.dispose();
  });
}
