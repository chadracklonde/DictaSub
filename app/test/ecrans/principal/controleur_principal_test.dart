import 'package:dictasub/dictee/controleur_dictee.dart';
import 'package:dictasub/ecrans/principal/controleur_principal.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../dictee/aides.dart' as aides;
import 'banc.dart';

void main() {
  late Banc b;

  tearDown(() => b.liberer());

  group('horodatage : le sous-titre prend les temps du passage écouté', () {
    test('dicter après écoute : bornes du passage, texte transcrit', () async {
      b = await Banc.creer();
      await b.ecouter(12400, 16800);
      expect(b.c.passage, const Passage(12400, 16800));

      await b.dicter();
      await b.c.attendreTranscriptions();

      final s = b.c.document.sousTitres.single;
      // Dictée d'une seconde, passage de 4,4 s : les temps sont ceux du passage.
      expect(s.debutMs, 12400);
      expect(s.finMs, 16800);
      expect(s.texte, 'Ceci est la traduction dictée du passage.');
      expect(s.clipAudio, isNotNull);
      expect(b.transcripteur.appels, hasLength(1));
      expect(b.c.avisTexte, 'Texte transcrit · horodatage du passage écouté');
      expect(b.sauvegardes, isNotEmpty);
    });

    test('la vidéo est mise en pause pendant la dictée', () async {
      b = await Banc.creer();
      await b.lecture.allerA(12400);
      await b.lecture.lire();
      b.lecteur.emettrePosition(13000);
      expect(b.lecteur.lectureEnCours, isTrue);
      b.c.dictee.appuiDebut();
      expect(b.lecteur.lectureEnCours, isFalse);
      expect(b.suivi.enDictee, isTrue);
      b.c.dictee.appuiAnnule();
      await b.attendre(() => !b.c.enRegistrement && !b.c.enSauvegarde);
      expect(b.suivi.enDictee, isFalse);
    });

    test('plus d\'écoute pendant la dictée : les temps ne bougent pas', () async {
      b = await Banc.creer();
      await b.ecouter(12400, 16800);
      final dictee = b.dicter();
      // La lecture continue de signaler des positions : le segment est figé.
      b.lecteur.emettrePosition(30000);
      await dictee;
      await b.c.attendreTranscriptions();
      final s = b.c.document.sousTitres.single;
      expect((s.debutMs, s.finMs), (12400, 16800));
    });

    test('une dictée sans nouvelle écoute demande quel passage viser', () async {
      b = await Banc.creer();
      await b.dicter();
      final d = b.c.demande;
      expect(d, isNotNull);
      expect(d!.titre, 'Quel passage viser ?');
      expect(b.c.document.estVide, isTrue);
      // Annuler : rien n'est posé, l'audio reste sur le disque.
      await d.choix.firstWhere((x) => x.libelle == 'Annuler').executer();
      expect(b.c.demande, isNull);
      expect(b.c.document.estVide, isTrue);
      expect(b.c.avisTexte, contains('reste sauvegardé'));
    });

    test('chevauchement : jamais en silence, on choisit', () async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await b.ecouter(4000, 8000);
      await b.dicter();
      final d = b.c.demande!;
      expect(d.titre, 'Chevauchement');
      expect(b.c.document.longueur, 2, reason: 'rien posé avant la réponse');
      await d.choix.firstWhere((x) => x.libelle.startsWith('Remplacer')).executer();
      await b.c.attendreTranscriptions();
      expect(b.c.document.longueur, 1);
      expect(b.c.document.sousTitres.single.debutMs, 4000);
      expect(b.c.document.sousTitres.single.finMs, 8000);
    });

    test('retour en arrière : l\'extension du début demande confirmation', () async {
      b = await Banc.creer();
      await b.ecouter(10000, 14000);
      // Retour en arrière puis relecture avant le début du segment.
      await b.ecouter(8000, 12000);
      await b.dicter();
      final d = b.c.demande!;
      expect(d.titre, 'Étendre le début du sous-titre ?');
      await d.choix.firstWhere((x) => x.libelle == 'Garder le début').executer();
      await b.c.attendreTranscriptions();
      final s = b.c.document.sousTitres.single;
      expect(s.debutMs, 10000);
    });

    test('bornes manuelles : elles priment', () async {
      b = await Banc.creer();
      await b.ecouter(12400, 16800);
      b.c.deplacerBorne(debut: true, deltaMs: 100);
      b.c.deplacerBorne(debut: false, deltaMs: -100);
      expect(b.c.passage, const Passage(12500, 16700));
      await b.dicter();
      await b.c.attendreTranscriptions();
      final s = b.c.document.sousTitres.single;
      expect((s.debutMs, s.finMs), (12500, 16700));
      // Le réglage est consommé : le passage suivant part de la fin posée.
      expect(b.c.passage, const Passage(16700, 16800));
    });
  });

  group('transcription', () {
    test('échec : le sous-titre est posé, le clip gardé, rien n\'est perdu', () async {
      b = await Banc.creer();
      b.transcripteur.echec = 'réseau coupé.';
      await b.ecouter(12400, 16800);
      await b.dicter();
      await b.c.attendreTranscriptions();
      final s = b.c.document.sousTitres.single;
      expect((s.debutMs, s.finMs), (12400, 16800));
      expect(s.texte, isEmpty);
      expect(s.clipAudio, isNotNull);
      expect(b.c.avisType, TypeAvis.erreur);
      expect(b.c.avisTexte, contains('La dictée est conservée'));
      expect(b.c.transcriptionEnCours, isFalse);
    });

    test('texte vide : avis clair, pas de texte posé', () async {
      b = await Banc.creer(textes: ['  ']);
      await b.ecouter(1000, 5000);
      await b.dicter();
      await b.c.attendreTranscriptions();
      expect(b.c.document.sousTitres.single.texte, isEmpty);
      expect(b.c.avisTexte, contains('Aucune parole reconnue'));
    });

    test('le texte écrit pendant la transcription n\'est pas écrasé', () async {
      b = await Banc.creer(delaiTranscription: const Duration(milliseconds: 100));
      await b.ecouter(1000, 5000);
      await b.dicter();
      expect(b.c.transcriptionEnCours, isTrue);
      await b.c.ouvrir('n1');
      b.c.changerTexte('Écrit à la main');
      b.c.validerBrouillon();
      await b.c.attendreTranscriptions();
      expect(b.c.document.parId('n1')!.texte, 'Écrit à la main');
    });
  });

  group('correction et redictée : l\'horodatage ne change jamais', () {
    test('corriger le texte garde les bornes (EF12)', () async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await b.c.ouvrir('a');
      b.c.changerTexte('Texte corrigé');
      b.c.terminer();
      final s = b.c.document.parId('a')!;
      expect(s.texte, 'Texte corrigé');
      expect((s.debutMs, s.finMs), (2000, 5500));
    });

    test('ouvrir un sous-titre : pause et lecture à son début', () async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await b.lecture.lire();
      await b.c.ouvrir('b');
      expect(b.lecteur.lectureEnCours, isFalse);
      expect(b.lecteur.positionCourante, 6100);
      expect(b.c.passage, const Passage(6100, 9000));
    });

    test('redicter garde l\'horodatage, même après une nouvelle écoute (EF13)', () async {
      b = await Banc.creer(
        sousTitres: sousTitresMaquette,
        textes: ['Nouvelle version dictée de ce passage.'],
      );
      await b.c.ouvrir('a');
      // Écoute d'un tout autre endroit pendant la correction.
      await b.ecouter(40000, 44000);
      await b.dicter();
      await b.c.attendreTranscriptions();
      final s = b.c.document.parId('a')!;
      expect(s.texte, 'Nouvelle version dictée de ce passage.');
      expect((s.debutMs, s.finMs), (2000, 5500));
      expect(b.c.document.longueur, 2);
      expect(b.c.avisTexte, 'Texte redicté · horodatage conservé');
    });

    test('Redicter du panneau : une dictée à arrêter au bouton', () async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await b.c.ouvrir('b');
      b.c.redicterManuellement();
      await b.attendre(() => b.micro.demarrages == 1);
      expect(b.c.enRegistrement, isTrue);
      expect(b.c.dicteeManuelle, isTrue);
      b.micro.emettre(aides.enOctets(aides.genererSignal([const aides.Passage.voix(1)])));
      await b.attendre(() => b.c.dictee.duree >= const Duration(seconds: 1));
      b.c.dictee.activationAccessible();
      await b.attendre(() => b.c.dictee.etat == EtatDictee.inactif && b.c.dictee.dernierClip != null);
      await b.c.attendreTranscriptions();
      final s = b.c.document.parId('b')!;
      expect((s.debutMs, s.finMs), (6100, 9000));
    });

    test('annuler défait la dernière action (EF23)', () async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await b.c.ouvrir('a');
      b.c.changerTexte('Autre texte');
      b.c.validerBrouillon();
      expect(b.c.peutAnnuler, isTrue);
      b.c.annuler();
      expect(b.c.document.parId('a')!.texte, sousTitresMaquette.first.texte);
      expect(b.c.peutAnnuler, isFalse);
    });

    test('la saisie est enregistrée seule après une pause de frappe', () async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await b.c.ouvrir('a');
      b.c.changerTexte('Auto');
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(b.c.document.parId('a')!.texte, 'Auto');
      expect(b.sauvegardes.last.parId('a')!.texte, 'Auto');
    });
  });

  group('bornes ±0,1 s', () {
    test('sur un sous-titre : le texte ne bouge pas', () async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await b.c.ouvrir('a');
      b.c.deplacerBorne(debut: true, deltaMs: -100);
      b.c.deplacerBorne(debut: false, deltaMs: 100);
      final s = b.c.document.parId('a')!;
      expect((s.debutMs, s.finMs), (1900, 5600));
      expect(s.texte, sousTitresMaquette.first.texte);
    });

    test('un réglage qui chevaucherait un voisin est refusé avec un message', () async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await b.c.ouvrir('a');
      for (var i = 0; i < 5; i++) {
        b.c.deplacerBorne(debut: false, deltaMs: 100);
      }
      expect(b.c.document.parId('a')!.finMs, 6000);
      // 6100 touche le voisin sans le recouvrir : accepté ; 6200 refusé.
      b.c.deplacerBorne(debut: false, deltaMs: 100);
      expect(b.c.document.parId('a')!.finMs, 6100);
      b.c.deplacerBorne(debut: false, deltaMs: 100);
      expect(b.c.document.parId('a')!.finMs, 6100);
      expect(b.c.avisType, TypeAvis.erreur);
    });

    test('durée minimale de 0,5 s', () async {
      b = await Banc.creer();
      await b.ecouter(1000, 1600);
      b.c.deplacerBorne(debut: false, deltaMs: -100);
      expect(b.c.passage, const Passage(1000, 1500));
      b.c.deplacerBorne(debut: false, deltaMs: -100);
      expect(b.c.passage, const Passage(1000, 1500));
      expect(b.c.avisTexte, contains('trop court'));
    });

    test('calage sur le silence le plus proche (EF20)', () async {
      b = await Banc.creer();
      // Silences simulés : 3500-4000 ms, puis 7500-8000 ms, etc.
      await b.ecouter(1000, 3300);
      await b.c.caler(debut: false);
      expect(b.c.passage!.finMs, 3750);
      expect(b.c.avisTexte, startsWith('Fin calé sur un silence'));
    });
  });

  group('écoute, boucle et vitesse', () {
    test('Écouter : retour au début, lecture, pause automatique à la fin', () async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await b.c.ouvrir('a');
      await b.c.ecouterPassage();
      expect(b.lecteur.positionCourante, 2000);
      expect(b.lecteur.lectureEnCours, isTrue);
      b.lecteur.emettrePosition(4000);
      expect(b.lecteur.lectureEnCours, isTrue);
      b.lecteur.emettrePosition(5500);
      await Future<void>.delayed(Duration.zero);
      expect(b.lecteur.lectureEnCours, isFalse);
      expect(b.c.ecoutePassage, isFalse);
    });

    test('boucle : retour au début à la fin du passage, sans pause', () async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      await b.c.ouvrir('a');
      b.c.basculerBoucle();
      await b.lecture.lire();
      b.lecteur.emettrePosition(5000);
      b.lecteur.emettrePosition(5600);
      await Future<void>.delayed(Duration.zero);
      expect(b.lecteur.lectureEnCours, isTrue);
      expect(b.lecteur.positionCourante, 2000);
    });

    test('boucle sur le passage écouté : bornes figées, pas de retour immédiat', () async {
      b = await Banc.creer();
      await b.ecouter(12400, 16800);
      b.c.basculerBoucle();
      expect(b.c.passage, const Passage(12400, 16800));
      await b.lecture.allerA(12400);
      await b.lecture.lire();
      b.lecteur.emettrePosition(13000);
      expect(b.lecteur.positionCourante, 13000);
      b.lecteur.emettrePosition(16900);
      await Future<void>.delayed(Duration.zero);
      expect(b.lecteur.positionCourante, 12400);
      b.c.basculerBoucle();
      expect(b.c.passage!.debutMs, 12400);
    });

    test('vitesse : 1×, puis 1,25×, 0,5×, 0,75× et retour à 1×', () async {
      b = await Banc.creer();
      expect(b.c.vitesse, 1.0);
      final vues = <double>[];
      for (var i = 0; i < 4; i++) {
        await b.c.changerVitesse();
        vues.add(b.lecteur.vitesse);
      }
      expect(vues, [1.25, 0.5, 0.75, 1.0]);
    });
  });

  group('lisibilité', () {
    test('alertes du paquet lisibilite, limites réglables', () async {
      b = await Banc.creer(sousTitres: sousTitresMaquette);
      final a = b.c.alertesDe(sousTitresMaquette[1]);
      expect(a, isNotEmpty);
      expect(b.c.alertesDe(sousTitresMaquette[0]), isEmpty);
    });
  });

  test('sous-titre à une position (dichotomie)', () async {
    b = await Banc.creer(sousTitres: sousTitresMaquette);
    expect(b.c.sousTitreA(3000)!.id, 'a');
    expect(b.c.sousTitreA(7000)!.id, 'b');
    expect(b.c.sousTitreA(5800), isNull);
    expect(b.c.sousTitreA(0), isNull);
  });
}
