import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:formats/formats.dart';
import 'package:modele/modele.dart';
import 'package:test/test.dart';

final _clipA = Uint8List.fromList(List.generate(1000, (i) => i % 256));
final _clipB = Uint8List.fromList([1, 2, 3]);

final _projet = ProjetDictaSub(
  nom: 'Réunion à Goma – été 😀',
  langues: const ['sw', 'fr'],
  video: const ReferenceVideo(
      nom: 'IMG_0042.mp4', tailleOctets: 3221225472, dureeMs: 4000123),
  sousTitres: const [
    SousTitre(
        id: 'a',
        debutMs: 0,
        finMs: 2000,
        texte: 'Habari ya asubuhi',
        clipAudio: 'a.m4a'),
    SousTitre(
        id: 'b',
        debutMs: 2000,
        finMs: 5000,
        texte: 'Ça va ?\nŒuvre',
        clipAudio: 'sous/b.m4a'),
    SousTitre(id: 'c', debutMs: 5000, finMs: 5000, texte: 'sans clip'),
  ],
);
final _clips = {'a.m4a': _clipA, 'sous/b.m4a': _clipB};

Uint8List _zip(Map<String, List<int>> entrees) {
  final a = Archive();
  entrees.forEach((n, d) => a.addFile(ArchiveFile(n, d.length, d)));
  return Uint8List.fromList(ZipEncoder().encode(a));
}

Map<String, Object?> _manifeste({int version = 1, Object? clips}) => {
      'format': 'dictasub-projet',
      'version': version,
      'nom': 'x',
      'langues': ['fr'],
      'sousTitres': [],
      'clips': clips ?? [],
    };

List<int> _json(Object o) => utf8.encode(jsonEncode(o));

void expectErreur(void Function() f, CodeErreurProjet code) {
  try {
    f();
    fail('ErreurProjet attendue : $code');
  } on ErreurProjet catch (e) {
    expect(e.code, code, reason: e.message);
  }
}

void main() {
  test('aller-retour complet', () {
    final r = importerProjet(exporterProjet(_projet, _clips));
    expect(r.versionFichier, 1);
    expect(r.projet.nom, _projet.nom);
    expect(r.projet.langues, ['sw', 'fr']);
    expect(r.projet.video, _projet.video);
    expect(r.projet.sousTitres, _projet.sousTitres);
    expect(r.clips.keys.toSet(), {'a.m4a', 'sous/b.m4a'});
    expect(r.clips['a.m4a'], _clipA);
    expect(r.clips['sous/b.m4a'], _clipB);
  });

  test('projet sans vidéo ni clip', () {
    final r =
        importerProjet(exporterProjet(const ProjetDictaSub(nom: 'vide'), {}));
    expect(r.projet.video, isNull);
    expect(r.projet.sousTitres, isEmpty);
  });

  test('l\'archive ne contient que projet.json et clips/, sans vidéo ni clé',
      () {
    final octets = exporterProjet(_projet, _clips);
    final noms =
        ZipDecoder().decodeBytes(octets).files.map((f) => f.name).toSet();
    expect(noms, {'projet.json', 'clips/a.m4a', 'clips/sous/b.m4a'});
    final json = utf8.decode(
        ZipDecoder().decodeBytes(octets).findFile('projet.json')!.readBytes()!);
    for (final motif in [
      'apiKey',
      'api_key',
      'token',
      'secret',
      'Bearer',
      'sk-'
    ]) {
      expect(json.toLowerCase(), isNot(contains(motif.toLowerCase())));
    }
  });

  test('export refuse un clip manquant ou un chemin dangereux', () {
    expect(
        () => exporterProjet(_projet, {'a.m4a': _clipA}), throwsArgumentError);
    expect(
        () =>
            exporterProjet(const ProjetDictaSub(nom: 'x'), {'../evil': _clipB}),
        throwsArgumentError);
  });

  group('vidéo', () {
    const v = ReferenceVideo(nom: 'a.mp4', tailleOctets: 100, dureeMs: 60000);
    test('même vidéo, autre nom et durée arrondie', () {
      expect(
          v.estLaMemeVideo(const ReferenceVideo(
              nom: 'copie.mp4', tailleOctets: 100, dureeMs: 60040)),
          isTrue);
    });
    test('taille ou durée différente', () {
      expect(
          v.differences(const ReferenceVideo(
              nom: 'a.mp4', tailleOctets: 101, dureeMs: 60000)),
          hasLength(1));
      expect(
          v.estLaMemeVideo(const ReferenceVideo(
              nom: 'a.mp4', tailleOctets: 100, dureeMs: 70000)),
          isFalse);
    });
  });

  group('version', () {
    test('version future refusée', () {
      expectErreur(
          () => importerProjet(
              _zip({'projet.json': _json(_manifeste(version: 2))})),
          CodeErreurProjet.versionNonSupportee);
    });
    test('version absente ou invalide', () {
      final m = _manifeste()..['version'] = 'un';
      expectErreur(() => importerProjet(_zip({'projet.json': _json(m)})),
          CodeErreurProjet.champInvalide);
    });
    test('autre type de fichier', () {
      final m = _manifeste()..['format'] = 'autre';
      expectErreur(() => importerProjet(_zip({'projet.json': _json(m)})),
          CodeErreurProjet.formatInconnu);
    });
  });

  group('robustesse', () {
    test('pas un zip', () {
      expectErreur(
          () => importerProjet(Uint8List.fromList(utf8.encode('bonjour'))),
          CodeErreurProjet.archiveIllisible);
    });
    test('projet.json absent', () {
      expectErreur(
          () => importerProjet(_zip({
                'clips/a': [1]
              })),
          CodeErreurProjet.projetAbsent);
    });
    test('JSON invalide', () {
      expectErreur(
          () => importerProjet(_zip({'projet.json': utf8.encode('{pas json')})),
          CodeErreurProjet.jsonInvalide);
    });
    test('sous-titre aux temps incohérents', () {
      final m = _manifeste()
        ..['sousTitres'] = [
          {'id': 'x', 'debutMs': 5, 'finMs': 1, 'texte': 't'}
        ];
      expectErreur(() => importerProjet(_zip({'projet.json': _json(m)})),
          CodeErreurProjet.champInvalide);
    });
    test('troncature détectée (zip coupé)', () {
      final o = exporterProjet(_projet, _clips);
      expectErreur(
          () => importerProjet(Uint8List.sublistView(o, 0, o.length ~/ 2)),
          CodeErreurProjet.archiveIllisible);
    });
  });

  group('intégrité', () {
    Uint8List avec(Uint8List clip, {String? sha, int? taille}) => _zip({
          'projet.json': _json(_manifeste(clips: [
            {
              'chemin': 'a.m4a',
              'tailleOctets': taille ?? _clipA.length,
              'sha256': sha ?? sha256.convert(_clipA).toString(),
            }
          ])),
          'clips/a.m4a': clip,
        });

    test('clip conforme accepté',
        () => expect(importerProjet(avec(_clipA)).clips, hasLength(1)));
    test('clip altéré', () {
      final alt = Uint8List.fromList(_clipA)..[10] ^= 0xff;
      expectErreur(
          () => importerProjet(avec(alt)), CodeErreurProjet.integriteClip);
    });
    test('mauvaise taille déclarée', () {
      expectErreur(() => importerProjet(avec(_clipA, taille: 5)),
          CodeErreurProjet.integriteClip);
    });
    test('clip du manifeste absent de l\'archive', () {
      final m = _manifeste(clips: [
        {'chemin': 'a.m4a', 'tailleOctets': 1, 'sha256': '00'}
      ]);
      expectErreur(() => importerProjet(_zip({'projet.json': _json(m)})),
          CodeErreurProjet.clipManquant);
    });
    test('clip référencé par un sous-titre mais non déclaré', () {
      final m = _manifeste()
        ..['sousTitres'] = [
          {'id': 'x', 'debutMs': 0, 'finMs': 1, 'texte': 't', 'clip': 'z.m4a'}
        ];
      expectErreur(() => importerProjet(_zip({'projet.json': _json(m)})),
          CodeErreurProjet.clipManquant);
    });
    test('clip non déclaré dans l\'archive', () {
      expectErreur(
          () => importerProjet(_zip({
                'projet.json': _json(_manifeste()),
                'clips/x': [1]
              })),
          CodeErreurProjet.entreeInattendue);
    });
  });

  group('zip slip', () {
    for (final nom in [
      '../evil.txt',
      'clips/../../evil',
      '/etc/passwd',
      'clips/..\\..\\evil',
      'C:/Windows/evil',
      'clips//x',
      'clips/./x',
    ]) {
      test('entrée "$nom" refusée', () {
        expectErreur(
            () => importerProjet(_zip({
                  'projet.json': _json(_manifeste()),
                  nom: [1]
                })),
            CodeErreurProjet.cheminDangereux);
      });
    }
    test('entrée hors projet.json / clips/', () {
      expectErreur(
          () => importerProjet(_zip({
                'projet.json': _json(_manifeste()),
                'video.mp4': [1]
              })),
          CodeErreurProjet.entreeInattendue);
    });
    test('chemin dangereux dans le manifeste', () {
      final m = _manifeste(clips: [
        {'chemin': '../evil', 'tailleOctets': 1, 'sha256': '00'}
      ]);
      expectErreur(() => importerProjet(_zip({'projet.json': _json(m)})),
          CodeErreurProjet.cheminDangereux);
    });
    test('chemin dangereux dans un sous-titre', () {
      final m = _manifeste()
        ..['sousTitres'] = [
          {'id': 'x', 'debutMs': 0, 'finMs': 1, 'texte': 't', 'clip': '/abs'}
        ];
      expectErreur(() => importerProjet(_zip({'projet.json': _json(m)})),
          CodeErreurProjet.cheminDangereux);
    });
    test('lien symbolique refusé', () {
      final a = Archive();
      a.addFile(ArchiveFile('projet.json', 2, utf8.encode('{}')));
      final lien = ArchiveFile('clips/lien', 0, <int>[])
        ..symbolicLink = '/etc/passwd';
      a.addFile(lien);
      final octets = Uint8List.fromList(ZipEncoder().encode(a));
      expect(() => importerProjet(octets), throwsA(isA<ErreurProjet>()));
    });
    test('taille décompressée limitée (zip bomb)', () {
      final gros = Uint8List(1024 * 1024);
      expectErreur(
          () => importerProjet(
              _zip({'projet.json': _json(_manifeste()), 'clips/g': gros}),
              tailleMaxOctets: 1000),
          CodeErreurProjet.tropVolumineux);
    });
    test('cheminRelatifSur', () {
      expect(cheminRelatifSur('a/b.m4a'), isTrue);
      expect(cheminRelatifSur('é à.m4a'), isTrue);
      for (final m in [
        '',
        '/a',
        '../a',
        'a/../b',
        'a\\b',
        'a//b',
        'C:x',
        'a/',
        '.',
        'a\u0000b'
      ]) {
        expect(cheminRelatifSur(m), isFalse, reason: m);
      }
    });
  });
}
