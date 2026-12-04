import 'dart:io';
import 'dart:typed_data';

import 'package:stockage/stockage.dart';
import 'package:test/test.dart';

Uint8List octets(int n, [int graine = 7]) =>
    Uint8List.fromList(List.generate(n, (i) => (i * graine) & 0xff));

void main() {
  late Directory racine;
  late Stockage s;

  setUp(() async {
    racine = await Directory.systemTemp.createTemp('stockage_test_');
    s = await Stockage.ouvrir(racine);
  });
  tearDown(() async {
    await s.fermer();
    await racine.delete(recursive: true);
  });

  Future<Projet> creer() => s.creerProjet(
        nom: 'Film',
        langueSource: 'fr',
        langueCible: 'en',
        cheminVideo: '/storage/emulated/0/Movies/film.mp4',
      );

  test('la base est en mode WAL et au schéma 1', () async {
    expect(File('${racine.path}/dictasub.db').existsSync(), isTrue);
    expect(await s.versionBase(), 1);
    await s.creerProjet(nom: 'x', langueSource: 'fr');
    expect(File('${racine.path}/dictasub.db-wal').existsSync(), isTrue);
  });

  test('projet : champs, vidéo référencée mais non copiée, reprise', () async {
    final p = await creer();
    expect(p.cheminVideo, '/storage/emulated/0/Movies/film.mp4');
    await s.enregistrerPosition(p.id, 3723000);
    expect((await s.projet(p.id))!.positionReprisMs, 3723000);
    await s.modifierProjet(p.id, nom: 'Film 2', langueCible: '');
    final q = (await s.projet(p.id))!;
    expect(q.nom, 'Film 2');
    expect(q.langueCible, isNull);
    expect(q.cheminVideo, isNotNull);
    final fichiers = s.dossierProjet(p.id).listSync(recursive: true);
    expect(fichiers.whereType<File>(), isEmpty);
  });

  test('sous-titre avec clip : clip sur le disque, temps conservés', () async {
    final p = await creer();
    final st = await s.ajouterSousTitre(
      p.id,
      const SousTitre(id: 'a1', debutMs: 1000, finMs: 4200, texte: 'Bonjour'),
      clip: octets(5000),
    );
    expect(st.clipAudio, startsWith('clips/a1_'));
    expect(s.fichierClip(p.id, st.clipAudio!).readAsBytesSync(), octets(5000));
    expect(await s.sousTitres(p.id), [st]);
    await s.modifierTexte('a1', 'Bonsoir');
    final apres = (await s.sousTitre('a1'))!;
    expect(apres.texte, 'Bonsoir');
    expect((apres.debutMs, apres.finMs), (1000, 4200));
  });

  test('redicter garde les temps, remplace le clip, supprime l\'ancien',
      () async {
    final p = await creer();
    final st = await s.ajouterSousTitre(
      p.id,
      const SousTitre(id: 'a1', debutMs: 10, finMs: 20, texte: 'v1'),
      clip: octets(100),
    );
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final r = await s.redicter('a1', clip: octets(200), texte: 'v2');
    expect((r.debutMs, r.finMs, r.texte), (10, 20, 'v2'));
    expect(r.clipAudio, isNot(st.clipAudio));
    expect(s.fichierClip(p.id, st.clipAudio!).existsSync(), isFalse);
    expect(s.fichierClip(p.id, r.clipAudio!).lengthSync(), 200);
  });

  test('tri par début et suppression', () async {
    final p = await creer();
    for (final (id, d) in [('c', 300), ('a', 100), ('b', 200)]) {
      await s.ajouterSousTitre(
          p.id, SousTitre(id: id, debutMs: d, finMs: d + 50, texte: id));
    }
    expect((await s.sousTitres(p.id)).map((e) => e.id), ['a', 'b', 'c']);
    await s.supprimerSousTitre('b');
    expect((await s.sousTitres(p.id)).map((e) => e.id), ['a', 'c']);
  });

  test('bornes invalides refusées', () async {
    final p = await creer();
    await s.ajouterSousTitre(
        p.id, const SousTitre(id: 'a', debutMs: 0, finMs: 10, texte: ''));
    expect(() => s.modifierTemps('a', finMs: -5), throwsArgumentError);
    expect(() => s.modifierTemps('a', debutMs: 99), throwsArgumentError);
  });

  test('identifiants et chemins dangereux refusés', () async {
    final p = await creer();
    expect(
        () => s.ajouterSousTitre(
            p.id, const SousTitre(id: '../x', debutMs: 0, finMs: 1, texte: ''),
            clip: octets(3)),
        throwsArgumentError);
    expect(() => s.fichierClip(p.id, '../../dictasub.db'), throwsArgumentError);
  });

  test('si la base refuse, le clip écrit est retiré', () async {
    final p = await creer();
    await s.ajouterSousTitre(
        p.id, const SousTitre(id: 'a', debutMs: 0, finMs: 1, texte: ''));
    await expectLater(
        s.ajouterSousTitre(p.id,
            const SousTitre(id: 'a', debutMs: 0, finMs: 1, texte: 'doublon'),
            clip: octets(10)),
        throwsA(anything));
    final clips = Directory('${s.dossierProjet(p.id).path}/clips');
    expect(clips.existsSync() ? clips.listSync() : [], isEmpty);
  });

  test('brouillon : validation transactionnelle', () async {
    final p = await creer();
    final b = await s.creerBrouillon(p.id,
        clip: octets(300), debutMs: 500, finMs: 2500);
    expect((await s.brouillons()).single.id, b.id);
    final st = await s.validerBrouillon(b.id, texte: 'Salut');
    expect((st.debutMs, st.finMs, st.clipAudio), (500, 2500, b.clipAudio));
    expect(await s.brouillons(), isEmpty);
    expect(await s.sousTitre(b.id), isNotNull);
  });

  test('brouillon sans bornes : bornes à donner à la validation', () async {
    final p = await creer();
    final b = await s.creerBrouillon(p.id, clip: octets(10));
    await expectLater(s.validerBrouillon(b.id, texte: 't'), throwsStateError);
    final st = await s.validerBrouillon(b.id, texte: 't', debutMs: 1, finMs: 2);
    expect(st.finMs, 2);
  });

  test('copie d\'un clip depuis un fichier source', () async {
    final p = await creer();
    final src = File('${racine.path}/source.wav')
      ..writeAsBytesSync(octets(200000, 3));
    final st = await s.ajouterSousTitre(
        p.id, const SousTitre(id: 'z', debutMs: 0, finMs: 1, texte: 'z'),
        clipSource: src);
    expect(s.fichierClip(p.id, st.clipAudio!).readAsBytesSync(),
        octets(200000, 3));
  });

  test('suppression d\'un projet : base et clips, pas la vidéo', () async {
    final video = File('${racine.path}/video.mp4')..writeAsBytesSync([1, 2]);
    final p = await s.creerProjet(
        nom: 'v', langueSource: 'fr', cheminVideo: video.path);
    await s.ajouterSousTitre(
        p.id, const SousTitre(id: 'a', debutMs: 0, finMs: 1, texte: ''),
        clip: octets(5));
    await s.supprimerProjet(p.id);
    expect(await s.projets(), isEmpty);
    expect(await s.sousTitre('a'), isNull);
    expect(s.dossierProjet(p.id).existsSync(), isFalse);
    expect(video.existsSync(), isTrue);
  });

  group('reprise', () {
    Future<void> rouvrir() async {
      await s.fermer();
      s = await Stockage.ouvrir(racine);
    }

    test('supprime les .tmp, signale les orphelins sans les effacer', () async {
      final p = await creer();
      final clips = Directory('${s.dossierProjet(p.id).path}/clips')
        ..createSync(recursive: true);
      File('${clips.path}/partiel.wav.tmp').writeAsBytesSync(octets(10));
      File('${clips.path}/orphelin.wav').writeAsBytesSync(octets(10));
      await rouvrir();
      final r = s.rapportReprise;
      expect(r.temporairesSupprimes, hasLength(1));
      expect(File('${clips.path}/partiel.wav.tmp').existsSync(), isFalse);
      expect(r.clipsOrphelins.single.clipAudio, 'clips/orphelin.wav');
      expect(File('${clips.path}/orphelin.wav').existsSync(), isTrue);
      expect(r.integriteOk, isTrue);

      final adoptes = await s.adopterOrphelins();
      expect(adoptes, hasLength(1));
      expect(s.rapportReprise.clipsOrphelins, isEmpty);
      expect(s.rapportReprise.brouillons, hasLength(1));
    });

    test('brouillons retrouvés après réouverture', () async {
      final p = await creer();
      final b = await s.creerBrouillon(p.id,
          clip: octets(10), debutMs: 1, finMs: 2, texte: 'partiel');
      await rouvrir();
      expect(s.rapportReprise.brouillons.single.id, b.id);
      expect(s.rapportReprise.brouillons.single.texte, 'partiel');
    });

    test('clip manquant et dossier sans projet signalés', () async {
      final p = await creer();
      final st = await s.ajouterSousTitre(
          p.id, const SousTitre(id: 'a', debutMs: 0, finMs: 1, texte: ''),
          clip: octets(10));
      s.fichierClip(p.id, st.clipAudio!).deleteSync();
      Directory('${racine.path}/projets/fantome/clips')
          .createSync(recursive: true);
      await rouvrir();
      expect(s.rapportReprise.clipsManquants, ['a']);
      expect(s.rapportReprise.dossiersSansProjet, ['fantome']);
    });

    test('base propre : rapport propre', () async {
      final p = await creer();
      await s.ajouterSousTitre(
          p.id, const SousTitre(id: 'a', debutMs: 0, finMs: 1, texte: ''),
          clip: octets(10));
      await rouvrir();
      expect(s.rapportReprise.propre, isTrue);
      expect(await s.verifierCoherence(), isTrue);
    });
  });

  group('schéma et migrations', () {
    test('aucune colonne ne peut contenir une clé d\'API', () async {
      final noms = await s.nomsDeColonnes();
      expect(noms, isNotEmpty);
      final interdit = RegExp(r'api|cle|key|token|secret|password|mot_de',
          caseSensitive: false);
      expect(noms.where(interdit.hasMatch), isEmpty);
    });

    test('migration 1 -> 2 : données conservées, version mise à jour',
        () async {
      final p = await creer();
      await s.ajouterSousTitre(
          p.id, const SousTitre(id: 'a', debutMs: 5, finMs: 9, texte: 'avant'));
      await s.fermer();

      var appelee = 0;
      s = await Stockage.ouvrir(racine, versionCible: 2, etapes: [
        (m, base) async {
          appelee++;
          await base
              .customStatement('ALTER TABLE projets ADD COLUMN note TEXT');
        },
      ]);
      expect(appelee, 1);
      expect(await s.versionBase(), 2);
      expect(await s.nomsDeColonnes(), contains('note'));
      expect((await s.sousTitre('a'))!.texte, 'avant');
      expect(s.rapportReprise.integriteOk, isTrue);
    });

    test('migration sans étape définie : refusée, base intacte', () async {
      final p = await creer();
      await s.fermer();
      await expectLater(Stockage.ouvrir(racine, versionCible: 2, etapes: []),
          throwsA(isA<StateError>()));
      s = await Stockage.ouvrir(racine);
      expect(await s.versionBase(), 1);
      expect(await s.projet(p.id), isNotNull);
    });

    test('base plus récente que l\'application : refusée', () async {
      await s.fermer();
      s = await Stockage.ouvrir(racine, versionCible: 2, etapes: [
        (m, base) async {},
      ]);
      await s.fermer();
      await expectLater(Stockage.ouvrir(racine), throwsA(isA<StateError>()));
      s = await Stockage.ouvrir(racine, versionCible: 2, etapes: []);
      expect(await s.versionBase(), 2);
    });
  });
}
