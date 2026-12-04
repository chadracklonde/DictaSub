import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dictasub/transcription/fournisseur_moteur.dart';
import 'package:dictasub/transcription/moteur_scribe.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../reglages/aides_reglages.dart';

const _cle = 'cle-factice-pour-les-tests';

void main() {
  late Directory dossier;
  late String clip;

  setUp(() {
    dossier = Directory.systemTemp.createTempSync('scribe_test');
    clip = '${dossier.path}/clip.wav';
    File(clip).writeAsBytesSync(List.filled(64, 0));
  });
  tearDown(() => dossier.deleteSync(recursive: true));

  Future<MoteurScribe> moteur(http.Client client, {bool avecCle = true}) async {
    final r = creerService();
    await r.service.charger();
    if (avecCle) await r.coffre.ecrire(_cle);
    await r.service.charger();
    return MoteurScribe(reglages: r.service, client: client);
  }

  test('envoie le clip avec la clé en en-tête, le bon modèle et la langue', () async {
    http.BaseRequest? vue;
    String? corps;
    final client = MockClient.streaming((req, flux) async {
      vue = req;
      corps = utf8.decode(await flux.toBytes(), allowMalformed: true);
      return http.StreamedResponse(
        Stream.value(utf8.encode('{"text":" Bonjour à tous. "}')),
        200,
      );
    });
    final m = await moteur(client);
    final r = await m.transcrire(
      cheminAudio: clip,
      duree: const Duration(seconds: 3),
      langue: 'fr',
    );
    expect(r.texte, 'Bonjour à tous.');
    expect(r.mode, ModeTranscription.enLigne);
    expect(vue!.url.host, 'api.elevenlabs.io');
    expect(vue!.url.path, '/v1/speech-to-text');
    expect(vue!.headers['xi-api-key'], _cle);
    expect(corps, contains('scribe_v3'));
    expect(corps, contains('fra'));
  });

  test('langue inconnue : pas de langue forcée (détection automatique)', () async {
    String? corps;
    final client = MockClient.streaming((req, flux) async {
      corps = utf8.decode(await flux.toBytes(), allowMalformed: true);
      return http.StreamedResponse(Stream.value(utf8.encode('{"text":"x"}')), 200);
    });
    final m = await moteur(client);
    await m.transcrire(cheminAudio: clip, duree: Duration.zero, langue: 'ln');
    expect(corps, isNot(contains('language_code')));
  });

  test('codes de langue : fr, en, sw', () {
    expect(MoteurScribe.codeScribe('fr'), 'fra');
    expect(MoteurScribe.codeScribe('en'), 'eng');
    expect(MoteurScribe.codeScribe('sw'), 'swa');
    expect(MoteurScribe.codeScribe(null), isNull);
  });

  test('pas de clé : erreur claire, aucun envoi', () async {
    var envois = 0;
    final client = MockClient((_) async {
      envois++;
      return http.Response('{}', 200);
    });
    final m = await moteur(client, avecCle: false);
    await expectLater(
      m.transcrire(cheminAudio: clip, duree: Duration.zero),
      throwsA(isA<ErreurTranscription>()),
    );
    expect(envois, 0);
  });

  test('clé refusée (401) : message lisible, sans la clé ni la réponse', () async {
    final client = MockClient(
      (_) async => http.Response('{"detail":"invalid key $_cle"}', 401),
    );
    final m = await moteur(client);
    try {
      await m.transcrire(cheminAudio: clip, duree: Duration.zero);
      fail('devait échouer');
    } on ErreurTranscription catch (e) {
      expect(e, isNot(isA<ErreurReseauTranscription>()));
      expect(e.message, contains('clé'));
      expect(e.message, isNot(contains(_cle)));
      expect(e.message, isNot(contains('invalid key')));
    }
  });

  test('crédit épuisé, trop de demandes, panne serveur', () async {
    for (final (code, mot) in [(402, 'crédit'), (429, 'Trop de demandes'), (503, 'problème')]) {
      final m = await moteur(MockClient((_) async => http.Response('', code)));
      try {
        await m.transcrire(cheminAudio: clip, duree: Duration.zero);
        fail('devait échouer');
      } on ErreurTranscription catch (e) {
        expect(e.message, contains(mot), reason: 'code $code');
      }
    }
  });

  test('panne réseau : ErreurReseauTranscription (bascule locale possible)', () async {
    final m = await moteur(MockClient((_) async => throw const SocketException('hors ligne')));
    await expectLater(
      m.transcrire(cheminAudio: clip, duree: Duration.zero),
      throwsA(isA<ErreurReseauTranscription>()),
    );
  });

  test('délai dépassé : ErreurReseauTranscription', () async {
    final r = creerService();
    await r.coffre.ecrire(_cle);
    await r.service.charger();
    final m = MoteurScribe(
      reglages: r.service,
      client: MockClient((_) => Completer<http.Response>().future),
      delai: const Duration(milliseconds: 50),
    );
    await expectLater(
      m.transcrire(cheminAudio: clip, duree: Duration.zero),
      throwsA(isA<ErreurReseauTranscription>()),
    );
  });

  test('clip introuvable : erreur claire', () async {
    final m = await moteur(MockClient((_) async => http.Response('{}', 200)));
    await expectLater(
      m.transcrire(cheminAudio: '${dossier.path}/absent.wav', duree: Duration.zero),
      throwsA(isA<ErreurTranscription>()),
    );
  });

  test('réponse sans texte : texte vide (aucune parole reconnue)', () async {
    final m = await moteur(MockClient((_) async => http.Response('{"x":1}', 200)));
    final r = await m.transcrire(cheminAudio: clip, duree: Duration.zero);
    expect(r.texte, '');
  });
}
