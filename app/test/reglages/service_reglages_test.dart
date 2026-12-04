import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:dictasub/dictee/machine_bouton.dart' show ModeDictee;
import 'package:dictasub/reglages/coffre_cle.dart';
import 'package:dictasub/reglages/compteur_depense.dart';
import 'package:dictasub/reglages/depot_preferences.dart';
import 'package:dictasub/reglages/preferences.dart';
import 'package:dictasub/reglages/service_reglages.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formats/formats.dart';
import 'package:lisibilite/lisibilite.dart';
import 'package:modele/modele.dart';

import 'aides_reglages.dart';

void main() {
  group('préférences', () {
    test('valeurs par défaut du cahier des charges', () async {
      final c = creerService();
      await c.service.charger();
      final p = c.service.preferences;
      expect(p.lisibilite, const ConfigurationLisibilite());
      expect(p.lisibilite.maxLignes, 2);
      expect(p.lisibilite.maxCaracteresParLigne, 42);
      expect(p.lisibilite.maxCaracteresParSeconde, 17);
      expect(p.moteur, MoteurTranscription.automatique);
      expect(p.modeDicter, ModeDictee.maintenir);
      expect(p.plafondDepense, isNull);
      expect(c.service.aCle, isFalse);
    });

    test('persistées puis relues par un nouveau service', () async {
      final c = creerService();
      await c.service.charger();
      await c.service.modifier(
        c.service.preferences.copieAvec(
          lisibilite: const ConfigurationLisibilite(
            maxLignes: 3,
            maxCaracteresParLigne: 35,
            maxCaracteresParSeconde: 15,
          ),
          pasCourtS: 3,
          pasLongS: 20,
          rejeuS: 8,
          modeDicter: ModeDictee.basculer,
          moteur: MoteurTranscription.localImpose,
          plafondDepense: 12.5,
        ),
      );
      final autre = ServiceReglages(
        depot: DepotPreferencesLocal(c.magasin),
        coffre: CoffreCleMemoire(),
      );
      await autre.charger();
      final p = autre.preferences;
      expect(p.lisibilite.maxLignes, 3);
      expect(p.lisibilite.maxCaracteresParLigne, 35);
      expect(p.lisibilite.maxCaracteresParSeconde, 15);
      expect(p.pasCourtS, 3);
      expect(p.pasLongS, 20);
      expect(p.rejeuS, 8);
      expect(p.modeDicter, ModeDictee.basculer);
      expect(p.moteur, MoteurTranscription.localImpose);
      expect(p.plafondDepense, 12.5);
    });

    test('valeurs hors bornes ou inconnues : retour aux défauts', () async {
      final m = nouveauMagasin();
      await m.setInt('${prefixePreferences}lisibilite.lignes', 99);
      await m.setString('${prefixePreferences}transcription.moteur', 'inconnu');
      await m.setDouble('${prefixePreferences}transcription.plafond', -4);
      final p = await DepotPreferencesLocal(m).lire();
      expect(p.lisibilite.maxLignes, 2);
      expect(p.moteur, MoteurTranscription.automatique);
      expect(p.plafondDepense, isNull);
    });

    test('retirer le plafond le supprime du stockage', () async {
      final c = creerService();
      await c.service.charger();
      await c.service.modifier(
        c.service.preferences.copieAvec(plafondDepense: 5),
      );
      await c.service.modifier(
        c.service.preferences.copieAvec(sansPlafond: true),
      );
      expect(
        await c.magasin.getDouble('${prefixePreferences}transcription.plafond'),
        isNull,
      );
    });
  });

  group('clé d’accès', () {
    test('enregistrée dans le coffre, jamais dans les préférences', () async {
      final c = creerService();
      await c.service.charger();
      await c.service.modifier(
        c.service.preferences.copieAvec(
          moteur: MoteurTranscription.enLigne,
          plafondDepense: 10,
        ),
      );
      expect(
        await c.service.enregistrerCle('  $cleFactice  '),
        ResultatCle.enregistree,
      );
      expect(c.service.aCle, isTrue);
      expect(await c.coffre.lire(), cleFactice);
      expect(await c.service.cleAcces(), cleFactice);

      // Aucune préférence non sécurisée ne contient la clé (clés ni valeurs).
      final cles = await c.magasin.getKeys();
      expect(cles, isNotEmpty);
      for (final k in cles) {
        expect(k.contains(cleFactice), isFalse, reason: 'clé de préférence $k');
        expect(
          k.startsWith(prefixePreferences),
          isTrue,
          reason: 'préférence hors préfixe : $k',
        );
      }
      final tout = await c.magasin.getAll();
      expect(
        jsonEncode(tout.map((k, v) => MapEntry(k, v.toString()))),
        isNot(contains(cleFactice)),
      );
    });

    test('effacer retire la clé du coffre', () async {
      final c = creerService();
      await c.service.charger();
      await c.service.enregistrerCle(cleFactice);
      expect(await c.service.effacerCle(), isTrue);
      expect(c.service.aCle, isFalse);
      expect(await c.coffre.lire(), isNull);
      expect(await c.service.cleAcces(), isNull);
    });

    test('rechargement : la présence de la clé est relue du coffre', () async {
      final c = creerService();
      await c.coffre.ecrire(cleFactice);
      await c.service.charger();
      expect(c.service.aCle, isTrue);
    });

    test('saisies refusées', () async {
      final c = creerService();
      await c.service.charger();
      expect(await c.service.enregistrerCle('   '), ResultatCle.vide);
      expect(
        await c.service.enregistrerCle('abc def'),
        ResultatCle.caracteresInvalides,
      );
      expect(
        await c.service.enregistrerCle('clé-accentuée'),
        ResultatCle.caracteresInvalides,
      );
      expect(
        await c.service.enregistrerCle('a' * 600),
        ResultatCle.caracteresInvalides,
      );
      expect(c.service.aCle, isFalse);
    });

    test(
      'une panne du coffre ne renvoie aucun texte contenant la clé',
      () async {
        final s = ServiceReglages(
          depot: DepotPreferencesLocal(nouveauMagasin()),
          coffre: CoffreEnPanne(),
        );
        final r = await s.enregistrerCle(cleFactice);
        expect(r, ResultatCle.echecStockage);
        expect(r.name, isNot(contains(cleFactice)));
        expect(s.aCle, isFalse);
      },
    );

    test('la clé n’apparaît dans aucun fichier projet exporté', () async {
      final c = creerService();
      await c.service.charger();
      await c.service.enregistrerCle(cleFactice);

      final projet = ProjetDictaSub(
        nom: 'Vidéo exemple',
        langues: const ['fr', 'sw'],
        sousTitres: const [
          SousTitre(
            id: 'a',
            debutMs: 0,
            finMs: 2000,
            texte: 'Bonjour',
            clipAudio: 'a.wav',
          ),
        ],
        video: const ReferenceVideo(
          nom: 'v.mp4',
          tailleOctets: 10,
          dureeMs: 5000,
        ),
      );
      final octets = exporterProjet(projet, {
        'a.wav': Uint8List.fromList([1, 2, 3]),
      });

      expect(
        latin1.decode(octets, allowInvalid: true),
        isNot(contains(cleFactice)),
      );
      for (final f in ZipDecoder().decodeBytes(octets).files) {
        final contenu = latin1.decode(
          f.content as List<int>,
          allowInvalid: true,
        );
        expect(contenu, isNot(contains(cleFactice)), reason: f.name);
        expect(f.name, isNot(contains(cleFactice)));
      }
    });
  });

  group('garde-fou de dépense', () {
    test('évaluerPlafond', () {
      expect(evaluerPlafond(), EtatPlafond.aucun);
      expect(
        evaluerPlafond(plafond: 10, depense: 9.99),
        EtatPlafond.sousLePlafond,
      );
      expect(evaluerPlafond(plafond: 10, depense: 10), EtatPlafond.atteint);
      expect(evaluerPlafond(plafond: 10, depense: 11), EtatPlafond.atteint);
      expect(evaluerPlafond(plafond: 10), EtatPlafond.illisible);
      expect(
        evaluerPlafond(plafond: 10, depense: double.nan),
        EtatPlafond.illisible,
      );
    });

    Future<ServiceReglages> pret({
      MoteurTranscription moteur = MoteurTranscription.automatique,
      double? plafond,
      CompteurDepense? compteur,
      bool cle = true,
    }) async {
      final c = creerService(compteur: compteur);
      if (cle) await c.coffre.ecrire(cleFactice);
      await c.service.charger();
      await c.service.modifier(
        c.service.preferences.copieAvec(
          moteur: moteur,
          plafondDepense: plafond,
        ),
      );
      return c.service;
    }

    test('mode local imposé : jamais en ligne, même avec clé', () async {
      final s = await pret(moteur: MoteurTranscription.localImpose);
      final d = await s.peutEnvoyerEnLigne();
      expect(d.autorise, isFalse);
      expect(d.motif, MotifRefusEnLigne.localImpose);
    });

    test('sans clé : refus', () async {
      final s = await pret(cle: false);
      expect((await s.peutEnvoyerEnLigne()).motif, MotifRefusEnLigne.pasDeCle);
    });

    test('sans plafond : autorisé', () async {
      final s = await pret();
      expect((await s.peutEnvoyerEnLigne()).autorise, isTrue);
    });

    test('sous le plafond : autorisé ; au plafond : refusé', () async {
      final compteur = CompteurFactice(4);
      final s = await pret(plafond: 5, compteur: compteur);
      expect(s.etatPlafond, EtatPlafond.sousLePlafond);
      expect((await s.peutEnvoyerEnLigne()).autorise, isTrue);
      compteur.valeur = 5;
      final d = await s.peutEnvoyerEnLigne();
      expect(d.autorise, isFalse);
      expect(d.motif, MotifRefusEnLigne.plafondAtteint);
      expect(s.etatPlafond, EtatPlafond.atteint);
    });

    test(
      'compteur en panne ou absent avec plafond : refus par prudence',
      () async {
        final panne = await pret(plafond: 5, compteur: CompteurFactice(null));
        expect(
          (await panne.peutEnvoyerEnLigne()).motif,
          MotifRefusEnLigne.depenseIllisible,
        );
        final absent = await pret(plafond: 5);
        expect(
          (await absent.peutEnvoyerEnLigne()).motif,
          MotifRefusEnLigne.depenseIllisible,
        );
      },
    );
  });
}
