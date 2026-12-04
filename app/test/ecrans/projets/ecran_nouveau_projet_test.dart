import 'package:dictasub/donnees/depot_projets.dart';
import 'package:dictasub/donnees/depot_projets_memoire.dart';
import 'package:dictasub/ecrans/projets/ecran_nouveau_projet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'aides.dart';

const _srt = '1\n00:00:01,000 --> 00:00:03,500\nHabari é\n\n'
    '2\n00:00:04,000 --> 00:00:06,000\nAsante\n';

/// Laisse passer les opérations asynchrones sans attendre la fin des
/// animations (le spinner de création tourne tant que l'écran n'est pas
/// quitté).
Future<void> laisser(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 50));
}

void main() {
  late DepotProjetsMemoire depot;
  late FauxAnalyseur analyseur;
  late FauxSelecteurDocument documents;
  ResumeProjet? cree;
  String? messageCree;
  var retours = 0;

  Future<void> ouvrir(WidgetTester t, {bool reduire = false}) async {
    depot = DepotProjetsMemoire();
    analyseur = FauxAnalyseur();
    documents = FauxSelecteurDocument();
    cree = null;
    messageCree = null;
    retours = 0;
    await monter(
        t,
        EcranNouveauProjet(
          depot: depot,
          analyseur: analyseur,
          selecteurDocument: documents,
          surCree: (p, m) {
            cree = p;
            messageCree = m;
          },
          surRetour: () => retours++,
        ),
        reduireAnimations: reduire);
  }

  testWidgets('état initial : champs étiquetés, création grisée', (t) async {
    await ouvrir(t);
    expect(find.text('Nouveau projet'), findsOneWidget);
    expect(find.text('Choisir une vidéo'), findsOneWidget);
    expect(find.text('Depuis le téléphone, une caméra ou un montage'),
        findsOneWidget);
    // Étiquettes visibles (pas seulement un texte indicatif dans le champ).
    expect(find.text('Langue de la vidéo'), findsOneWidget);
    expect(find.text('Langue que je vais dicter'), findsOneWidget);
    expect(find.text('Français'), findsOneWidget);
    expect(find.text('Swahili'), findsOneWidget);
    expect(find.text('Ajouter un fichier SRT existant'), findsOneWidget);
    expect(find.text('Facultatif · les temps du fichier sont gardés'),
        findsOneWidget);
    expect(find.text('La vidéo reste sur l\'appareil.'), findsOneWidget);
  });

  testWidgets('cibles tactiles : principal >= 56 dp, retour >= 44 dp',
      (t) async {
    await ouvrir(t);
    expect(t.getSize(find.byKey(const Key('bouton_creer'))).height,
        greaterThanOrEqualTo(56));
    final retour = t.getSize(find.byKey(const Key('bouton_retour')));
    expect(retour.width, greaterThanOrEqualTo(44));
    expect(retour.height, greaterThanOrEqualTo(44));
    expect(t.getSize(find.byKey(const Key('bouton_srt'))).height,
        greaterThanOrEqualTo(56));
    expect(t.getSize(find.byKey(const Key('zone_video'))).height,
        greaterThanOrEqualTo(104));
  });

  testWidgets('le bouton Retour a un nom accessible et appelle surRetour',
      (t) async {
    await ouvrir(t);
    expect(find.bySemanticsLabel('Retour'), findsOneWidget);
    await t.tap(find.byKey(const Key('bouton_retour')));
    expect(retours, 1);
  });

  testWidgets('création sans vidéo : refusée avec un message, rien créé',
      (t) async {
    await ouvrir(t);
    await t.tap(find.byKey(const Key('bouton_creer')));
    await t.pump();
    expect(find.byKey(const Key('erreur_video_requise')), findsOneWidget);
    expect(find.text('Choisissez d\'abord la vidéo à sous-titrer.'),
        findsOneWidget);
    expect(cree, isNull);
    expect(depot.nombreProjets, 0);
  });

  testWidgets('création avec vidéo : projet référencé, nom tiré du fichier',
      (t) async {
    await ouvrir(t);
    analyseur.prevoir(videoExemple);
    await t.tap(find.byKey(const Key('zone_video')));
    await t.pumpAndSettle();
    expect(find.text('nouvelle-video.mp4'), findsOneWidget);
    expect(find.textContaining('01:05:20'), findsOneWidget);
    expect(find.textContaining('1,1 Go'), findsOneWidget);

    await t.tap(find.byKey(const Key('bouton_creer')));
    await laisser(t);
    expect(cree, isNotNull);
    expect(cree!.nom, 'nouvelle-video');
    expect(cree!.langueSource, 'fr');
    expect(cree!.langueCible, 'sw');
    expect(messageCree, 'Projet créé.');
    expect(depot.cheminVideoDe(cree!.id), '/films/nouvelle-video.mp4');
    expect(depot.sousTitresDe(cree!.id), isEmpty);
  });

  testWidgets('choix des langues transmis au projet', (t) async {
    await ouvrir(t);
    analyseur.prevoir(videoExemple);
    await t.tap(find.byKey(const Key('zone_video')));
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('langue_source')));
    await t.pumpAndSettle();
    await t.tap(find.text('Anglais').last);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('langue_cible')));
    await t.pumpAndSettle();
    await t.tap(find.text('Français').last);
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('bouton_creer')));
    await laisser(t);
    expect(cree!.langueSource, 'en');
    expect(cree!.langueCible, 'fr');
  });

  testWidgets('avec SRT : temps gardés, compte affiché, retrait possible',
      (t) async {
    await ouvrir(t);
    analyseur.prevoir(videoExemple);
    documents.prevoir(documentTexte('sous-titres.srt', _srt));
    await t.tap(find.byKey(const Key('zone_video')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('bouton_srt')));
    await t.pumpAndSettle();
    expect(documents.extensionsDemandees.single, ['srt']);
    expect(find.text('sous-titres.srt ajouté (toucher pour retirer)'),
        findsOneWidget);
    expect(find.textContaining('2 sous-titres'), findsOneWidget);

    // Retrait puis nouvel ajout.
    await t.tap(find.byKey(const Key('bouton_srt')));
    await t.pumpAndSettle();
    expect(find.text('Ajouter un fichier SRT existant'), findsOneWidget);
    documents.prevoir(documentTexte('sous-titres.srt', _srt));
    await t.tap(find.byKey(const Key('bouton_srt')));
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('bouton_creer')));
    await laisser(t);
    final st = depot.sousTitresDe(cree!.id);
    expect([for (final s in st) (s.debutMs, s.finMs, s.texte)],
        [(1000, 3500, 'Habari é'), (4000, 6000, 'Asante')]);
    expect(messageCree, contains('2 sous-titres importés du SRT'));
  });

  testWidgets('SRT sans sous-titre lisible : message, rien d\'ajouté',
      (t) async {
    await ouvrir(t);
    documents.prevoir(documentTexte('vide.srt', 'pas un srt'));
    await t.tap(find.byKey(const Key('bouton_srt')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('erreur_srt')), findsOneWidget);
    expect(find.textContaining('Aucun sous-titre lisible'), findsOneWidget);
    expect(find.text('Ajouter un fichier SRT existant'), findsOneWidget);
  });

  testWidgets('SRT annulé : rien ne change', (t) async {
    await ouvrir(t);
    documents.prevoir(null);
    await t.tap(find.byKey(const Key('bouton_srt')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('erreur_srt')), findsNothing);
    expect(find.text('Ajouter un fichier SRT existant'), findsOneWidget);
  });

  testWidgets('vidéo illisible : erreur annoncée puis nouvel essai',
      (t) async {
    await ouvrir(t);
    analyseur.prevoir(const ErreurVideo('Cette vidéo n\'a pas pu être lue.'));
    await t.tap(find.byKey(const Key('zone_video')));
    await t.pumpAndSettle();
    expect(find.text('Vidéo illisible'), findsOneWidget);
    expect(find.textContaining('Toucher pour réessayer'), findsOneWidget);

    analyseur.prevoir(videoExemple);
    await t.tap(find.byKey(const Key('zone_video')));
    await t.pumpAndSettle();
    expect(find.text('Vidéo illisible'), findsNothing);
    expect(find.text('nouvelle-video.mp4'), findsOneWidget);
  });

  testWidgets('sélection annulée : l\'écran reste comme avant', (t) async {
    await ouvrir(t);
    analyseur.prevoir(null);
    await t.tap(find.byKey(const Key('zone_video')));
    await t.pumpAndSettle();
    expect(find.text('Choisir une vidéo'), findsOneWidget);
  });

  testWidgets('échec de création : message, formulaire conservé', (t) async {
    await ouvrir(t);
    analyseur.prevoir(videoExemple);
    depot.erreurCreer = const ErreurDepot(
        CodeErreurDepot.ecriture, 'Plus d\'espace sur l\'appareil.');
    await t.tap(find.byKey(const Key('zone_video')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('bouton_creer')));
    await laisser(t);
    expect(find.byKey(const Key('erreur_creation')), findsOneWidget);
    expect(find.text('Plus d\'espace sur l\'appareil.'), findsOneWidget);
    expect(find.text('nouvelle-video.mp4'), findsOneWidget);
    expect(cree, isNull);

    // Nouvel essai : la panne a disparu.
    await t.tap(find.byKey(const Key('bouton_creer')));
    await laisser(t);
    expect(cree, isNotNull);
  });

  testWidgets('pendant la création : bouton occupé, un seul projet',
      (t) async {
    await ouvrir(t);
    depot.delai = const Duration(milliseconds: 200);
    analyseur.prevoir(videoExemple);
    await t.tap(find.byKey(const Key('zone_video')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('bouton_creer')));
    await t.pump();
    expect(find.text('Création…'), findsOneWidget);
    await t.tap(find.byKey(const Key('bouton_creer')), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 300));
    expect(depot.nombreProjets, 1);
  });
}
