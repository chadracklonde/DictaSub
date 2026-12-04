import 'dart:io';
import 'dart:typed_data';

import 'package:dictasub/donnees/depot_projets.dart';
import 'package:dictasub/donnees/depot_projets_memoire.dart';
import 'package:dictasub/donnees/depot_projets_stockage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockage/stockage.dart';

const _video = InfosVideo(
  source: '/films/entretien.mp4',
  nom: 'entretien.mp4',
  tailleOctets: 1000,
  dureeMs: 600000,
);

Uint8List _audio(int n) => Uint8List.fromList(List.generate(64, (i) => i + n));

/// Écrit un clip de travail comme le fait `DossierClips` et le met à l'abri.
Future<String> _dicter(
  DepotProjets depot,
  String projet,
  String id,
  int graine,
) async {
  final d = depot.dossierClips(projet)..createSync(recursive: true);
  final f = File('${d.path}/$id.wav')..writeAsBytesSync(_audio(graine));
  await depot.mettreDicteeAbri(projet, idDictee: id, cheminAudio: f.path);
  return '$id.wav';
}

void _contrat(
  String nom,
  Future<DepotProjets> Function() creer, {
  Future<void> Function()? nettoyer,
}) {
  group('Sauvegarde automatique ($nom)', () {
    late DepotProjets depot;
    late String pid;
    setUp(() async {
      depot = await creer();
      pid = (await depot.creer(
        const NouveauProjet(
          nom: 'P',
          langueSource: 'fr',
          langueCible: 'sw',
          video: _video,
        ),
      )).id;
    });
    if (nettoyer != null) tearDown(nettoyer);

    test('dictée dont la transcription échoue : clip ET sous-titre gardés',
        () async {
      final nomClip = await _dicter(depot, pid, 'clip1', 1);
      await depot.enregistrerSousTitres(pid, [
        SousTitre(
            id: 'a', debutMs: 1000, finMs: 4000, texte: '', clipAudio: nomClip),
      ]);
      final ouvert = await depot.ouvrir(pid);
      expect(ouvert.sousTitres, hasLength(1));
      expect(ouvert.sousTitres.single.texte, '');
      expect(ouvert.sousTitres.single.debutMs, 1000);
      final clips = await depot.chargerClips(pid);
      expect(clips[ouvert.sousTitres.single.clipAudio], _audio(1));
    });

    test('texte puis bornes puis suppression', () async {
      final c = await _dicter(depot, pid, 'clip1', 1);
      final a = SousTitre(
          id: 'a', debutMs: 1000, finMs: 4000, texte: '', clipAudio: c);
      await depot.enregistrerSousTitres(pid, [a]);
      await depot.enregistrerSousTitres(pid, [
        SousTitre(
            id: 'a',
            debutMs: 1000,
            finMs: 4000,
            texte: 'Bonjour',
            clipAudio: c),
      ]);
      expect((await depot.ouvrir(pid)).sousTitres.single.texte, 'Bonjour');
      await depot.enregistrerSousTitres(pid, [
        SousTitre(
            id: 'a',
            debutMs: 1200,
            finMs: 4300,
            texte: 'Bonjour',
            clipAudio: c),
      ]);
      final s = (await depot.ouvrir(pid)).sousTitres.single;
      expect((s.debutMs, s.finMs), (1200, 4300));
      await depot.enregistrerSousTitres(pid, []);
      expect((await depot.ouvrir(pid)).sousTitres, isEmpty);
    });

    test('annuler une suppression remet le sous-titre et son audio', () async {
      final c = await _dicter(depot, pid, 'clip1', 1);
      final a = SousTitre(
          id: 'a', debutMs: 0, finMs: 2000, texte: 'Salut', clipAudio: c);
      await depot.enregistrerSousTitres(pid, [a]);
      await depot.enregistrerSousTitres(pid, []);
      await depot.enregistrerSousTitres(pid, [a]);
      final s = (await depot.ouvrir(pid)).sousTitres.single;
      expect(s.texte, 'Salut');
      expect((await depot.chargerClips(pid))[s.clipAudio], _audio(1));
    });

    test('redictée : nouveau clip, mêmes temps, nouveau texte', () async {
      final c1 = await _dicter(depot, pid, 'clip1', 1);
      await depot.enregistrerSousTitres(pid, [
        SousTitre(
            id: 'a', debutMs: 500, finMs: 3500, texte: 'Avant', clipAudio: c1),
      ]);
      final c2 = await _dicter(depot, pid, 'clip2', 2);
      await depot.enregistrerSousTitres(pid, [
        SousTitre(
            id: 'a', debutMs: 500, finMs: 3500, texte: 'Après', clipAudio: c2),
      ]);
      final s = (await depot.ouvrir(pid)).sousTitres.single;
      expect((s.debutMs, s.finMs, s.texte), (500, 3500, 'Après'));
      final clips = await depot.chargerClips(pid);
      expect(clips, hasLength(1));
      expect(clips[s.clipAudio], _audio(2));
    });

    test('position de reprise mémorisée', () async {
      await depot.enregistrerPosition(pid, 123456);
      expect((await depot.ouvrir(pid)).positionMs, 123456);
    });

    test('marquer exporté', () async {
      await depot.marquerExporte(pid);
      expect((await depot.lister()).single.exporte, isTrue);
    });
  });
}

void main() {
  _contrat('mémoire', () async => DepotProjetsMemoire());

  final ouverts = <Stockage>[];
  final racines = <Directory>[];
  _contrat(
    'stockage',
    () async {
      final racine = await Directory.systemTemp.createTemp('sauvegarde_');
      racines.add(racine);
      final s = await Stockage.ouvrir(racine);
      ouverts.add(s);
      return DepotProjetsStockage(s, existeVideo: (_) async => true);
    },
    nettoyer: () async {
      for (final s in ouverts) {
        await s.fermer();
      }
      ouverts.clear();
      for (final r in racines) {
        await r.delete(recursive: true);
      }
      racines.clear();
    },
  );

  group('Relance de l\'application (nouveau dépôt, même dossier)', () {
    test('tout est retrouvé, clips compris', () async {
      final racine = await Directory.systemTemp.createTemp('relance_');
      addTearDown(() => racine.delete(recursive: true));

      var stockage = await Stockage.ouvrir(racine);
      var depot = DepotProjetsStockage(stockage, existeVideo: (_) async => true);
      final pid = (await depot.creer(
        const NouveauProjet(nom: 'P', langueSource: 'fr', video: _video),
      )).id;
      final c = await _dicter(depot, pid, 'clip1', 5);
      await depot.enregistrerSousTitres(pid, [
        SousTitre(
            id: 'a', debutMs: 1000, finMs: 3000, texte: 'Un', clipAudio: c),
      ]);
      final c2 = await _dicter(depot, pid, 'clip2', 6);
      await depot.enregistrerSousTitres(pid, [
        SousTitre(
            id: 'a', debutMs: 1000, finMs: 3000, texte: 'Un', clipAudio: c),
        // Transcription échouée : texte vide, clip gardé.
        SousTitre(
            id: 'b', debutMs: 3500, finMs: 6000, texte: '', clipAudio: c2),
      ]);
      await depot.enregistrerPosition(pid, 4200);
      await stockage.fermer(); // « fermeture » de l'application

      stockage = await Stockage.ouvrir(racine);
      addTearDown(stockage.fermer);
      depot = DepotProjetsStockage(stockage, existeVideo: (_) async => true);
      final rapport = await depot.recuperer();
      expect(rapport.rienAVoir, isTrue, reason: 'ni orphelin ni manquant');
      final ouvert = await depot.ouvrir(pid);
      expect([for (final s in ouvert.sousTitres) (s.id, s.texte)],
          [('a', 'Un'), ('b', '')]);
      expect(ouvert.positionMs, 4200);
      final clips = await depot.chargerClips(pid);
      expect(clips.values.toSet(), {_audio(5), _audio(6)});
    });

    test('dictée mise à l\'abri mais jamais posée : retrouvée à la reprise',
        () async {
      final racine = await Directory.systemTemp.createTemp('relance_');
      addTearDown(() => racine.delete(recursive: true));
      var stockage = await Stockage.ouvrir(racine);
      var depot = DepotProjetsStockage(stockage);
      final pid = (await depot.creer(
        const NouveauProjet(nom: 'P', langueSource: 'fr'),
      )).id;
      await _dicter(depot, pid, 'perdue', 9);
      await stockage.fermer();
      stockage = await Stockage.ouvrir(racine);
      addTearDown(stockage.fermer);
      depot = DepotProjetsStockage(stockage);
      expect((await depot.recuperer()).dicteesEnAttente, 1);
    });
  });
}
