import 'dart:io';
import 'dart:typed_data';

import 'package:dictasub/dictee/decoupe_silences.dart';
import 'package:dictasub/dictee/wav.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aides.dart';

void main() {
  group('WAV', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('dictasub_wav'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test('aller-retour encoder / décoder', () {
      final signal = genererSignal([const Passage.voix(0.5)]);
      final octets = encoderWav(signal);
      expect(octets.length, 44 + signal.length * 2);
      final lu = decoderWav(octets);
      expect(lu.frequence, 16000);
      expect(lu.echantillons, signal);
      expect(lu.duree, const Duration(milliseconds: 500));
    });

    test('refuse un fichier qui n\'est pas un WAV PCM mono 16 bits', () {
      expect(() => decoderWav(Uint8List(100)), throwsFormatException);
      expect(() => decoderWav(Uint8List(10)), throwsFormatException);
    });

    test('écriture au fil de l\'eau avec blocs impairs', () async {
      final signal = genererSignal([const Passage.voix(1)]);
      final octets = enOctets(signal);
      final f = File('${tmp.path}/a.wav');
      final e = await EcrivainWav.ouvrir(f, intervalleEnTete: 4000);
      // Découpe volontairement en blocs de 1001 octets (impairs).
      for (var i = 0; i < octets.length; i += 1001) {
        await e.ecrire(
          Uint8List.sublistView(
            octets,
            i,
            i + 1001 > octets.length ? octets.length : i + 1001,
          ),
        );
      }
      await e.terminer();
      expect(decoderWav(await f.readAsBytes()).echantillons, signal);
      expect(e.duree, const Duration(seconds: 1));
    });

    test('fichier interrompu : lisible puis réparable', () async {
      final signal = genererSignal([const Passage.voix(1)]);
      final octets = enOctets(signal);
      final f = File('${tmp.path}/b.wav');
      final e = await EcrivainWav.ouvrir(f, intervalleEnTete: 8000);
      await e.ecrire(Uint8List.sublistView(octets, 0, 20000));
      await e.abandonner(); // simule une fermeture forcée : pas d'en-tête final
      // En-tête périodique : au moins 16000 octets déclarés, lecture tolérante.
      expect(decoderWav(await f.readAsBytes()).echantillons.length, 10000);
      final duree = await reparerWav(f);
      expect(duree, const Duration(milliseconds: 625));
      expect(
        decoderWav(await f.readAsBytes()).echantillons,
        signal.sublist(0, 10000),
      );
    });

    test('réparation : fichier sans audio', () async {
      final f = File('${tmp.path}/c.wav');
      final e = await EcrivainWav.ouvrir(f);
      await e.abandonner();
      expect(await reparerWav(f), isNull);
    });
  });

  group('découpe des silences', () {
    const frequence = 16000;
    int ech(double s) => (s * frequence).round();

    test('coupe le silence au début et à la fin en gardant une marge', () {
      final signal = genererSignal([
        const Passage.silence(2),
        const Passage.voix(1),
        const Passage.silence(3),
      ]);
      final copie = Int16List.fromList(signal);
      final r = analyserSilences(signal, frequence);
      expect(r.voixDetectee, isTrue);
      // Marge avant 250 ms : début vers 1,75 s ; fin vers 3 s + 350 ms.
      expect(r.debut, closeTo(ech(1.75), ech(0.04)));
      expect(r.fin, closeTo(ech(3.35), ech(0.04)));
      expect(r.modifieLeClip, isTrue);
      // Fonction pure : le signal d'origine est intact.
      expect(signal, copie);
      final garde = appliquerDecoupe(signal, r);
      expect(garde.length, r.gardes);
    });

    test(
      'la marge conserve les mots à faible attaque (aucune voix perdue)',
      () {
        final signal = genererSignal([
          const Passage.silence(1),
          const Passage.voix(0.6),
          const Passage.silence(0.5),
          const Passage.voix(0.6),
          const Passage.silence(1),
        ]);
        final r = analyserSilences(signal, frequence);
        // Tout le passage parlé (1 s à 2,7 s) est dans l'intervalle gardé.
        expect(r.debut, lessThanOrEqualTo(ech(1.0)));
        expect(r.fin, greaterThanOrEqualTo(ech(2.7)));
        // Le silence interne n'est pas coupé.
        expect(r.gardes, greaterThan(ech(1.7)));
      },
    );

    test('clip entièrement parlé : rien à couper', () {
      final signal = genererSignal([const Passage.voix(2)]);
      final r = analyserSilences(signal, frequence);
      expect(r.voixDetectee, isTrue);
      expect(r.modifieLeClip, isFalse);
      expect(r.debut, 0);
      expect(r.fin, signal.length);
    });

    test('clip silencieux : aucune voix, aucune coupe', () {
      final signal = genererSignal([const Passage.silence(2)]);
      final r = analyserSilences(signal, frequence);
      expect(r.voixDetectee, isFalse);
      expect(r.modifieLeClip, isFalse);
      expect(r.gardes, signal.length);
    });

    test('un claquement très bref n\'est pas pris pour de la voix', () {
      final signal = genererSignal([
        const Passage.silence(1),
        const Passage.voix(0.03, amplitude: 0.6),
        const Passage.silence(1),
      ]);
      expect(analyserSilences(signal, frequence).voixDetectee, isFalse);
    });

    test('bruit de fond plus fort : le seuil s\'adapte', () {
      final signal = genererSignal([
        const Passage.silence(1.5, bruit: 0.04),
        const Passage.voix(1, bruit: 0.04),
        const Passage.silence(1.5, bruit: 0.04),
      ]);
      final r = analyserSilences(signal, frequence);
      expect(r.voixDetectee, isTrue);
      expect(r.seuilUtiliseDb, greaterThan(-45));
      expect(r.debut, closeTo(ech(1.25), ech(0.1)));
      expect(r.fin, closeTo(ech(2.85), ech(0.1)));
    });

    test('seuils et marges réglables', () {
      final signal = genererSignal([
        const Passage.silence(1),
        const Passage.voix(1),
        const Passage.silence(1),
      ]);
      final serre = analyserSilences(
        signal,
        frequence,
        const ParametresDecoupe(
          margeAvant: Duration(milliseconds: 50),
          margeApres: Duration(milliseconds: 50),
        ),
      );
      final large = analyserSilences(
        signal,
        frequence,
        const ParametresDecoupe(
          margeAvant: Duration(milliseconds: 500),
          margeApres: Duration(milliseconds: 500),
        ),
      );
      expect(serre.gardes, lessThan(large.gardes));
      expect(serre.debut, closeTo(ech(0.95), ech(0.04)));
      expect(large.debut, closeTo(ech(0.5), ech(0.04)));
      // Seuil très haut : la voix (RMS environ -13 dB) reste détectée,
      // un seuil impossible ne détecte plus rien.
      final sourd = analyserSilences(
        signal,
        frequence,
        const ParametresDecoupe(seuilDb: -5, seuilMaxDb: -5),
      );
      expect(sourd.voixDetectee, isFalse);
    });

    test('clip plus court qu\'une fenêtre : pas de plantage', () {
      final r = analyserSilences(Int16List(10), frequence);
      expect(r.voixDetectee, isFalse);
    });
  });
}
