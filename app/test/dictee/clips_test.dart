import 'dart:io';

import 'package:dictasub/dictee/clips.dart';
import 'package:dictasub/dictee/wav.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aides.dart';

void main() {
  late Directory tmp;
  late DossierClips dossier;
  var compteur = 0;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('dictasub_clips');
    dossier = DossierClips(
      Directory('${tmp.path}/projet/clips'),
      genererId: () => 'clip${++compteur}',
    );
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  List<String> noms() =>
      Directory('${tmp.path}/projet/clips')
          .listSync()
          .map((e) => e.uri.pathSegments.last)
          .toList()
        ..sort();

  final signal = genererSignal([
    const Passage.silence(1),
    const Passage.voix(1),
    const Passage.silence(1),
  ]);

  test('pendant l\'écriture, seul un fichier .partiel existe', () async {
    final clip = await dossier.ouvrir();
    await clip.ecrire(enOctets(signal));
    expect(noms().single, endsWith('.brut.wav.partiel'));
    final pret = await clip.terminer();
    expect(noms(), isNot(contains(endsWith('.partiel'))));
    expect(File(pret.cheminOriginal).existsSync(), isTrue);
  });

  test('clip terminé : original intact, clip nettoyé plus court', () async {
    final clip = await dossier.ouvrir();
    await clip.ecrire(enOctets(signal));
    final pret = await clip.terminer();
    expect(pret.cheminNettoye, isNotNull);
    expect(pret.cheminUtile, pret.cheminNettoye);
    expect(pret.voixDetectee, isTrue);
    expect(pret.dureeOriginale, const Duration(seconds: 3));
    expect(pret.duree!, lessThan(const Duration(milliseconds: 2000)));
    expect(pret.duree!, greaterThan(const Duration(milliseconds: 1500)));
    final original = await lireWav(File(pret.cheminOriginal));
    expect(original.echantillons, signal);
    final nettoye = await lireWav(File(pret.cheminNettoye!));
    expect(nettoye.duree, pret.duree);
  });

  test('clip silencieux : voix non détectée, original conservé', () async {
    final clip = await dossier.ouvrir();
    await clip.ecrire(enOctets(genererSignal([const Passage.silence(2)])));
    final pret = await clip.terminer();
    expect(pret.voixDetectee, isFalse);
    expect(File(pret.cheminOriginal).existsSync(), isTrue);
    expect((await lireWav(File(pret.cheminUtile))).duree, pret.dureeOriginale);
  });

  test('clip écarté : aucun fichier laissé', () async {
    final clip = await dossier.ouvrir();
    await clip.ecrire(enOctets(signal));
    await clip.ecarter();
    expect(noms(), isEmpty);
  });

  test('fermeture forcée : le clip partiel est récupéré, jamais corrompu', () async {
    final clip = await dossier.ouvrir();
    // 2,5 s écrites, puis on « tue » l'appli : pas de terminer().
    await clip.ecrire(enOctets(signal.sublist(0, 40000)));
    // Un reste de nettoyage interrompu traîne aussi.
    File(
      '${tmp.path}/projet/clips/${noms().first.replaceFirst('.brut.wav.partiel', '.wav.partiel')}',
    ).writeAsBytesSync([1, 2, 3]);

    final recuperes = await dossier.recuperer();
    expect(recuperes, hasLength(1));
    final r = recuperes.single;
    expect(r.recupere, isTrue);
    expect(r.dureeOriginale, const Duration(milliseconds: 2500));
    expect(
      (await lireWav(File(r.cheminOriginal))).echantillons,
      signal.sublist(0, 40000),
    );
    expect(noms(), isNot(contains(endsWith('.partiel'))));
    // Un second passage ne re-signale rien.
    expect(await dossier.recuperer(), isEmpty);
  });

  test('partiel sans audio : supprimé, rien de présenté', () async {
    await dossier.ouvrir();
    expect(await dossier.recuperer(), isEmpty);
    expect(noms(), isEmpty);
  });

  test('crash entre le renommage et le nettoyage : nettoyage refait', () async {
    final clip = await dossier.ouvrir();
    await clip.ecrire(enOctets(signal));
    final pret = await clip.terminer();
    File(pret.cheminNettoye!).deleteSync();
    final recuperes = await dossier.recuperer();
    expect(recuperes.single.cheminNettoye, isNotNull);
  });

  test('nettoyage en échec : l\'original reste utilisable', () async {
    final clip = await dossier.ouvrir();
    await clip.ecrire(enOctets(signal));
    final pret = await clip.terminer();
    // Rend le chemin du nettoyé impossible à écrire (un dossier le bloque).
    File(pret.cheminNettoye!).deleteSync();
    Directory(pret.cheminNettoye!).createSync();
    final refait = await dossier.nettoyer(pret.id);
    expect(refait.cheminNettoye, isNull);
    expect(refait.cheminUtile, pret.cheminOriginal);
    expect((await lireWav(File(refait.cheminOriginal))).echantillons, signal);
  });
}
