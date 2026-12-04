import 'dart:io';

import 'package:dictasub/dictee/clips.dart';
import 'package:dictasub/dictee/controleur_dictee.dart';
import 'package:dictasub/dictee/enregistreur.dart';
import 'package:dictasub/dictee/machine_bouton.dart';
import 'package:dictasub/dictee/wav.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aides.dart';

void main() {
  late Directory tmp;
  late EnregistreurSimule micro;
  late List<ClipDictee> prets;
  late List<bool> audioSurDisqueAvant;
  late ControleurDictee c;
  var compteur = 0;

  final signal = genererSignal([
    const Passage.silence(0.5),
    const Passage.voix(1),
    const Passage.silence(0.5),
  ]);

  ControleurDictee creer(ModeDictee mode, {Duration? antiRebond}) {
    return ControleurDictee(
      enregistreur: micro,
      dossier: DossierClips(
        Directory('${tmp.path}/clips'),
        genererId: () => 'c${++compteur}',
      ),
      machine: MachineBoutonDicter(
        mode: mode,
        antiRebond: antiRebond ?? Duration.zero,
      ),
      surClipPret: (clip) {
        // L'audio doit déjà être complet sur le disque quand on est prévenu.
        audioSurDisqueAvant.add(File(clip.cheminOriginal).existsSync());
        prets.add(clip);
      },
    );
  }

  Future<void> laisserPasser() =>
      Future<void>.delayed(const Duration(milliseconds: 20));

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('dictasub_ctrl');
    micro = EnregistreurSimule();
    prets = [];
    audioSurDisqueAvant = [];
  });
  tearDown(() {
    tmp.deleteSync(recursive: true);
  });

  test(
    'mode maintenir : appui, audio, relâchement -> clip sur disque',
    () async {
      c = creer(ModeDictee.maintenir);
      expect(c.etat, EtatDictee.inactif);
      c.appuiDebut();
      expect(c.etat, EtatDictee.enregistrement);
      await laisserPasser();
      micro.emettre(enOctets(signal.sublist(0, 16000)));
      for (var i = 0; i < 100 && c.duree == Duration.zero; i++) {
        await laisserPasser();
      }
      expect(c.duree, const Duration(seconds: 1));
      expect(c.niveau, greaterThan(0));
      // En cours d'enregistrement, un fichier partiel est déjà sur le disque.
      final partiels = Directory('${tmp.path}/clips')
          .listSync()
          .where((e) => e.path.endsWith('.partiel'));
      expect(partiels, hasLength(1));
      expect((partiels.single as File).lengthSync(), greaterThan(30000));

      micro.emettre(enOctets(signal.sublist(16000)));
      c.appuiFin();
      expect(c.etat, anyOf(EtatDictee.enregistrement, EtatDictee.sauvegarde));
      await c.attendreFin();
      expect(c.etat, EtatDictee.inactif);
      expect(prets, hasLength(1));
      expect(audioSurDisqueAvant, [true]);
      final audio = await lireWav(File(prets.single.cheminOriginal));
      expect(audio.echantillons, signal);
      expect(prets.single.cheminNettoye, isNotNull);
      expect(micro.arrets, 1);
    },
  );

  test('mode appuyer puis réappuyer', () async {
    c = creer(ModeDictee.basculer);
    c.appuiDebut();
    c.appuiFin(); // relâcher ne change rien
    await laisserPasser();
    expect(c.etat, EtatDictee.enregistrement);
    micro.emettre(enOctets(signal));
    await laisserPasser();
    c.appuiDebut();
    await c.attendreFin();
    expect(c.etat, EtatDictee.inactif);
    expect(prets, hasLength(1));
  });

  test('appui trop court : clip écarté, message, rien sur le disque', () async {
    c = creer(ModeDictee.maintenir);
    c.appuiDebut();
    await laisserPasser();
    micro.emettre(enOctets(signal.sublist(0, 800))); // 50 ms
    c.appuiFin();
    await c.attendreFin();
    expect(prets, isEmpty);
    expect(c.etat, EtatDictee.inactif);
    expect(c.message, contains('trop court'));
    expect(Directory('${tmp.path}/clips').listSync(), isEmpty);
  });

  test('relâchement avant que le micro ait démarré : pas de blocage', () async {
    c = creer(ModeDictee.maintenir);
    c.appuiDebut();
    c.appuiFin(); // immédiat, le démarrage n'a pas fini
    await c.attendreFin();
    expect(c.etat, EtatDictee.inactif);
    expect(micro.demarrages, 1);
    expect(micro.arrets, 1);
    c.appuiDebut(); // on peut recommencer
    await laisserPasser();
    expect(c.etat, EtatDictee.enregistrement);
    c.perteFocus();
    await c.attendreFin();
  });

  test(
    'appel entrant : arrêt propre, l\'audio déjà capté est conservé',
    () async {
      c = creer(ModeDictee.basculer);
      c.appuiDebut();
      await laisserPasser();
      micro.emettre(enOctets(signal));
      await laisserPasser();
      micro.interrompre(
        const InterruptionEnregistreur(RaisonArret.appelEntrant),
      );
      await laisserPasser();
      await c.attendreFin();
      expect(prets, hasLength(1));
      expect(c.message, contains('conservé'));
      expect(
        (await lireWav(File(prets.single.cheminOriginal))).echantillons,
        signal,
      );
      expect(c.etat, EtatDictee.inactif);
    },
  );

  test('interruption très tôt : le clip court est quand même gardé', () async {
    c = creer(ModeDictee.maintenir);
    c.appuiDebut();
    await laisserPasser();
    micro.emettre(enOctets(signal.sublist(0, 800)));
    await laisserPasser();
    micro.interrompre(
      const InterruptionEnregistreur(RaisonArret.permissionRetiree),
    );
    await laisserPasser();
    await c.attendreFin();
    expect(prets, hasLength(1));
    expect(c.message, contains('Autorisation'));
  });

  test('perte de focus', () async {
    c = creer(ModeDictee.maintenir);
    c.appuiDebut();
    await laisserPasser();
    micro.emettre(enOctets(signal));
    await laisserPasser();
    c.perteFocus();
    await c.attendreFin();
    expect(prets, hasLength(1));
    expect(c.etat, EtatDictee.inactif);
  });

  test('permission refusée : erreur claire, aucun fichier', () async {
    micro.permission = false;
    c = creer(ModeDictee.maintenir);
    c.appuiDebut();
    await laisserPasser();
    expect(c.etat, EtatDictee.erreur);
    expect(c.message, contains('micro'));
    c.appuiFin();
    await c.attendreFin();
    expect(c.etat, EtatDictee.erreur);
    expect(micro.demarrages, 0);
    // Réessayer reste possible une fois la permission donnée.
    micro.permission = true;
    c.appuiDebut();
    await laisserPasser();
    expect(c.etat, EtatDictee.enregistrement);
    c.perteFocus();
    await c.attendreFin();
  });

  test(
    'échec du démarrage du micro : erreur, pas de fichier partiel',
    () async {
      micro.echecDemarrage = StateError('micro occupé');
      c = creer(ModeDictee.basculer);
      c.appuiDebut();
      await laisserPasser();
      expect(c.etat, EtatDictee.erreur);
      expect(c.message, contains('micro occupé'));
      final dossier = Directory('${tmp.path}/clips');
      expect(dossier.listSync(), isEmpty);
    },
  );

  test('erreur du flux en cours de route : l\'audio capté est gardé', () async {
    c = creer(ModeDictee.basculer);
    c.appuiDebut();
    await laisserPasser();
    micro.emettre(enOctets(signal));
    await laisserPasser();
    micro.emettreErreur(StateError('capture perdue'));
    await laisserPasser();
    c.appuiDebut();
    await c.attendreFin();
    expect(prets, hasLength(1));
    expect(c.etat, EtatDictee.erreur);
    expect(prets.single.dureeOriginale, const Duration(seconds: 2));
  });

  test('fermer le contrôleur pendant la dictée ne perd rien', () async {
    c = creer(ModeDictee.basculer);
    c.appuiDebut();
    await laisserPasser();
    micro.emettre(enOctets(signal));
    await laisserPasser();
    c.dispose();
    await c.attendreFin();
    expect(prets, hasLength(1));
  });

  test('le mode ne change pas pendant un enregistrement', () async {
    c = creer(ModeDictee.maintenir);
    expect(c.changerMode(ModeDictee.basculer), isTrue);
    c.appuiDebut();
    await laisserPasser();
    expect(c.changerMode(ModeDictee.maintenir), isFalse);
    c.perteFocus();
    await c.attendreFin();
  });

  test('plusieurs dictées de suite : un clip chacune', () async {
    c = creer(ModeDictee.maintenir);
    for (var i = 0; i < 3; i++) {
      c.appuiDebut();
      await laisserPasser();
      micro.emettre(enOctets(signal));
      await laisserPasser();
      c.appuiFin();
      await c.attendreFin();
    }
    expect(prets.map((p) => p.id).toSet(), hasLength(3));
  });
}
