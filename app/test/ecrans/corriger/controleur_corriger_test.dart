import 'package:dictasub/ecrans/corriger/controleur_corriger.dart';
import 'package:edition/edition.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisibilite/lisibilite.dart';
import 'package:modele/modele.dart';

import 'aides.dart';

void main() {
  SousTitre b(ControleurCorriger c) => c.edition.document.parId('b')!;

  group('règle d’horodatage : corriger et redicter ne changent aucun temps', () {
    test('corriger le texte', () {
      final c = controleurDeTest();
      final avant = b(c);
      c.modifierBrouillon('Texte corrigé au clavier.');
      c.validerBrouillon();
      expect(b(c).texte, 'Texte corrigé au clavier.');
      expect(b(c).debutMs, avant.debutMs);
      expect(b(c).finMs, avant.finMs);
      expect(b(c).clipAudio, avant.clipAudio);
    });

    test('redicter garde les bornes et remplace le clip', () async {
      final c = controleurDeTest(
        transcripteur: TranscripteurFactice('Nouveau texte.'),
      );
      final avant = b(c);
      c.commencerRedictee();
      // La nouvelle dictée dure 3 s : ses temps n'interviennent pas.
      await c.traiterClip(clipDeTest());
      expect(c.phase, PhaseCorriger.edition);
      expect(b(c).texte, 'Nouveau texte.');
      expect(b(c).debutMs, avant.debutMs);
      expect(b(c).finMs, avant.finMs);
      expect(b(c).clipAudio, 'clips/clip1.net.wav');
      expect(c.notice, contains('00:30,0 → 00:40,0'));
    });

    test('annuler une correction ou une redictée ne change pas non plus les temps', () async {
      final c = controleurDeTest();
      c.modifierBrouillon('X');
      c.validerBrouillon();
      c.commencerRedictee();
      await c.traiterClip(clipDeTest());
      c.annuler();
      c.annuler();
      expect(b(c).texte, 'Texte normal.');
      expect(b(c).debutMs, 30000);
      expect(b(c).finMs, 40000);
    });
  });

  group('bornes (EF9)', () {
    test('±0,1 s', () {
      final c = controleurDeTest();
      c.ajuster(Bord.debut, 100);
      c.ajuster(Bord.fin, -100);
      expect(c.debutMs, 30100);
      expect(c.finMs, 39900);
    });

    test('durée minimale 0,5 s et début positif : refus expliqué', () {
      final doc = Document.depuis(const [
        SousTitre(id: 'b', debutMs: 0, finMs: 600, texte: 'Court'),
      ]);
      final c = controleurDeTest(document: doc);
      c.ajuster(Bord.debut, -100);
      expect(c.debutMs, 0);
      expect(c.notice, contains('00:00,0'));
      c.ajuster(Bord.fin, -100);
      expect(c.finMs, 500);
      c.ajuster(Bord.fin, -100);
      expect(c.finMs, 500);
      expect(c.noticeEstErreur, isTrue);
      expect(c.notice, contains('0,5 s'));
    });

    test('chevauchement : jamais silencieux, trois choix', () {
      final c = controleurDeTest();
      c.ajuster(Bord.fin, 100); // 40,1 s : chevauche « c »
      expect(c.conflit, isNotNull);
      expect(c.finMs, 40000, reason: 'rien n’est appliqué');
      expect(c.edition.document.parId('c')!.debutMs, 40000);
      expect(
        c.conflit!.resolutionsPossibles,
        containsAll([
          Resolution.remplacer,
          Resolution.ajusterVoisins,
          Resolution.ajusterElement,
        ]),
      );
    });

    test('conflit : ajuster le voisin', () {
      final c = controleurDeTest();
      c.ajuster(Bord.fin, 100);
      c.resoudreConflit(Resolution.ajusterVoisins);
      expect(c.conflit, isNull);
      expect(c.finMs, 40100);
      expect(c.edition.document.parId('c')!.debutMs, 40100);
      c.annuler();
      expect(c.finMs, 40000);
      expect(c.edition.document.parId('c')!.debutMs, 40000);
    });

    test('conflit : remplacer supprime le voisin, annulable', () {
      final c = controleurDeTest();
      c.ajuster(Bord.fin, 100);
      c.resoudreConflit(Resolution.remplacer);
      expect(c.edition.document.parId('c'), isNull);
      c.annuler();
      expect(c.edition.document.parId('c'), isNotNull);
      expect(c.finMs, 40000);
    });

    test('conflit : ajuster ce sous-titre', () {
      final c = controleurDeTest();
      c.ajuster(Bord.fin, 100);
      c.resoudreConflit(Resolution.ajusterElement);
      expect(c.conflit, isNull);
      expect(c.finMs, 40000, reason: 'retombe dans la place libre');
    });

    test('conflit : abandonner ne change rien', () {
      final avant = controleurDeTest().edition.document;
      final c = controleurDeTest();
      c.ajuster(Bord.fin, 100);
      c.abandonnerConflit();
      expect(c.conflit, isNull);
      expect(c.edition.document, avant);
      expect(c.peutAnnuler, isFalse);
    });
  });

  group('suppression et annulation (EF23)', () {
    test('supprimer puis annuler puis rétablir', () {
      final c = controleurDeTest();
      c.supprimer();
      expect(c.phase, PhaseCorriger.supprime);
      expect(c.sousTitre, isNull);
      expect(c.notice, contains('Annuler l’action'));
      c.annuler();
      expect(c.phase, PhaseCorriger.edition);
      expect(b(c), documentDeTest().parId('b'));
      c.retablir();
      expect(c.phase, PhaseCorriger.supprime);
      expect(c.sousTitre, isNull);
    });

    test('l’annulation ne remonte pas avant l’ouverture de l’écran', () {
      var ed = Edition(documentDeTest());
      final r = ed.document.corrigerTexte('a', 'Modifié ailleurs.') as Succes;
      ed = ed.appliquer(r);
      final c = ControleurCorriger(
        edition: ed,
        idSousTitre: 'b',
        transcripteur: TranscripteurFactice(),
      );
      expect(c.peutAnnuler, isFalse);
      c.annuler();
      expect(c.edition.document.parId('a')!.texte, 'Modifié ailleurs.');
    });

    test('toute action déclenche la sauvegarde par l’appelant', () {
      final sauv = <Edition>[];
      final c = controleurDeTest(sauvegardes: sauv);
      c.ajuster(Bord.fin, -100);
      c.supprimer();
      c.annuler();
      expect(sauv.length, 3);
    });
  });

  group('lisibilité (EF22) et découpage (EF25)', () {
    test('texte normal : aucune alerte, aucune proposition', () {
      final c = controleurDeTest();
      expect(c.alertes, isEmpty);
      expect(c.proposition, isNull);
    });

    test('lecture trop rapide', () {
      final c = controleurDeTest(id: 'v');
      expect(
        c.alertes.map((a) => a.type),
        contains(TypeAlerte.vitesseDeLecture),
      );
      expect(c.proposition, isNull);
    });

    test('trop long : proposition seulement, rien n’est appliqué d’office', () {
      final c = controleurDeTest();
      final avant = c.edition.document;
      c.modifierBrouillon(texteLong);
      final p = c.proposition!;
      expect(p.segments.length, greaterThan(1));
      expect(c.edition.document, avant);
      expect(c.phase, PhaseCorriger.edition);
    });

    test('accepter : coupes dans le passage écouté, annulation d’un coup', () {
      final c = controleurDeTest();
      c.modifierBrouillon(texteLong);
      final n = c.proposition!.segments.length;
      c.accepterDecoupage();
      expect(c.phase, PhaseCorriger.decoupe);
      final parts = c.edition.document.sousTitres
          .where((s) => s.debutMs >= 30000 && s.finMs <= 40000)
          .toList();
      expect(parts.length, n);
      expect(parts.first.debutMs, 30000);
      expect(parts.last.finMs, 40000);
      for (var i = 1; i < parts.length; i++) {
        expect(parts[i].debutMs, parts[i - 1].finMs);
      }
      // Les voisins n'ont pas bougé.
      expect(c.edition.document.parId('a'), documentDeTest().parId('a'));
      expect(c.edition.document.parId('c'), documentDeTest().parId('c'));
      // Un seul « Annuler » défait le découpage ; la saisie reste.
      c.annuler();
      expect(c.edition.document.longueur, 4);
      expect(c.phase, PhaseCorriger.edition);
      expect(c.brouillon, texteLong);
      c.annuler();
      expect(b(c).texte, 'Texte normal.');
      c.retablir();
      c.retablir();
      expect(c.edition.document.longueur, 3 + n);
    });
  });

  group('redictée (EF13)', () {
    test('échec de transcription : clip conservé, nouvel essai possible', () async {
      final t = TranscripteurFactice()..echec = Exception('réseau coupé');
      final c = controleurDeTest(transcripteur: t);
      c.commencerRedictee();
      await c.traiterClip(clipDeTest());
      expect(c.phase, PhaseCorriger.redictee);
      expect(c.erreurRedictee, contains('conservée'));
      expect(c.clipEnAttente, isNotNull);
      expect(b(c).texte, 'Texte normal.');
      t.echec = null;
      await c.reessayerTranscription();
      expect(c.phase, PhaseCorriger.edition);
      expect(b(c).texte, 'Texte redicté.');
      expect(t.appels.length, 2);
    });

    test('annuler la redictée ne change rien', () {
      final c = controleurDeTest();
      c.commencerRedictee();
      c.annulerRedictee();
      expect(c.phase, PhaseCorriger.edition);
      expect(c.peutAnnuler, isFalse);
    });

    test('clip sans voix ou texte vide : rien n’est remplacé', () async {
      final c = controleurDeTest(transcripteur: TranscripteurFactice('  '));
      c.commencerRedictee();
      await c.traiterClip(clipDeTest(voix: false));
      expect(c.erreurRedictee, contains('Aucune voix'));
      await c.traiterClip(clipDeTest());
      expect(c.erreurRedictee, contains('Aucun texte'));
      expect(b(c).texte, 'Texte normal.');
    });

    test('annuler pendant la transcription ignore le résultat tardif', () async {
      final c = controleurDeTest();
      c.commencerRedictee();
      final f = c.traiterClip(clipDeTest());
      c.annulerRedictee();
      await f;
      expect(b(c).texte, 'Texte normal.');
      expect(c.phase, PhaseCorriger.edition);
    });
  });
}
