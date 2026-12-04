import 'package:dictasub/donnees/depot_projets.dart';
import 'package:dictasub/donnees/depot_projets_memoire.dart';
import 'package:dictasub/ecrans/projets/ecran_projets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'aides.dart';

void main() {
  late DepotProjetsMemoire depot;
  late FauxAnalyseur analyseur;
  late FauxSelecteurDocument documents;
  ResumeProjet? ouvert;
  var reglages = 0;

  Future<void> ouvrir(WidgetTester t,
      {bool reduire = false, bool recuperer = true}) async {
    analyseur = FauxAnalyseur();
    documents = FauxSelecteurDocument();
    ouvert = null;
    reglages = 0;
    await monter(
        t,
        EcranProjets(
          depot: depot,
          analyseur: analyseur,
          selecteurDocument: documents,
          surOuvrirProjet: (p) => ouvert = p,
          surReglages: () => reglages++,
          recupererAuDemarrage: recuperer,
        ),
        reduireAnimations: reduire);
  }

  /// Deux projets comme dans la maquette.
  void projetsDeLaMaquette() {
    depot.ajouterProjet(
      nom: 'Vidéo exemple',
      video: videoVeille,
      positionReprisMs: 1770000, // 00:29:30
      sousTitres: List.generate(
          128,
          (i) => SousTitre(
              id: 's$i', debutMs: i * 1000, finMs: i * 1000 + 800, texte: 't')),
    );
    depot.ajouterProjet(
      nom: 'Entretien d\'essai',
      langueSource: 'en',
      langueCible: 'fr',
      video: const InfosVideo(
          source: '/films/entretien.mp4',
          nom: 'entretien.mp4',
          tailleOctets: 100,
          dureeMs: 1125000),
      positionReprisMs: 1125000,
      exporte: true,
      sousTitres: List.generate(
          204,
          (i) => SousTitre(
              id: 'e$i', debutMs: i * 1000, finMs: i * 1000 + 800, texte: 't')),
    );
  }

  setUp(() => depot = DepotProjetsMemoire());

  testWidgets('liste : noms, langues, durée, progression en texte et en barre',
      (t) async {
    projetsDeLaMaquette();
    await ouvrir(t);
    await t.pumpAndSettle();
    expect(find.text('DictaSub'), findsOneWidget);
    expect(find.text('Mes projets'), findsOneWidget);
    expect(find.text('Vidéo exemple'), findsOneWidget);
    expect(find.text('Français → Swahili · 01:24:10'), findsOneWidget);
    expect(find.text('35 % · 128 sous-titres · reprendre à 00:29:30'),
        findsOneWidget);
    expect(find.text('Entretien d\'essai'), findsOneWidget);
    expect(find.text('Anglais → Français · 00:18:45'), findsOneWidget);
    expect(find.text('204 sous-titres · exporté'), findsOneWidget);
    expect(find.text('Nouveau projet'), findsOneWidget);
    expect(find.text('Importer un fichier projet'), findsOneWidget);
  });

  testWidgets('cibles tactiles : Nouveau projet >= 56, secondaire >= 48, '
      'icônes >= 44', (t) async {
    projetsDeLaMaquette();
    await ouvrir(t);
    await t.pumpAndSettle();
    expect(t.getSize(find.byKey(const Key('bouton_nouveau_projet'))).height,
        greaterThanOrEqualTo(56));
    expect(t.getSize(find.byKey(const Key('bouton_importer_projet'))).height,
        greaterThanOrEqualTo(48));
    final reg = t.getSize(find.byKey(const Key('bouton_reglages')));
    expect(reg.shortestSide, greaterThanOrEqualTo(44));
    final menu = find.byWidgetPredicate(
        (w) => w.key is Key && '${w.key}'.contains('menu_'));
    expect(menu, findsNWidgets(2));
    expect(t.getSize(menu.first).shortestSide, greaterThanOrEqualTo(44));
  });

  testWidgets('les boutons-icônes ont un nom accessible', (t) async {
    projetsDeLaMaquette();
    await ouvrir(t);
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('Réglages'), findsOneWidget);
    expect(find.byTooltip(RegExp('Actions sur le projet')), findsNWidgets(2));
    await t.tap(find.byKey(const Key('bouton_reglages')));
    expect(reglages, 1);
  });

  testWidgets('chargement : squelette annoncé, puis la liste', (t) async {
    projetsDeLaMaquette();
    depot.delai = const Duration(milliseconds: 300);
    await ouvrir(t);
    await t.pump();
    expect(find.byKey(const Key('chargement')), findsOneWidget);
    expect(find.bySemanticsLabel('Chargement des projets'), findsOneWidget);
    // Les actions restent disponibles pendant le chargement.
    expect(find.byKey(const Key('bouton_nouveau_projet')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 700));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('chargement')), findsNothing);
    expect(find.text('Vidéo exemple'), findsOneWidget);
  });

  testWidgets('état vide : explication et appel à l\'action', (t) async {
    await ouvrir(t);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('etat_vide')), findsOneWidget);
    expect(find.text('Aucun projet pour l\'instant'), findsOneWidget);
    expect(find.textContaining('Créez un projet'), findsOneWidget);
    expect(find.byKey(const Key('bouton_nouveau_projet')), findsOneWidget);
  });

  testWidgets('erreur de chargement : message rassurant et Réessayer',
      (t) async {
    projetsDeLaMaquette();
    depot.erreurLister = StateError('disque illisible');
    await ouvrir(t);
    await t.pumpAndSettle();
    expect(find.text('Les projets n\'ont pas pu être chargés.'),
        findsOneWidget);
    expect(find.textContaining('ne sont pas effacés'), findsOneWidget);
    expect(find.text('Vidéo exemple'), findsNothing);

    await t.tap(find.byKey(const Key('bouton_reessayer')));
    await t.pumpAndSettle();
    expect(find.text('Vidéo exemple'), findsOneWidget);
  });

  testWidgets('toucher un projet appelle surOuvrirProjet', (t) async {
    projetsDeLaMaquette();
    await ouvrir(t);
    await t.pumpAndSettle();
    await t.tap(find.text('Vidéo exemple'));
    expect(ouvert?.nom, 'Vidéo exemple');
  });

  testWidgets('reprise au lancement : dictées retrouvées annoncées', (t) async {
    depot.rapport = const RapportRecuperation(dicteesEnAttente: 2);
    projetsDeLaMaquette();
    await ouvrir(t);
    await t.pumpAndSettle();
    expect(depot.appelsRecuperer, 1);
    expect(find.textContaining('2 dictées enregistrées ont été retrouvées'),
        findsOneWidget);
    expect(find.textContaining('Rien n\'est perdu'), findsOneWidget);
  });

  testWidgets('reprise : rien à signaler, aucun message', (t) async {
    projetsDeLaMaquette();
    await ouvrir(t);
    await t.pumpAndSettle();
    expect(depot.appelsRecuperer, 1);
    expect(find.textContaining('retrouvée'), findsNothing);
  });

  group('suppression', () {
    Future<void> ouvrirMenu(WidgetTester t) async {
      final menu = find.byWidgetPredicate(
          (w) => w.key is Key && '${w.key}'.contains('menu_'));
      await t.tap(menu.first);
      await t.pumpAndSettle();
      await t.tap(find.text('Supprimer le projet…'));
      await t.pumpAndSettle();
    }

    testWidgets('demande confirmation, annuler ne supprime rien', (t) async {
      projetsDeLaMaquette();
      await ouvrir(t);
      await t.pumpAndSettle();
      await ouvrirMenu(t);
      expect(find.text('Supprimer ce projet ?'), findsOneWidget);
      expect(find.textContaining('La vidéo n\'est pas touchée'),
          findsOneWidget);
      await t.tap(find.text('Annuler'));
      await t.pumpAndSettle();
      expect(depot.nombreProjets, 2);
      expect(find.text('Vidéo exemple'), findsOneWidget);
    });

    testWidgets('confirmer supprime le projet et le dit', (t) async {
      projetsDeLaMaquette();
      await ouvrir(t);
      await t.pumpAndSettle();
      await ouvrirMenu(t);
      // Le menu du premier projet de la liste : le plus récemment ajouté.
      await t.tap(find.widgetWithText(TextButton, 'Supprimer'));
      await t.pumpAndSettle();
      expect(depot.nombreProjets, 1);
      expect(find.text('Entretien d\'essai'), findsNothing);
      expect(find.text('Vidéo exemple'), findsOneWidget);
      expect(find.textContaining('supprimé. La vidéo n\'a pas été touchée'),
          findsOneWidget);
    });

    testWidgets('supprimer le dernier projet mène à l\'état vide', (t) async {
      depot.ajouterProjet(nom: 'Seul', video: videoVeille);
      await ouvrir(t);
      await t.pumpAndSettle();
      await ouvrirMenu(t);
      await t.tap(find.widgetWithText(TextButton, 'Supprimer'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('etat_vide')), findsOneWidget);
      expect(find.textContaining('« Seul » supprimé'), findsOneWidget);
    });
  });

  group('nouveau projet depuis la liste', () {
    testWidgets('création puis retour à la liste avec confirmation',
        (t) async {
      projetsDeLaMaquette();
      await ouvrir(t);
      await t.pumpAndSettle();
      analyseur.prevoir(videoExemple);
      await t.tap(find.byKey(const Key('bouton_nouveau_projet')));
      await t.pumpAndSettle();
      expect(find.text('Choisir une vidéo'), findsOneWidget);

      await t.tap(find.byKey(const Key('zone_video')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('bouton_creer')));
      await t.pumpAndSettle();

      expect(find.text('Projet créé.'), findsOneWidget);
      expect(find.text('nouvelle-video'), findsOneWidget);
      expect(find.text('Prêt à commencer'), findsOneWidget);
      expect(depot.nombreProjets, 3);
    });

    testWidgets('Retour sans créer ne change rien', (t) async {
      projetsDeLaMaquette();
      await ouvrir(t);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('bouton_nouveau_projet')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('bouton_retour')));
      await t.pumpAndSettle();
      expect(find.text('Mes projets'), findsOneWidget);
      expect(depot.nombreProjets, 2);
    });
  });

  group('importer un fichier projet', () {
    testWidgets('fichier valide : rattachement, vidéo vérifiée, projet créé',
        (t) async {
      await ouvrir(t);
      await t.pumpAndSettle();
      documents.prevoir(documentOctets(
          'reçu.dictasub', fichierProjet(video: videoVeille.reference)));
      await t.tap(find.byKey(const Key('bouton_importer_projet')));
      await t.pumpAndSettle();

      expect(documents.extensionsDemandees.single, ['dictasub', 'zip']);
      expect(find.text('Projet importé'), findsOneWidget);
      expect(find.text('Reçu de Chadrack'), findsOneWidget);
      expect(find.byKey(const Key('video_attendue')), findsOneWidget);
      expect(find.textContaining('vidéo exemple.mp4 · 01:24:10'),
          findsOneWidget);
      expect(depot.nombreProjets, 0);

      // Bonne vidéo (nom différent, même taille et même durée).
      analyseur.prevoir(const InfosVideo(
          source: '/sdcard/Movies/copie.mp4',
          nom: 'copie.mp4',
          tailleOctets: 2500000000,
          dureeMs: 5050200));
      await t.tap(find.byKey(const Key('zone_video')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('video_differente')), findsNothing);
      expect(find.textContaining('c\'est la bonne vidéo'), findsOneWidget);

      await t.tap(find.byKey(const Key('bouton_terminer')));
      await t.pumpAndSettle();
      expect(depot.nombreProjets, 1);
      expect(find.text('Reçu de Chadrack'), findsOneWidget);
      expect(find.textContaining('Projet « Reçu de Chadrack » importé · '
          '2 sous-titres'), findsOneWidget);
    });

    testWidgets('mauvaise vidéo : message clair, rien n\'est créé, on peut '
        'réessayer', (t) async {
      await ouvrir(t);
      await t.pumpAndSettle();
      documents.prevoir(documentOctets(
          'reçu.dictasub', fichierProjet(video: videoVeille.reference)));
      await t.tap(find.byKey(const Key('bouton_importer_projet')));
      await t.pumpAndSettle();

      analyseur.prevoir(const InfosVideo(
          source: '/x/autre.mp4',
          nom: 'autre.mp4',
          tailleOctets: 1800000000,
          dureeMs: 4000000));
      await t.tap(find.byKey(const Key('zone_video')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('video_differente')), findsOneWidget);
      expect(find.text('Ce n\'est pas la même vidéo.'), findsOneWidget);
      expect(find.textContaining('Taille : 1,7 Go au lieu de 2,3 Go'),
          findsOneWidget);
      expect(find.textContaining('Durée : 01:06:40 au lieu de 01:24:10'),
          findsOneWidget);
      expect(find.textContaining('fichier d\'origine'), findsOneWidget);

      // Le bouton principal ne valide pas une vidéo refusée : il rouvre le
      // choix.
      analyseur.prevoir(videoVeille);
      await t.tap(find.byKey(const Key('bouton_terminer')));
      await t.pumpAndSettle();
      expect(depot.nombreProjets, 0);
      expect(find.byKey(const Key('video_differente')), findsNothing);
      expect(find.textContaining('c\'est la bonne vidéo'), findsOneWidget);

      await t.tap(find.byKey(const Key('bouton_terminer')));
      await t.pumpAndSettle();
      expect(depot.nombreProjets, 1);
    });

    testWidgets('fichier non valide : erreur expliquée, retour à la liste',
        (t) async {
      await ouvrir(t);
      await t.pumpAndSettle();
      documents
          .prevoir(documentTexte('notes.zip', 'ceci n\'est pas une archive'));
      await t.tap(find.byKey(const Key('bouton_importer_projet')));
      await t.pumpAndSettle();
      expect(find.textContaining('n\'est pas un projet DictaSub utilisable'),
          findsOneWidget);
      expect(find.text('Aucun projet pour l\'instant'), findsOneWidget);
      expect(depot.nombreProjets, 0);
    });

    testWidgets('sélection annulée : rien ne se passe', (t) async {
      await ouvrir(t);
      await t.pumpAndSettle();
      documents.prevoir(null);
      await t.tap(find.byKey(const Key('bouton_importer_projet')));
      await t.pumpAndSettle();
      expect(find.text('Projet importé'), findsNothing);
      expect(find.byKey(const Key('etat_vide')), findsOneWidget);
    });

    testWidgets('sans vidéo mémorisée dans le fichier : accepté, avec avertissement',
        (t) async {
      await ouvrir(t);
      await t.pumpAndSettle();
      documents.prevoir(documentOctets('reçu.dictasub', fichierProjet()));
      await t.tap(find.byKey(const Key('bouton_importer_projet')));
      await t.pumpAndSettle();
      expect(find.textContaining('aucune vérification'), findsOneWidget);
      analyseur.prevoir(videoExemple);
      await t.tap(find.byKey(const Key('zone_video')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('bouton_terminer')));
      await t.pumpAndSettle();
      expect(depot.nombreProjets, 1);
    });
  });

  group('vidéo introuvable', () {
    testWidgets('le projet est signalé, puis rattaché après vérification',
        (t) async {
      final id = depot.ajouterProjet(
          nom: 'Orphelin', video: videoVeille, sansVideo: true);
      // Référence conservée mais plus de chemin : la vidéo est à rattacher.
      await ouvrir(t);
      await t.pumpAndSettle();
      expect(find.textContaining('Vidéo à retrouver sur cet appareil'),
          findsOneWidget);

      await t.tap(find.text('Orphelin'));
      await t.pumpAndSettle();
      expect(ouvert, isNull, reason: 'pas d\'ouverture sans vidéo');
      expect(find.text('Vidéo à retrouver'), findsOneWidget);

      analyseur.prevoir(videoExemple);
      await t.tap(find.byKey(const Key('zone_video')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('video_differente')), findsOneWidget);

      analyseur.prevoir(videoVeille);
      await t.tap(find.byKey(const Key('zone_video')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('bouton_terminer')));
      await t.pumpAndSettle();
      expect(depot.cheminVideoDe(id), videoVeille.source);
      expect(find.textContaining('Vidéo rattachée au projet « Orphelin »'),
          findsOneWidget);
      expect(find.textContaining('Vidéo à retrouver sur cet appareil'),
          findsNothing);
    });
  });

  testWidgets('animations réduites : la barre est à sa valeur dès la première '
      'image', (t) async {
    projetsDeLaMaquette();
    await ouvrir(t, reduire: true);
    await t.pump();
    await t.pump();
    // Aucune animation en cours : un seul pump suffit à tout afficher.
    expect(find.text('Vidéo exemple'), findsOneWidget);
    expect(t.binding.hasScheduledFrame, isFalse);
  });
}
