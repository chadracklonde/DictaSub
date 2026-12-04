import 'package:dictasub/reglages/preferences.dart';
import 'package:dictasub/transcription/fournisseur_moteur.dart';
import 'package:flutter_test/flutter_test.dart';

import '../reglages/aides_reglages.dart';

class _Moteur implements FournisseurMoteur {
  _Moteur(this.mode, {this.panne, this.pret = true});
  @override
  final ModeTranscription mode;
  final ErreurTranscription? panne;
  final bool pret;
  int appels = 0;

  @override
  Future<bool> disponible() async => pret;

  @override
  Future<ResultatTranscription> transcrire({
    required String cheminAudio,
    required Duration duree,
    String? langue,
  }) async {
    appels++;
    final p = panne;
    if (p != null) throw p;
    return ResultatTranscription('texte ${mode.name}', mode: mode);
  }
}

Future<ResultatTranscription> _lancer(Transcripteur t) =>
    t.transcrire(cheminAudio: '/x.wav', duree: const Duration(seconds: 1));

void main() {
  test('sans moteur : MoteurNonConfigure, message en français', () async {
    await expectLater(
      _lancer(const TranscripteurNonConfigure()),
      throwsA(
        isA<MoteurNonConfigure>().having(
          (e) => e.message,
          'message',
          contains('Aucun moteur de transcription'),
        ),
      ),
    );
  });

  group('selon les Réglages', () {
    test('aucun moteur fourni : non configuré, même avec une clé', () async {
      final r = creerService();
      await r.service.charger();
      await r.service.enregistrerCle(cleFactice);
      final t = TranscripteurSelonReglages(reglages: r.service);
      await expectLater(_lancer(t), throwsA(isA<MoteurNonConfigure>()));
    });

    test('automatique : en ligne si autorisé', () async {
      final r = creerService();
      await r.service.charger();
      await r.service.enregistrerCle(cleFactice);
      final en = _Moteur(ModeTranscription.enLigne);
      final lo = _Moteur(ModeTranscription.local);
      final t = TranscripteurSelonReglages(
        reglages: r.service,
        enLigne: en,
        local: lo,
      );
      expect((await _lancer(t)).texte, 'texte enLigne');
      expect(lo.appels, 0);
    });

    test('automatique sans clé : local, rien d\'envoyé', () async {
      final r = creerService();
      await r.service.charger();
      final en = _Moteur(ModeTranscription.enLigne);
      final lo = _Moteur(ModeTranscription.local);
      final t = TranscripteurSelonReglages(
        reglages: r.service,
        enLigne: en,
        local: lo,
      );
      expect((await _lancer(t)).texte, 'texte local');
      expect(en.appels, 0);
    });

    test('automatique : panne réseau, bascule locale', () async {
      final r = creerService();
      await r.service.charger();
      await r.service.enregistrerCle(cleFactice);
      final en = _Moteur(
        ModeTranscription.enLigne,
        panne: const ErreurReseauTranscription('Réseau coupé.'),
      );
      final lo = _Moteur(ModeTranscription.local);
      final t = TranscripteurSelonReglages(
        reglages: r.service,
        enLigne: en,
        local: lo,
      );
      expect((await _lancer(t)).texte, 'texte local');
      expect(en.appels, 1);
    });

    test('local imposé : jamais en ligne', () async {
      final r = creerService();
      await r.service.charger();
      await r.service.enregistrerCle(cleFactice);
      await r.service.modifier(
        r.service.preferences.copieAvec(moteur: MoteurTranscription.localImpose),
      );
      final en = _Moteur(ModeTranscription.enLigne);
      final lo = _Moteur(ModeTranscription.local);
      final t = TranscripteurSelonReglages(
        reglages: r.service,
        enLigne: en,
        local: lo,
      );
      expect((await _lancer(t)).texte, 'texte local');
      expect(en.appels, 0);
    });

    test('en ligne imposé sans clé : refus expliqué', () async {
      final r = creerService();
      await r.service.charger();
      await r.service.modifier(
        r.service.preferences.copieAvec(moteur: MoteurTranscription.enLigne),
      );
      final t = TranscripteurSelonReglages(
        reglages: r.service,
        enLigne: _Moteur(ModeTranscription.enLigne),
      );
      await expectLater(
        _lancer(t),
        throwsA(
          isA<ErreurTranscription>().having(
            (e) => e.message,
            'message',
            contains('clé'),
          ),
        ),
      );
    });
  });
}
