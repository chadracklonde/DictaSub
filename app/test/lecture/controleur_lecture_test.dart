import 'package:dictasub/lecture/controleur_lecture.dart';
import 'package:dictasub/lecture/evenements.dart';
import 'package:dictasub/lecture/format.dart';
import 'package:dictasub/lecture/lecteur_simule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late LecteurSimule lecteur;
  late ControleurLecture c;
  late List<EvenementLecture> evts;

  Future<void> ouvert() async {
    await c.ouvrir('/video/test.mp4');
  }

  setUp(() {
    lecteur = LecteurSimule(dureeInitialeMs: 600000);
    c = ControleurLecture(lecteur);
    evts = [];
    c.evenements.listen(evts.add);
  });

  tearDown(() => c.dispose());

  test('formaterPosition', () {
    expect(formaterPosition(0), '00:00');
    expect(formaterPosition(65000), '01:05');
    expect(formaterPosition(3600000 + 5 * 60000 + 9000), '1:05:09');
    expect(formaterPosition(-5), '00:00');
  });

  group('ouverture', () {
    test('réussie : durée connue, source transmise telle quelle', () async {
      await c.ouvrir('content://media/external/video/42');
      expect(c.ouvert, isTrue);
      expect(c.erreur, isNull);
      expect(c.dureeMs, 600000);
      expect(lecteur.source, 'content://media/external/video/42');
    });

    test('échec : message clair, pas ouvert', () async {
      lecteur.echecOuverture = true;
      await c.ouvrir('content://media/external/video/42');
      expect(c.ouvert, isFalse);
      expect(c.erreur, contains('Impossible d\'ouvrir cette vidéo'));
      expect(c.erreur, contains('content://'));
    });

    test('échec sur un chemin : message sur le fichier', () async {
      lecteur.echecOuverture = true;
      await c.ouvrir('/sdcard/x.mp4');
      expect(c.erreur, contains('introuvable'));
    });

    test('commandes sans effet tant que rien n\'est ouvert', () async {
      await c.lire();
      await c.allerA(5000);
      await c.rejouer();
      expect(lecteur.lectureEnCours, isFalse);
      expect(lecteur.sauts, isEmpty);
      expect(evts, isEmpty);
    });

    test('erreur du lecteur remontée', () async {
      await ouvert();
      lecteur.emettreErreur('codec');
      expect(c.erreur, contains('codec'));
    });
  });

  group('pause et lecture', () {
    test('basculer enchaîne lecture et pause, avec événements', () async {
      await ouvert();
      await c.basculer();
      expect(c.enLecture, isTrue);
      await c.basculer();
      expect(c.enLecture, isFalse);
      expect(evts.map((e) => e.runtimeType), [Reprise, MisEnPause]);
    });
  });

  group('sauts voulus', () {
    test('pas par défaut 5 et 10 s', () async {
      await ouvert();
      lecteur.emettrePosition(60000);
      await c.avancerCourt();
      expect(lecteur.sauts.last, 65000);
      await c.avancerLong();
      expect(lecteur.sauts.last, 75000);
      await c.reculerCourt();
      expect(lecteur.sauts.last, 70000);
      await c.reculerLong();
      expect(lecteur.sauts.last, 60000);
    });

    test('pas réglables', () async {
      await ouvert();
      c.reglerPas(courtS: 3, longS: 30);
      lecteur.emettrePosition(100000);
      await c.avancerCourt();
      expect(lecteur.sauts.last, 103000);
      await c.reculerLong();
      expect(lecteur.sauts.last, 73000);
      expect(() => c.reglerPas(courtS: 0), throwsArgumentError);
    });

    test('bornés au début et à la durée', () async {
      await ouvert();
      lecteur.emettrePosition(2000);
      await c.reculerLong();
      expect(lecteur.sauts.last, 0);
      lecteur.emettrePosition(598000);
      await c.avancerLong();
      expect(lecteur.sauts.last, 600000);
    });

    test('un saut est publié comme Saut, jamais comme Lecture', () async {
      await ouvert();
      await c.lire();
      lecteur.emettrePosition(30000);
      evts.clear();
      await c.avancerLong(); // le simulé répond par la position 40000
      expect(evts, hasLength(1));
      expect(evts.single, isA<Saut>());
      expect((evts.single as Saut).positionMs, 40000);
      expect(c.positionMs, 40000);
    });

    test('positions périmées d\'avant le saut ignorées', () async {
      await ouvert();
      lecteur.repondreAuxSauts = false;
      await c.lire();
      lecteur.emettrePosition(30000);
      evts.clear();
      await c.allerA(200000);
      lecteur.emettrePosition(30100); // périmée
      lecteur.emettrePosition(30200); // périmée
      expect(c.positionMs, 200000);
      expect(evts.whereType<Lecture>(), isEmpty);
      lecteur.emettrePosition(200100); // arrivée à la cible
      expect(c.positionMs, 200100);
      lecteur.emettrePosition(200600); // lecture normale ensuite
      expect(evts.whereType<Lecture>().map((e) => e.positionMs), [200600]);
    });

    test('lecteur qui n\'atteint jamais la cible : on finit par accepter',
        () async {
      await ouvert();
      lecteur.repondreAuxSauts = false;
      await c.allerA(200000);
      for (var i = 0; i < 25; i++) {
        lecteur.emettrePosition(1000 + i);
      }
      expect(c.positionMs, isNot(200000));
    });

    test('flux de positions en ms', () async {
      await ouvert();
      final vues = <int>[];
      c.positions.listen(vues.add);
      lecteur.emettrePosition(1000);
      lecteur.emettrePosition(1500);
      await c.allerA(9000);
      expect(vues, [1000, 1500, 9000, 9000]);
    });
  });

  group('rejeu', () {
    test('recule des N dernières secondes puis lit', () async {
      await ouvert();
      lecteur.emettrePosition(90000);
      await c.rejouer();
      expect(lecteur.sauts.last, 85000);
      expect(c.enLecture, isTrue);
      expect(evts.first, isA<Saut>());
      expect(evts.last, isA<Reprise>());
    });

    test('durée de rejeu réglable, jamais avant 0', () async {
      await ouvert();
      c.reglerPas(rejeuS: 20);
      lecteur.emettrePosition(12000);
      await c.rejouer();
      expect(lecteur.sauts.last, 0);
      lecteur.emettrePosition(100000);
      await c.rejouer();
      expect(lecteur.sauts.last, 80000);
    });
  });

  test('dispose libère le lecteur', () async {
    final l = LecteurSimule();
    final k = ControleurLecture(l);
    k.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(l.libere, isTrue);
  });
}
