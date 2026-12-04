import 'package:dictasub/dictee/machine_bouton.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Duration maintenant;
  MachineBoutonDicter creer(ModeDictee mode) =>
      MachineBoutonDicter(mode: mode, horloge: () => maintenant);

  setUp(() => maintenant = Duration.zero);

  group('mode maintenir', () {
    test('appui = début, relâchement = fin', () {
      final m = creer(ModeDictee.maintenir);
      expect(m.appuiDebut(), ActionBouton.demarrer);
      expect(m.etat, EtatMachine.enregistrement);
      maintenant = const Duration(seconds: 2);
      expect(m.appuiFin(), ActionBouton.arreter);
      expect(m.derniereRaison, RaisonArret.relachement);
      expect(m.dureeAppui, const Duration(seconds: 2));
      m.arretTermine();
      expect(m.etat, EtatMachine.inactif);
    });

    test('un second doigt pendant le maintien est ignoré', () {
      final m = creer(ModeDictee.maintenir);
      m.appuiDebut();
      maintenant = const Duration(seconds: 1);
      expect(m.appuiDebut(), ActionBouton.aucune);
      expect(m.enregistre, isTrue);
    });

    test('appui très court : démarre puis arrête au relâchement', () {
      final m = creer(ModeDictee.maintenir);
      expect(m.appuiDebut(), ActionBouton.demarrer);
      maintenant = const Duration(milliseconds: 60);
      expect(m.appuiFin(), ActionBouton.arreter);
      expect(m.dureeAppui, const Duration(milliseconds: 60));
    });

    test('geste annulé : arrêt propre', () {
      final m = creer(ModeDictee.maintenir);
      m.appuiDebut();
      expect(m.appuiAnnule(), ActionBouton.arreter);
      expect(m.derniereRaison, RaisonArret.appuiAnnule);
    });

    test('relâchement sans appui : rien', () {
      expect(creer(ModeDictee.maintenir).appuiFin(), ActionBouton.aucune);
    });
  });

  group('mode appuyer puis réappuyer', () {
    test('premier appui démarre, second arrête, relâcher ne change rien', () {
      final m = creer(ModeDictee.basculer);
      expect(m.appuiDebut(), ActionBouton.demarrer);
      expect(m.appuiFin(), ActionBouton.aucune);
      maintenant = const Duration(seconds: 3);
      expect(m.appuiDebut(), ActionBouton.arreter);
      expect(m.derniereRaison, RaisonArret.secondAppui);
      expect(m.appuiFin(), ActionBouton.aucune);
    });

    test('double appui rapide : le second est ignoré (anti-rebond)', () {
      final m = creer(ModeDictee.basculer);
      m.appuiDebut();
      maintenant = const Duration(milliseconds: 150);
      expect(m.appuiDebut(), ActionBouton.aucune);
      expect(m.enregistre, isTrue);
      maintenant = const Duration(milliseconds: 500);
      expect(m.appuiDebut(), ActionBouton.arreter);
    });

    test("geste annulé ne coupe pas l'enregistrement", () {
      final m = creer(ModeDictee.basculer);
      m.appuiDebut();
      expect(m.appuiAnnule(), ActionBouton.aucune);
      expect(m.enregistre, isTrue);
    });
  });

  group('arrêts imposés', () {
    for (final mode in ModeDictee.values) {
      test('perte de focus ($mode)', () {
        final m = creer(mode);
        m.appuiDebut();
        expect(m.perteFocus(), ActionBouton.arreter);
        expect(m.derniereRaison, RaisonArret.perteFocus);
      });
      test('appel entrant ou permission retirée ($mode)', () {
        final m = creer(mode);
        m.appuiDebut();
        expect(m.interruption(RaisonArret.appelEntrant), ActionBouton.arreter);
        m.arretTermine();
        m.appuiDebut();
        expect(
          m.interruption(RaisonArret.permissionRetiree),
          ActionBouton.arreter,
        );
        expect(m.derniereRaison, RaisonArret.permissionRetiree);
      });
    }

    test('interruption sans enregistrement : ignorée', () {
      final m = creer(ModeDictee.maintenir);
      expect(m.perteFocus(), ActionBouton.aucune);
      expect(m.interruption(RaisonArret.appelEntrant), ActionBouton.aucune);
    });

    test('arrêt déjà demandé : les événements suivants sont ignorés', () {
      final m = creer(ModeDictee.maintenir);
      m.appuiDebut();
      expect(m.perteFocus(), ActionBouton.arreter);
      expect(m.appuiFin(), ActionBouton.aucune);
      expect(m.appuiDebut(), ActionBouton.aucune);
      expect(m.perteFocus(), ActionBouton.aucune);
      m.arretTermine();
      expect(m.appuiDebut(), ActionBouton.demarrer);
    });
  });

  test("changement de mode refusé pendant l'enregistrement", () {
    final m = creer(ModeDictee.maintenir);
    expect(m.changerMode(ModeDictee.basculer), isTrue);
    m.appuiDebut();
    expect(m.changerMode(ModeDictee.maintenir), isFalse);
    expect(m.mode, ModeDictee.basculer);
  });

  test('activation accessible : bascule quel que soit le mode', () {
    final m = creer(ModeDictee.maintenir);
    expect(m.activationAccessible(), ActionBouton.demarrer);
    expect(m.appuiFin(), ActionBouton.aucune);
    expect(m.activationAccessible(), ActionBouton.arreter);
  });
}
