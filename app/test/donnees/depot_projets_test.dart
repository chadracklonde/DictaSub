import 'dart:io';
import 'dart:typed_data';

import 'package:dictasub/donnees/depot_projets.dart';
import 'package:dictasub/donnees/depot_projets_memoire.dart';
import 'package:dictasub/donnees/depot_projets_stockage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formats/formats.dart';
import 'package:stockage/stockage.dart';

const _video = InfosVideo(
    source: '/films/entretien.mp4',
    nom: 'entretien.mp4',
    tailleOctets: 1200000000,
    dureeMs: 5050000);

Uint8List _octets(int n) =>
    Uint8List.fromList(List.generate(n, (i) => (i * 7) & 0xff));

Uint8List _fichierProjet({ReferenceVideo? video}) {
  final clips = {'clips/a.wav': _octets(64)};
  return exporterProjet(
    ProjetDictaSub(
      nom: 'Projet reçu',
      langues: const ['fr', 'sw'],
      video: video,
      sousTitres: const [
        SousTitre(
            id: 'a', debutMs: 1000, finMs: 4000, texte: 'Bonjour', clipAudio: 'clips/a.wav'),
        SousTitre(id: 'b', debutMs: 5000, finMs: 7500, texte: 'Merci'),
      ],
    ),
    clips,
  );
}

const _srt = '1\n00:00:01,000 --> 00:00:03,500\nHabari\n\n'
    '2\n00:00:04,000 --> 00:00:06,000\nAsante\n';

/// Comportements que toute implémentation du dépôt doit respecter.
void _contrat(String nom, Future<DepotProjets> Function() creer,
    {Future<void> Function()? nettoyer}) {
  group('Contrat $nom', () {
    late DepotProjets depot;
    setUp(() async => depot = await creer());
    if (nettoyer != null) tearDown(nettoyer);

    test('liste vide au départ', () async {
      expect(await depot.lister(), isEmpty);
    });

    test('création sans SRT : état « à commencer », durée connue', () async {
      final r = await depot.creer(const NouveauProjet(
          nom: 'Entretien',
          langueSource: 'fr',
          langueCible: 'sw',
          video: _video));
      expect(r.etat, EtatProjet.aCommencer);
      expect(r.dureeMs, 5050000);
      expect(r.nombreSousTitres, 0);
      expect(r.progression, 0);
      expect((await depot.lister()).single.nom, 'Entretien');
    });

    test('création avec SRT : temps du fichier conservés', () async {
      final srt = lireSrt(_srt, ids: nouvelId);
      final r = await depot.creer(NouveauProjet(
          nom: 'Avec SRT',
          langueSource: 'fr',
          langueCible: 'sw',
          video: _video,
          sousTitres: srt.sousTitres));
      expect(r.nombreSousTitres, 2);
      expect(r.derniereFinMs, 6000);
      expect(r.etat, EtatProjet.enCours);
      final ouvert = await depot.ouvrir(r.id);
      expect([for (final s in ouvert.sousTitres) (s.debutMs, s.finMs)],
          [(1000, 3500), (4000, 6000)]);
      expect(ouvert.cheminVideo, _video.source);
    });

    test('un SRT vide est refusé avant la création', () {
      expect(() => lireSrt('rien du tout', ids: nouvelId),
          throwsA(isA<FormatException>()));
    });

    test('la progression suit la position ou le dernier sous-titre', () async {
      final r = await depot.creer(NouveauProjet(
          nom: 'P',
          langueSource: 'fr',
          video: _video,
          sousTitres: const [
            SousTitre(id: 'x', debutMs: 0, finMs: 1010000, texte: 'a')
          ]));
      expect(r.progression, closeTo(0.2, 0.001));
      expect(r.pourcentage, 20);
      expect(r.reprendreAMs, 1010000);
    });

    test('supprimer retire le projet de la liste', () async {
      final r = await depot.creer(const NouveauProjet(
          nom: 'À supprimer', langueSource: 'fr', video: _video));
      await depot.supprimer(r.id);
      expect(await depot.lister(), isEmpty);
      expect(
          () => depot.ouvrir(r.id),
          throwsA(isA<ErreurDepot>().having(
              (e) => e.code, 'code', CodeErreurDepot.projetIntrouvable)));
    });

    test('marquer exporté change l\'état', () async {
      final r = await depot.creer(NouveauProjet(
          nom: 'P',
          langueSource: 'fr',
          video: _video,
          sousTitres: const [
            SousTitre(id: 'x', debutMs: 0, finMs: 1000, texte: 'a')
          ]));
      await depot.marquerExporte(r.id);
      expect((await depot.lister()).single.etat, EtatProjet.exporte);
    });

    test('import d\'un fichier projet : vidéo vérifiée puis projet créé',
        () async {
      final attente = await depot.lireFichierProjet(
          _fichierProjet(video: _video.reference));
      expect(attente.nom, 'Projet reçu');
      expect(attente.nombreSousTitres, 2);

      // Autre taille : refus clair, rien n'est créé.
      const autre = InfosVideo(
          source: '/x/autre.mp4',
          nom: 'autre.mp4',
          tailleOctets: 1100000000,
          dureeMs: 5050000);
      await expectLater(
          depot.terminerImport(attente, autre),
          throwsA(isA<ErreurDepot>()
              .having((e) => e.code, 'code', CodeErreurDepot.videoDifferente)
              .having((e) => e.message, 'message', contains('Taille'))));
      expect(await depot.lister(), isEmpty);

      // Même vidéo (nom et chemin différents, durée à 300 ms près).
      const bonne = InfosVideo(
          source: '/sdcard/Movies/copie.mp4',
          nom: 'copie.mp4',
          tailleOctets: 1200000000,
          dureeMs: 5050300);
      final r = await depot.terminerImport(attente, bonne);
      expect(r.nom, 'Projet reçu');
      expect(r.langueSource, 'fr');
      expect(r.langueCible, 'sw');
      expect(r.nombreSousTitres, 2);
      final ouvert = await depot.ouvrir(r.id);
      expect(ouvert.cheminVideo, '/sdcard/Movies/copie.mp4');
      expect([for (final s in ouvert.sousTitres) (s.debutMs, s.finMs, s.texte)],
          [(1000, 4000, 'Bonjour'), (5000, 7500, 'Merci')]);
    });

    test('importer deux fois le même fichier ne provoque aucune collision',
        () async {
      final attente = await depot
          .lireFichierProjet(_fichierProjet(video: _video.reference));
      await depot.terminerImport(attente, _video);
      await depot.terminerImport(attente, _video);
      expect(await depot.lister(), hasLength(2));
    });

    test('un fichier qui n\'est pas un projet est refusé', () async {
      await expectLater(
          depot.lireFichierProjet(Uint8List.fromList([1, 2, 3])),
          throwsA(isA<ErreurProjet>()));
    });

    test('rattacher une vidéo à un projet existant la vérifie', () async {
      final r = await depot.creer(const NouveauProjet(
          nom: 'P', langueSource: 'fr', video: _video));
      const fausse = InfosVideo(
          source: '/y.mp4', nom: 'y.mp4', tailleOctets: 5, dureeMs: 5050000);
      await expectLater(depot.rattacherVideo(r.id, fausse),
          throwsA(isA<ErreurDepot>()));
      expect(await depot.referenceVideo(r.id), _video.reference);
      const ok = InfosVideo(
          source: '/nouvelle/place.mp4',
          nom: 'place.mp4',
          tailleOctets: 1200000000,
          dureeMs: 5050000);
      await depot.rattacherVideo(r.id, ok);
      expect((await depot.ouvrir(r.id)).cheminVideo, '/nouvelle/place.mp4');
    });

    test('recuperer rend un rapport', () async {
      final rapport = await depot.recuperer();
      expect(rapport.rienAVoir, isTrue);
    });
  });
}

void main() {
  _contrat('mémoire', () async => DepotProjetsMemoire());

  final ouverts = <Stockage>[];
  final racines = <Directory>[];
  _contrat('stockage', () async {
    final racine = await Directory.systemTemp.createTemp('depot_projets_');
    racines.add(racine);
    final stockage = await Stockage.ouvrir(racine);
    ouverts.add(stockage);
    return DepotProjetsStockage(stockage, existeVideo: (_) async => true);
  }, nettoyer: () async {
    for (final s in ouverts) {
      await s.fermer();
    }
    ouverts.clear();
    for (final r in racines) {
      await r.delete(recursive: true);
    }
    racines.clear();
  });

  group('Dépôt sur stockage : règles propres', () {
    late Directory racine;
    late Stockage stockage;
    late DepotProjetsStockage depot;
    late File video;

    setUp(() async {
      racine = await Directory.systemTemp.createTemp('depot_projets_');
      stockage = await Stockage.ouvrir(Directory('${racine.path}/donnees'));
      depot = DepotProjetsStockage(stockage);
      video = File('${racine.path}/film.mp4')..writeAsBytesSync(_octets(2048));
    });
    tearDown(() async {
      await stockage.fermer();
      await racine.delete(recursive: true);
    });

    InfosVideo infos() => InfosVideo(
        source: video.path,
        nom: 'film.mp4',
        tailleOctets: 2048,
        dureeMs: 60000);

    test('la vidéo est référencée, jamais copiée, ni touchée à la suppression',
        () async {
      final r = await depot.creer(NouveauProjet(
          nom: 'Film', langueSource: 'fr', video: infos()));
      // Aucune copie de la vidéo sous la racine du stockage.
      final copies = Directory('${racine.path}/donnees')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.lengthSync() >= 2048 && f.path.endsWith('.mp4'));
      expect(copies, isEmpty);
      await depot.supprimer(r.id);
      expect(video.existsSync(), isTrue);
      expect(video.readAsBytesSync(), _octets(2048));
      expect(Directory('${racine.path}/donnees/projets/${r.id}').existsSync(),
          isFalse);
    });

    test('vidéo déplacée : projet à rattacher, puis rattaché', () async {
      final r = await depot.creer(NouveauProjet(
          nom: 'Film', langueSource: 'fr', video: infos()));
      expect(r.videoAReattacher, isFalse);
      video.renameSync('${racine.path}/deplace.mp4');
      var l = await depot.lister();
      expect(l.single.etat, EtatProjet.videoAReattacher);
      expect((await depot.ouvrir(r.id)).cheminVideo, isNull);
      await depot.rattacherVideo(
          r.id,
          InfosVideo(
              source: '${racine.path}/deplace.mp4',
              nom: 'deplace.mp4',
              tailleOctets: 2048,
              dureeMs: 60100));
      l = await depot.lister();
      expect(l.single.etat, EtatProjet.aCommencer);
    });

    test('import avec clips : audios conservés dans le projet', () async {
      final attente = await depot.lireFichierProjet(_fichierProjet());
      final r = await depot.terminerImport(attente, infos());
      final ouvert = await depot.ouvrir(r.id);
      final avecClip = ouvert.sousTitres.firstWhere((s) => s.clipAudio != null);
      expect(stockage.fichierClip(r.id, avecClip.clipAudio!).readAsBytesSync(),
          _octets(64));
    });

    test('échec en cours de création : aucun projet à moitié créé', () async {
      // Ids de sous-titres en double : la 2e insertion échoue.
      final doublons = [
        const SousTitre(id: 'dup', debutMs: 0, finMs: 10, texte: 'a'),
        const SousTitre(id: 'dup', debutMs: 20, finMs: 30, texte: 'b'),
      ];
      await expectLater(
          depot.creer(NouveauProjet(
              nom: 'X',
              langueSource: 'fr',
              video: infos(),
              sousTitres: doublons)),
          throwsA(isA<ErreurDepot>()
              .having((e) => e.code, 'code', CodeErreurDepot.ecriture)));
      expect(await depot.lister(), isEmpty);
      expect(await stockage.projets(), isEmpty);
    });

    test('recuperer : rapport initial puis nouveau parcours', () async {
      final a = await depot.recuperer();
      final b = await depot.recuperer();
      expect(a.rienAVoir, isTrue);
      expect(b.rienAVoir, isTrue);
    });

    test('recuperer signale une dictée en attente après fermeture brutale',
        () async {
      final r = await depot.creer(
          NouveauProjet(nom: 'P', langueSource: 'fr', video: infos()));
      await stockage.creerBrouillon(r.id,
          clip: _octets(32), debutMs: 0, finMs: 1000);
      // Réouverture, comme après un arrêt brutal (la base est déjà validée).
      await stockage.fermer();
      stockage = await Stockage.ouvrir(Directory('${racine.path}/donnees'));
      depot = DepotProjetsStockage(stockage);
      final rapport = await depot.recuperer();
      expect(rapport.dicteesEnAttente, 1);
      expect(rapport.rienAVoir, isFalse);
    });

    test('aucune clé d\'API dans le dossier d\'un projet', () async {
      final r = await depot.creer(
          NouveauProjet(nom: 'P', langueSource: 'fr', video: infos()));
      final meta =
          File('${racine.path}/donnees/projets/${r.id}/meta.json').readAsStringSync();
      expect(meta.toLowerCase(), isNot(contains('key')));
      expect(meta.toLowerCase(), isNot(contains('cle')));
      expect(meta.toLowerCase(), isNot(contains('token')));
    });
  });
}
