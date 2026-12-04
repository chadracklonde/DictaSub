import 'dart:convert';
import 'dart:io';

import 'package:dictasub/donnees/depot_projets.dart';
import 'package:dictasub/donnees/depot_projets_stockage.dart';
import 'package:dictasub/ecrans/exporter/ecriture_export.dart';
import 'package:dictasub/ecrans/exporter/preparation_export.dart';
import 'package:dictasub/ecrans/principal/ecran_principal.dart';
import 'package:dictasub/ecrans/principal/transcripteur.dart';
import 'package:dictasub/lecture/controleur_lecture.dart';
import 'package:dictasub/lecture/lecteur_simule.dart';
import 'package:dictasub/navigation/application.dart';
import 'package:dictasub/navigation/composants_navigation.dart';
import 'package:dictasub/navigation/dependances.dart';
import 'package:dictasub/transcription/fournisseur_moteur.dart' as t6;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stockage/stockage.dart';

import '../dictee/aides.dart' as aides;
import '../ecrans/projets/aides.dart' show FauxAnalyseur, FauxSelecteurDocument;
import '../reglages/aides_reglages.dart';

const _video = InfosVideo(
  source: '/films/entretien.mp4',
  nom: 'entretien.mp4',
  tailleOctets: 1000,
  dureeMs: 120000,
);

class _EcritureFausse implements EcritureExport {
  final List<FichierExport> fichiers = [];

  @override
  Future<ResultatEcriture> enregistrer(FichierExport fichier) async {
    fichiers.add(fichier);
    return const Ecrit('/export/fichier');
  }

  @override
  Future<ResultatEcriture> partager(FichierExport fichier) async =>
      const Ecrit();
}

/// Application complète : vrai dépôt SQLite dans un dossier temporaire, faux
/// lecteur, faux enregistreur, faux export.
class _Banc {
  _Banc(this.racine, {Transcripteur? transcripteur})
    : transcripteur =
          transcripteur ??
          TranscripteurFactice(textes: const ['Bonjour tout le monde']);

  final Directory racine;
  final Transcripteur transcripteur;
  final micro = aides.EnregistreurSimule();
  final ecriture = _EcritureFausse();
  late Stockage stockage;
  late DepotProjetsStockage depot;
  late DependancesApp deps;
  final lecteurs = <LecteurSimule>[];
  final lectures = <ControleurLecture>[];

  Future<void> ouvrir() async {
    stockage = await Stockage.ouvrir(racine);
    depot = DepotProjetsStockage(stockage, existeVideo: (_) async => true);
    final reglages = creerService().service;
    await reglages.charger();
    deps = DependancesApp(
      depot: depot,
      analyseur: FauxAnalyseur(),
      selecteurDocument: FauxSelecteurDocument(),
      reglages: reglages,
      ecriture: ecriture,
      transcripteur: transcripteur,
      creerLecture: () {
        final l = LecteurSimule(dureeInitialeMs: 120000);
        final c = ControleurLecture(l);
        lecteurs.add(l);
        lectures.add(c);
        return c;
      },
      creerEnregistreur: () => micro,
      creerOnde: (_) => const SourceOndeNonBranchee(),
    );
  }

  Future<void> fermer() => stockage.fermer();
}

Future<void> _jusqua(WidgetTester t, bool Function() cond) async {
  for (var i = 0; i < 300 && !cond(); i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump(const Duration(milliseconds: 30));
  }
  expect(cond(), isTrue, reason: 'condition non atteinte à temps');
}

/// Laisse les écritures réelles se terminer et leurs suites s'exécuter.
Future<void> _laisser(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump();
  }
}

Future<void> _monter(WidgetTester t, _Banc b) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(DictaSubApp(deps: b.deps));
}

Finder get _bouton => find.byKey(const ValueKey('bouton-dicter'));

/// Écoute le passage 12,4 s → 16,8 s, puis dicte une seconde.
Future<void> _ecouterEtDicter(WidgetTester t, _Banc b) async {
  final l = b.lecteurs.last;
  final c = b.lectures.last;
  await c.allerA(12400);
  await c.lire();
  for (var ms = 12600; ms < 16800; ms += 200) {
    l.emettrePosition(ms);
  }
  l.emettrePosition(16800);
  await c.pause();
  await t.pump();

  final geste = await t.startGesture(t.getCenter(_bouton));
  await _jusqua(t, () => b.micro.demarrages > 0);
  b.micro.emettre(aides.enOctets(aides.genererSignal([const aides.Passage.voix(1)])));
  await _jusqua(t, () => find.textContaining('Dictée 00:01').evaluate().isNotEmpty);
  await geste.up();
  await _jusqua(t, () => find.text('Relâcher pour terminer').evaluate().isEmpty);
}

void main() {
  late Directory racine;
  late _Banc b;

  setUp(() async {
    racine = Directory.systemTemp.createTempSync('parcours_');
  });
  tearDown(() async {
    if (racine.existsSync()) racine.deleteSync(recursive: true);
  });

  testWidgets(
    'créer, ouvrir, dicter, corriger, quitter, relancer, retrouver, exporter',
    (t) async {
      b = _Banc(racine);
      late String pid;
      await t.runAsync(() async {
        await b.ouvrir();
        pid = (await b.depot.creer(
          const NouveauProjet(
            nom: 'Entretien',
            langueSource: 'fr',
            langueCible: 'sw',
            video: _video,
          ),
        )).id;
      });
      await _monter(t, b);
      await _jusqua(t, () => find.text('Entretien').evaluate().isNotEmpty);

      // Ouvrir le projet : l'écran principal, avec un lecteur neuf.
      await t.tap(find.text('Entretien'));
      await _jusqua(t, () => find.byType(EcranPrincipal).evaluate().isNotEmpty);
      expect(b.lecteurs, hasLength(1));
      expect(b.lecteurs.single.source, _video.source);

      // Dicter : le sous-titre prend les temps du passage écouté.
      await _ecouterEtDicter(t, b);
      await _jusqua(t, () => find.text('Bonjour tout le monde').evaluate().isNotEmpty);
      expect(find.text('00:12,4 → 00:16,8'), findsOneWidget);

      // Corriger au clavier : l'horodatage ne bouge pas.
      await t.tap(find.text('00:12,4 → 00:16,8'));
      await t.pump();
      await t.enterText(find.byKey(const ValueKey('champ-texte')), 'Bonjour à tous');
      await t.pump();
      await t.tap(find.text('Terminé'));
      await t.pump();
      expect(find.text('00:12,4 → 00:16,8'), findsOneWidget);

      // Quitter par le retour système : tout est enregistré avant.
      await t.binding.handlePopRoute();
      await _jusqua(t, () => find.byType(EcranPrincipal).evaluate().isEmpty);
      await t.runAsync(() async {
        final ouvert = await b.depot.ouvrir(pid);
        expect(ouvert.sousTitres.single.texte, 'Bonjour à tous');
        expect((await b.depot.chargerClips(pid)), hasLength(1));
        // Corbeille vidée, rien d'anormal à la reprise.
        expect((await b.depot.recuperer()).dicteesEnAttente, 0);
      });

      // « Relancer » : nouveau dépôt sur le même dossier.
      await t.pumpWidget(const SizedBox());
      await t.runAsync(() async {
        await b.fermer();
        b = _Banc(racine, transcripteur: b.transcripteur);
        await b.ouvrir();
      });
      await _monter(t, b);
      await _jusqua(t, () => find.text('Entretien').evaluate().isNotEmpty);
      await t.tap(find.text('Entretien'));
      await _jusqua(t, () => find.byType(EcranPrincipal).evaluate().isNotEmpty);
      expect(find.text('Bonjour à tous'), findsWidgets);
      expect(find.text('00:12,4 → 00:16,8'), findsOneWidget);

      // Exporter en SRT.
      await t.tap(find.text('Exporter'));
      await t.pump();
      await t.tap(find.text('Fichier SRT'));
      await _jusqua(t, () => find.text('Exporter en SRT').evaluate().isNotEmpty);
      await t.tap(find.text('Exporter en SRT'));
      await _jusqua(t, () => b.ecriture.fichiers.isNotEmpty);
      final srt = utf8.decode(b.ecriture.fichiers.single.octets);
      expect(
        srt.replaceAll('\r\n', '\n'),
        contains('1\n00:00:12,400 --> 00:00:16,800\nBonjour à tous'),
      );
      var exporte = false;
      for (var i = 0; i < 50 && !exporte; i++) {
        await _laisser(t);
        await t.runAsync(() async {
          exporte = (await b.depot.lister()).single.exporte;
        });
      }
      expect(exporte, isTrue);

      // Retour système depuis Exporter, puis depuis l'écran principal.
      await t.binding.handlePopRoute();
      await t.pumpAndSettle(const Duration(milliseconds: 50));
      expect(find.text('Exporter en SRT'), findsNothing);
      expect(find.byType(EcranPrincipal), findsOneWidget);
      await t.binding.handlePopRoute();
      await _jusqua(t, () => find.byType(EcranPrincipal).evaluate().isEmpty);

      await t.pumpWidget(const SizedBox());
      await t.runAsync(b.fermer);
    },
  );

  testWidgets(
    'sans moteur de transcription : sous-titre et clip gardés, message clair',
    (t) async {
      b = _Banc(racine, transcripteur: const t6.TranscripteurNonConfigure());
      late String pid;
      await t.runAsync(() async {
        await b.ouvrir();
        pid = (await b.depot.creer(
          const NouveauProjet(
            nom: 'Sans moteur',
            langueSource: 'fr',
            video: _video,
          ),
        )).id;
      });
      await _monter(t, b);
      await _jusqua(t, () => find.text('Sans moteur').evaluate().isNotEmpty);
      await t.tap(find.text('Sans moteur'));
      await _jusqua(t, () => find.byType(EcranPrincipal).evaluate().isNotEmpty);
      await _ecouterEtDicter(t, b);
      await _jusqua(
        t,
        () => find.textContaining('Aucun moteur de transcription').evaluate().isNotEmpty,
      );
      expect(find.textContaining('écrivez le texte au clavier'), findsOneWidget);
      expect(find.text('00:12,4 → 00:16,8'), findsOneWidget);

      await t.binding.handlePopRoute();
      await _jusqua(t, () => find.byType(EcranPrincipal).evaluate().isEmpty);
      await t.runAsync(() async {
        final ouvert = await b.depot.ouvrir(pid);
        expect(ouvert.sousTitres, hasLength(1));
        expect(ouvert.sousTitres.single.texte, '');
        expect(await b.depot.chargerClips(pid), hasLength(1));
      });
      await t.pumpWidget(const SizedBox());
      await t.runAsync(b.fermer);
    },
  );

  testWidgets('retour système : ferme d\'abord le panneau de correction', (t) async {
    b = _Banc(racine);
    await t.runAsync(() async {
      await b.ouvrir();
      await b.depot.creer(
        NouveauProjet(
          nom: 'Panneau',
          langueSource: 'fr',
          video: _video,
          sousTitres: const [
            SousTitre(id: 'a', debutMs: 1000, finMs: 3000, texte: 'Un texte'),
          ],
        ),
      );
    });
    await _monter(t, b);
    await _jusqua(t, () => find.text('Panneau').evaluate().isNotEmpty);
    await t.tap(find.text('Panneau'));
    await _jusqua(t, () => find.byType(EcranPrincipal).evaluate().isNotEmpty);
    await t.tap(find.text('Un texte').first);
    await t.pump();
    expect(find.byKey(const ValueKey('champ-texte')), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pump();
    expect(find.byKey(const ValueKey('champ-texte')), findsNothing);
    expect(find.byType(EcranPrincipal), findsOneWidget);
    await t.binding.handlePopRoute();
    await _jusqua(t, () => find.byType(EcranPrincipal).evaluate().isEmpty);
    await t.pumpWidget(const SizedBox());
    await t.runAsync(b.fermer);
  });

  testWidgets('vidéo introuvable : écran de rattachement proposé', (t) async {
    b = _Banc(racine);
    await t.runAsync(() async {
      await b.ouvrir();
      await b.depot.creer(
        const NouveauProjet(nom: 'Orphelin', langueSource: 'fr', video: _video),
      );
    });
    // La vidéo ne s'ouvre pas dans le lecteur.
    final ancien = b.deps;
    b.deps = DependancesApp(
      depot: ancien.depot,
      analyseur: ancien.analyseur,
      selecteurDocument: ancien.selecteurDocument,
      reglages: ancien.reglages,
      ecriture: ancien.ecriture,
      transcripteur: ancien.transcripteur,
      creerLecture: () {
        final l = LecteurSimule()..echecOuverture = true;
        return ControleurLecture(l);
      },
      creerEnregistreur: ancien.creerEnregistreur,
      creerOnde: ancien.creerOnde,
    );
    await _monter(t, b);
    await _jusqua(t, () => find.text('Orphelin').evaluate().isNotEmpty);
    await t.tap(find.text('Orphelin'));
    await _jusqua(t, () => find.text('Retrouver la vidéo').evaluate().isNotEmpty);
    expect(find.textContaining('Impossible d\'ouvrir cette vidéo'), findsOneWidget);
    await t.tap(find.text('Retrouver la vidéo'));
    await t.pumpAndSettle(const Duration(milliseconds: 50));
    expect(find.text('Vidéo à retrouver'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.runAsync(b.fermer);
  });
}
