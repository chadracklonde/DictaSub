import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dictasub/onde/accumulateur_cretes.dart';
import 'package:dictasub/onde/calage.dart';
import 'package:dictasub/onde/ecrivain_pics.dart';
import 'package:dictasub/onde/extracteur_android.dart';
import 'package:dictasub/onde/extracteur_ffmpeg.dart';
import 'package:dictasub/onde/extracteur_pics.dart';
import 'package:dictasub/onde/extraction_onde.dart';
import 'package:dictasub/onde/format_pics.dart';
import 'package:dictasub/onde/source_onde_fichier.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide_audio.dart';

/// Extracteur factice : crête 16384 (-6 dB) sur les fenêtres de [parlees],
/// 0 ailleurs ; peut s'arrêter en erreur après [pannesApres] fenêtres.
class ExtracteurFactice implements ExtracteurPics {
  ExtracteurFactice(this.total, {this.pannesApres, this.pause = Duration.zero});
  final int total;
  final int? pannesApres;
  final Duration pause;
  int? derniereReprise;

  @override
  bool get fonctionneDansIsolate => true;

  @override
  Stream<Uint16List> extraire({
    required String source,
    required int fenetreMs,
    required int depuisFenetre,
    required int dureeMs,
  }) async* {
    derniereReprise = depuisFenetre;
    for (var debut = depuisFenetre; debut < total; debut += 100) {
      if (pannesApres != null && debut >= pannesApres!) throw StateError('panne');
      if (pause > Duration.zero) await Future<void>.delayed(pause);
      final n = (debut + 100 > total ? total : debut + 100) - debut;
      yield Uint16List.fromList(List.generate(n, (i) => (debut + i) % 2 == 0 ? 16384 : 0));
    }
  }
}

void main() {
  late Directory dossier;
  setUp(() => dossier = Directory.systemTemp.createTempSync('onde_test'));
  tearDown(() => dossier.deleteSync(recursive: true));
  String chemin() => '${dossier.path}/video.pics';

  group('format', () {
    test('en-tête : aller-retour et rejet des octets inconnus', () {
      final e = EntetePics.neuf(dureeMs: 3600000, tailleOctets: 5000000000)
          .avec(nombrePrets: 1234);
      final d = EntetePics.decoder(e.encoder())!;
      expect(d.tailleOctets, 5000000000);
      expect(d.nombreTotal, 180000);
      expect(d.nombrePrets, 1234);
      expect(d.complet, isFalse);
      expect(d.memeContenuQue(e), isTrue);
      expect(EntetePics.decoder(Uint8List(40)), isNull);
      expect(EntetePics.decoder(Uint8List(5)), isNull);
    });

    test('quantification en dB : silence 0, pleine échelle 255, croissante', () {
      expect(quantifierCrete(0), 0);
      expect(quantifierCrete(1), 0);
      expect(quantifierCrete(32768), 255);
      var avant = 0;
      for (var c = 1; c <= 32768; c *= 2) {
        final q = quantifierCrete(c);
        expect(q, greaterThanOrEqualTo(avant));
        avant = q;
      }
      // -10 dB (voix forte) bien au-dessus du seuil de silence 0,1.
      expect(picEnDecimal(quantifierCrete(10362)), closeTo(0.8, 0.01));
    });
  });

  test('paquet Android : uint16 petit-boutiste décodé (côté Dart seulement)', () {
    final p = ExtracteurAndroid.decoderPaquet(Uint8List.fromList([0, 128, 1, 0, 255, 255]));
    expect(p, [32768, 1, 65535]);
  });

  group('accumulateur', () {
    test('découpage en morceaux quelconques = un seul morceau', () {
      final pcm = Int16List.fromList(List.generate(1000, (i) => (i * 37 % 2001) - 1000));
      final octets = pcm.buffer.asUint8List();
      final ref = AccumulateurCretes(frequence: 8000, fenetreMs: 20);
      final attendu = [...ref.ajouter(octets), ...ref.terminer()];
      expect(attendu.length, 7); // 1000 échantillons / 160, dernier partiel
      for (final taille in [1, 3, 7, 161, 999]) {
        final acc = AccumulateurCretes(frequence: 8000, fenetreMs: 20);
        final sortie = <int>[];
        for (var i = 0; i < octets.length; i += taille) {
          sortie.addAll(acc.ajouter(
            Uint8List.sublistView(octets, i, i + taille > octets.length ? octets.length : i + taille),
          ));
        }
        sortie.addAll(acc.terminer());
        expect(sortie, attendu, reason: 'morceaux de $taille octets');
      }
    });
  });

  group('écrivain', () {
    EntetePics attendu({int taille = 1000, int duree = 10000}) =>
        EntetePics.neuf(dureeMs: duree, tailleOctets: taille);

    test('le fichier final n\'existe qu\'après le renommage, complété de silence', () {
      final e = EcrivainPics.ouvrir(cheminFinal: chemin(), attendu: attendu());
      e.ajouter(Uint8List.fromList(List.filled(100, 7)));
      e.pointDeControle();
      expect(File(chemin()).existsSync(), isFalse);
      expect(File(cheminPartiel(chemin())).existsSync(), isTrue);
      e.terminer();
      expect(File(cheminPartiel(chemin())).existsSync(), isFalse);
      final f = File(chemin()).readAsBytesSync();
      expect(f.length, tailleEntetePics + 500);
      expect(EntetePics.decoder(f)!.complet, isTrue);
      expect(f[tailleEntetePics + 99], 7);
      expect(f[tailleEntetePics + 100], 0);
      // Rouvert : déjà complet.
      expect(EcrivainPics.ouvrir(cheminFinal: chemin(), attendu: attendu()).dejaComplet, isTrue);
    });

    test('reprise : seules les fenêtres du dernier point de contrôle comptent', () {
      final e = EcrivainPics.ouvrir(
        cheminFinal: chemin(),
        attendu: attendu(),
        pointDeControleFenetres: 50,
      );
      e.ajouter(Uint8List.fromList(List.filled(50, 1))); // point de contrôle à 50
      e.ajouter(Uint8List.fromList(List.filled(10, 1))); // pas encore contrôlé
      // Coupure brutale simulée : on n'appelle ni fermer() ni terminer().
      final r = EcrivainPics.ouvrir(cheminFinal: chemin(), attendu: attendu());
      expect(r.nombrePrets, 50);
      r.ajouter(Uint8List.fromList(List.filled(450, 2)));
      r.terminer();
      expect(File(chemin()).lengthSync(), tailleEntetePics + 500);
    });

    test('cache périmé si la taille ou la durée de la vidéo change', () {
      final e = EcrivainPics.ouvrir(cheminFinal: chemin(), attendu: attendu());
      e.terminer();
      expect(EcrivainPics.ouvrir(cheminFinal: chemin(), attendu: attendu(taille: 999)).dejaComplet, isFalse);
      expect(File(chemin()).existsSync(), isFalse);
      // Partiel d'une autre vidéo : repart de zéro.
      final p = EcrivainPics.ouvrir(cheminFinal: chemin(), attendu: attendu(taille: 999));
      p.ajouter(Uint8List(60));
      p.fermer();
      final autre = EcrivainPics.ouvrir(cheminFinal: chemin(), attendu: attendu(duree: 20000));
      expect(autre.nombrePrets, 0);
    });

    test('fichier final corrompu : refait', () {
      File(chemin()).writeAsBytesSync([1, 2, 3]);
      final e = EcrivainPics.ouvrir(cheminFinal: chemin(), attendu: attendu());
      expect(e.dejaComplet, isFalse);
    });
  });

  group('SourceOndeFichier', () {
    test('onde plate sans fichier ; partielle : plate au-delà des pics prêts', () async {
      final src = SourceOndeFichier(chemin());
      expect(await src.pics(debutMs: 0, finMs: 1000, nombre: 5), List.filled(5, 0.0));
      expect((await src.etat()).complet, isFalse);

      final e = EcrivainPics.ouvrir(cheminFinal: chemin(), attendu: attendu10s());
      e.ajouter(Uint8List.fromList(List.filled(100, 255))); // 2 s prêtes
      e.pointDeControle();
      final p = await src.pics(debutMs: 1000, finMs: 3000, nombre: 4);
      expect(p, [1.0, 1.0, 0.0, 0.0]);
      expect((await src.etat()).pretJusqueMs, 2000);
      e.terminer();
      final apres = await src.etat();
      expect(apres.complet, isTrue);
      expect(apres.pretJusqueMs, 10000);
      // Hors de la durée : zéros ; fenêtre vide refusée.
      expect(await src.pics(debutMs: 9000, finMs: 12000, nombre: 3), [0.0, 0.0, 0.0]);
      expect(await src.pics(debutMs: -1000, finMs: 1000, nombre: 2), [0.0, 1.0]);
      expect(() => src.pics(debutMs: 5, finMs: 5, nombre: 1), throwsArgumentError);
    });

    test('intervalle plus fin qu\'une fenêtre : prend la fenêtre qui le contient', () async {
      final e = EcrivainPics.ouvrir(cheminFinal: chemin(), attendu: attendu10s());
      e.ajouter(Uint8List.fromList([0, 0, 200, 0, 0]));
      e.terminer();
      final p = await SourceOndeFichier(chemin()).pics(debutMs: 40, finMs: 60, nombre: 4);
      expect(p.where((v) => v > 0).length, 4); // 5 ms chacun, tous dans la fenêtre 2
    });
  });

  group('extraction', () {
    test('de bout en bout dans un isolate, avec progression', () async {
      final x = ExtractionOnde.lancer(
        source: 'x',
        cheminPics: chemin(),
        tailleOctets: 1,
        dureeMs: 10000,
        extracteur: ExtracteurFactice(500),
      );
      final vus = <int>[];
      x.progression.listen(vus.add);
      expect(await x.terminee, ResultatExtraction.termine);
      expect(vus, isNotEmpty);
      expect(vus.last, 10000);
      final p = await SourceOndeFichier(chemin()).pics(debutMs: 0, finMs: 40, nombre: 2);
      expect(p[0], greaterThan(0.8)); // fenêtre 0 : -6 dB
      expect(p[1], 0.0);
    });

    test('panne puis reprise : repart du dernier point de contrôle', () async {
      final panne = ExtracteurFactice(500, pannesApres: 300);
      await expectLater(
        extraireVersFichier(
          source: 'x',
          cheminPics: chemin(),
          tailleOctets: 1,
          dureeMs: 10000,
          extracteur: panne,
        ),
        throwsStateError,
      );
      expect(File(chemin()).existsSync(), isFalse);
      final reprise = ExtracteurFactice(500);
      final r = await extraireVersFichier(
        source: 'x',
        cheminPics: chemin(),
        tailleOctets: 1,
        dureeMs: 10000,
        extracteur: reprise,
      );
      expect(r, ResultatExtraction.termine);
      expect(reprise.derniereReprise, 300);
      expect(File(chemin()).lengthSync(), tailleEntetePics + 500);
    });

    test('annulation : le partiel est gardé, puis reprise', () async {
      final x = ExtractionOnde.lancer(
        source: 'x',
        cheminPics: chemin(),
        tailleOctets: 1,
        dureeMs: 100000,
        extracteur: ExtracteurFactice(5000, pause: const Duration(milliseconds: 20)),
      );
      await Future<void>.delayed(const Duration(milliseconds: 400));
      x.annuler();
      expect(await x.terminee, ResultatExtraction.annule);
      expect(File(chemin()).existsSync(), isFalse);
      expect(File(cheminPartiel(chemin())).existsSync(), isTrue);
      final reprise = ExtracteurFactice(5000);
      await extraireVersFichier(
        source: 'x',
        cheminPics: chemin(),
        tailleOctets: 1,
        dureeMs: 100000,
        extracteur: reprise,
      );
      expect(reprise.derniereReprise, greaterThan(0));
      expect(File(chemin()).existsSync(), isTrue);
    });
  });

  group('justesse sur audio connu (bornes à 0,1 s)', () {
    /// Silences attendus entre les tonalités de [tonalitesEssai].
    const centres = [3250, 6600, 9500];

    Future<void> verifier(SourceOndeFichier src) async {
      const pas = fenetrePicsMsDefaut;
      final pics = await src.pics(
        debutMs: 0,
        finMs: dureeEssaiMs,
        nombre: dureeEssaiMs ~/ pas,
      );
      final silences = reperer(pics: pics, debutFenetreMs: 0, pasMs: pas);
      // Début, 3 intervalles, fin.
      expect(silences.length, 5, reason: '$silences');
      final trouves = silences.sublist(1, 4);
      const bornes = [(3000, 3500), (6100, 7100), (9000, 10000)];
      for (var i = 0; i < 3; i++) {
        expect((trouves[i].debutMs - bornes[i].$1).abs(), lessThanOrEqualTo(100));
        expect((trouves[i].finMs - bornes[i].$2).abs(), lessThanOrEqualTo(100));
      }
      // Calage d'une borne approximative sur le silence le plus proche.
      for (var i = 0; i < 3; i++) {
        final c = proposerCalage(
          pics: pics,
          debutFenetreMs: 0,
          pasMs: pas,
          bordMs: centres[i] + 600,
          rayonMs: 1500,
        );
        expect(c, isNotNull);
        expect((c!.positionMs - centres[i]).abs(), lessThanOrEqualTo(100));
      }
    }

    test('chaîne en mémoire : PCM → crêtes → fichier → source → calage', () async {
      final pcm = pcmSynthetique(dureeMs: dureeEssaiMs, tonalitesMs: tonalitesEssai);
      final acc = AccumulateurCretes(frequence: 8000, fenetreMs: 20);
      final cretes = [...acc.ajouter(pcm.buffer.asUint8List()), ...acc.terminer()];
      final e = EcrivainPics.ouvrir(
        cheminFinal: chemin(),
        attendu: EntetePics.neuf(dureeMs: dureeEssaiMs, tailleOctets: 1),
      );
      e.ajouter(Uint8List.fromList(cretes.map(quantifierCrete).toList()));
      e.terminer();
      await verifier(SourceOndeFichier(chemin()));
    });

    test('chaîne réelle : WAV → ffmpeg → isolate → fichier → calage', () async {
      final wav = '${dossier.path}/essai.wav';
      ecrireWav(wav, pcmSynthetique(dureeMs: dureeEssaiMs, tonalitesMs: tonalitesEssai));
      final x = ExtractionOnde.lancer(
        source: wav,
        cheminPics: chemin(),
        tailleOctets: File(wav).lengthSync(),
        dureeMs: dureeEssaiMs,
        extracteur: const ExtracteurFfmpeg(),
      );
      expect(await x.terminee, ResultatExtraction.termine);
      await verifier(SourceOndeFichier(chemin()));
    }, skip: ffmpegDisponible() ? false : 'ffmpeg absent');

    test('reprise avec ffmpeg : démarrer à mi-parcours donne les mêmes pics', () async {
      final wav = '${dossier.path}/essai.wav';
      ecrireWav(wav, pcmSynthetique(dureeMs: dureeEssaiMs, tonalitesMs: tonalitesEssai));
      final a = await const ExtracteurFfmpeg()
          .extraire(source: wav, fenetreMs: 20, depuisFenetre: 0, dureeMs: dureeEssaiMs)
          .expand((c) => c)
          .toList();
      final b = await const ExtracteurFfmpeg()
          .extraire(source: wav, fenetreMs: 20, depuisFenetre: 300, dureeMs: dureeEssaiMs)
          .expand((c) => c)
          .toList();
      expect(b.length, a.length - 300);
      var ecart = 0;
      for (var i = 0; i < b.length; i++) {
        if ((quantifierCrete(a[i + 300]) - quantifierCrete(b[i])).abs() > 3) ecart++;
      }
      expect(ecart, 0);
    }, skip: ffmpegDisponible() ? false : 'ffmpeg absent');

    test('ffmpeg en erreur (fichier absent) : l\'erreur remonte', () async {
      expect(
        extraireVersFichier(
          source: '${dossier.path}/inexistant.mp4',
          cheminPics: chemin(),
          tailleOctets: 1,
          dureeMs: 1000,
          extracteur: const ExtracteurFfmpeg(),
        ),
        throwsA(isA<ProcessException>()),
      );
    }, skip: ffmpegDisponible() ? false : 'ffmpeg absent');
  });
}

EntetePics attendu10s() => EntetePics.neuf(dureeMs: 10000, tailleOctets: 1);
