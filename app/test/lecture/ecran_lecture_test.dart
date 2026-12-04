import 'package:dictasub/lecture/controleur_lecture.dart';
import 'package:dictasub/lecture/ecran_lecture.dart';
import 'package:dictasub/lecture/lecteur_simule.dart';
import 'package:dictasub/lecture/selecteur_video.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _SelecteurFactice implements SelecteurVideo {
  _SelecteurFactice(this.video);
  VideoChoisie? video;
  int appels = 0;
  @override
  Future<VideoChoisie?> choisir() async {
    appels++;
    return video;
  }
}

void main() {
  late LecteurSimule lecteur;
  late ControleurLecture c;
  late _SelecteurFactice selecteur;

  Future<void> monter(WidgetTester t, {bool importer = true}) async {
    lecteur = LecteurSimule(dureeInitialeMs: 3600000);
    c = ControleurLecture(lecteur);
    selecteur = _SelecteurFactice(
        const VideoChoisie(source: '/video/cours.mp4', nom: 'cours.mp4'));
    await t.pumpWidget(MaterialApp(
      home: EcranLecture(controleur: c, selecteur: selecteur),
    ));
    if (importer) {
      await t.tap(find.byKey(const Key('bouton_importer')));
      await t.pumpAndSettle();
    }
  }

  testWidgets('avant import : invitation et boutons de lecture inactifs',
      (t) async {
    await monter(t, importer: false);
    expect(find.textContaining('Importez une vidéo'), findsOneWidget);
    final b = t.widget<FilledButton>(find.byKey(const Key('bouton_lecture')));
    expect(b.onPressed, isNull);
  });

  testWidgets('import : la vidéo s\'ouvre par son chemin, durée affichée',
      (t) async {
    await monter(t);
    expect(selecteur.appels, 1);
    expect(lecteur.source, '/video/cours.mp4');
    expect(find.byKey(const Key('video_simulee')), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('texte_duree'))).data,
        '1:00:00');
    expect(t.widget<Text>(find.byKey(const Key('texte_position'))).data,
        '00:00');
  });

  testWidgets('annulation du choix : rien ne change', (t) async {
    await monter(t, importer: false);
    selecteur.video = null;
    await t.tap(find.byKey(const Key('bouton_importer')));
    await t.pumpAndSettle();
    expect(c.ouvert, isFalse);
    expect(find.textContaining('Importez une vidéo'), findsOneWidget);
  });

  testWidgets('échec d\'ouverture : message d\'erreur visible', (t) async {
    await monter(t, importer: false);
    lecteur.echecOuverture = true;
    selecteur.video = const VideoChoisie(
        source: 'content://media/42', nom: 'film.mp4');
    await t.tap(find.byKey(const Key('bouton_importer')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('bandeau_erreur')), findsOneWidget);
    expect(find.textContaining('Impossible d\'ouvrir cette vidéo'),
        findsOneWidget);
  });

  testWidgets('boutons tactiles d\'au moins 56 dp', (t) async {
    await monter(t);
    for (final cle in [
      'bouton_importer',
      'bouton_reculer_long',
      'bouton_reculer_court',
      'bouton_lecture',
      'bouton_avancer_court',
      'bouton_avancer_long',
      'bouton_rejouer',
    ]) {
      final taille = t.getSize(find.byKey(Key(cle)));
      expect(taille.height, greaterThanOrEqualTo(56), reason: cle);
      expect(taille.width, greaterThanOrEqualTo(56), reason: cle);
    }
  });

  testWidgets('boutons : lecture/pause, pas, rejeu', (t) async {
    await monter(t);
    await t.tap(find.byKey(const Key('bouton_lecture')));
    await t.pump();
    expect(c.enLecture, isTrue);
    expect(find.text('Pause'), findsOneWidget);
    lecteur.emettrePosition(100000);
    await t.pump();
    await t.tap(find.byKey(const Key('bouton_avancer_court')));
    await t.tap(find.byKey(const Key('bouton_reculer_long')));
    await t.tap(find.byKey(const Key('bouton_rejouer')));
    expect(lecteur.sauts, [105000, 95000, 90000]);
    await t.tap(find.byKey(const Key('bouton_lecture')));
    await t.pump();
    expect(c.enLecture, isFalse);
  });

  testWidgets('curseur : déplacer saute à la position', (t) async {
    await monter(t);
    await t.tap(find.byKey(const Key('curseur_position')));
    await t.pump();
    expect(lecteur.sauts, isNotEmpty);
    expect(c.positionMs, greaterThan(0));
  });

  testWidgets('position affichée suit le lecteur', (t) async {
    await monter(t);
    lecteur.emettrePosition(3725000);
    await t.pump();
    expect(t.widget<Text>(find.byKey(const Key('texte_position'))).data,
        '1:02:05');
  });

  testWidgets('raccourcis clavier : espace, flèches, Maj+flèches, R',
      (t) async {
    await monter(t);
    lecteur.emettrePosition(100000);
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.space);
    await t.pump();
    expect(c.enLecture, isTrue);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyR);
    await t.pump();
    expect(lecteur.sauts, [105000, 100000, 110000, 100000, 95000]);
    await t.sendKeyEvent(LogicalKeyboardKey.space);
    await t.pump();
    expect(c.enLecture, isFalse);
  });

  testWidgets('réglages : pas court et rejeu modifiables', (t) async {
    await monter(t);
    await t.tap(find.byKey(const Key('bouton_reglages')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('reglage_pas_court')));
    await t.pumpAndSettle();
    await t.tap(find.text('10 s').last);
    await t.pumpAndSettle();
    expect(c.pasCourtS, 10);
    await t.tap(find.byKey(const Key('reglage_rejeu')));
    await t.pumpAndSettle();
    await t.tap(find.text('20 s').last);
    await t.pumpAndSettle();
    expect(c.rejeuS, 20);
  });
}
