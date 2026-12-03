// Validation avec des lecteurs réels : ffprobe/ffmpeg (analyseurs SRT et
// WebVTT de libavformat) relisent les fichiers produits. Ignoré si absents.
import 'dart:convert';
import 'dart:io';

import 'package:formats/formats.dart';
import 'package:modele/modele.dart';
import 'package:test/test.dart';

const _l = <SousTitre>[
  SousTitre(
      id: 'a',
      debutMs: 0,
      finMs: 1500,
      texte: 'Bonjour à tous, ça va ? Œuvre « été »'),
  SousTitre(
      id: 'b',
      debutMs: 1500,
      finMs: 3999,
      texte: 'Habari za asubuhi, rafiki yangu!\nKaribu sana.'),
  SousTitre(
      id: 'c', debutMs: 4000, finMs: 5250, texte: 'Super 😀🎉 & <3 « quote »'),
  SousTitre(
      id: 'd',
      debutMs: 3661001,
      finMs: 3665000,
      texte: 'Après une heure – ñ ü ß'),
];

bool _present(String exe) {
  try {
    return Process.runSync(exe, ['-version']).exitCode == 0;
  } catch (_) {
    return false;
  }
}

void main() {
  final dispo = _present('ffprobe') && _present('ffmpeg');
  final skip = dispo ? null : 'ffmpeg/ffprobe absents';
  late Directory tmp;
  setUpAll(
      () => tmp = Directory.systemTemp.createTempSync('dictasub_formats_'));
  tearDownAll(() {
    // DICTASUB_SORTIE=<dossier> : garde les fichiers produits pour d'autres lecteurs.
    final sortie = Platform.environment['DICTASUB_SORTIE'];
    if (sortie != null) {
      for (final f in tmp.listSync().whereType<File>()) {
        f.copySync('$sortie/${f.uri.pathSegments.last}');
      }
    }
    tmp.deleteSync(recursive: true);
  });

  /// Temps (ms) lus par ffprobe : [début, durée] par sous-titre.
  List<List<int>> temps(String fichier) {
    final r = Process.runSync('ffprobe', [
      '-v',
      'error',
      '-show_entries',
      'packet=pts_time,duration_time',
      '-of',
      'json',
      fichier,
    ]);
    expect(r.exitCode, 0, reason: r.stderr as String);
    final paquets = (jsonDecode(r.stdout as String) as Map)['packets'] as List;
    return [
      for (final p in paquets)
        [
          (double.parse(p['pts_time'] as String) * 1000).round(),
          (double.parse(p['duration_time'] as String) * 1000).round(),
        ]
    ];
  }

  /// Texte relu par ffmpeg : on le reconvertit en SRT puis on le réimporte.
  List<String> texteVia(String fichier) {
    final r = Process.runSync(
        'ffmpeg', ['-v', 'error', '-i', fichier, '-f', 'srt', '-'],
        stdoutEncoding: utf8);
    expect(r.exitCode, 0, reason: r.stderr as String);
    return importerSrt(r.stdout as String)
        .sousTitres
        .map((s) => s.texte)
        .toList();
  }

  final attendusTemps = [
    for (final s in _l) [s.debutMs, s.dureeMs]
  ];
  // ffmpeg convertit le texte VTT échappé en SRT : « & » et « < » restent
  // représentés par leurs entités dans le flux ; on compare donc au SRT.
  final attendusTexte = [for (final s in _l) s.texte];

  for (final eol in ['\n', '\r\n']) {
    final nom = eol == '\n' ? 'LF' : 'CRLF';
    test('SRT ($nom) : temps lus par ffprobe', () {
      final f = File('${tmp.path}/t_$nom.srt')
        ..writeAsBytesSync(utf8.encode(exporterSrt(_l, finDeLigne: eol)));
      expect(temps(f.path), attendusTemps);
    }, skip: skip);

    test('SRT ($nom) : texte relu par ffmpeg (accents, swahili, emoji)', () {
      final f = File('${tmp.path}/x_$nom.srt')
        ..writeAsBytesSync(utf8.encode(exporterSrt(_l, finDeLigne: eol)));
      final lu = texteVia(f.path);
      expect(lu.length, _l.length);
      expect(lu[0], attendusTexte[0]);
      expect(lu[1], attendusTexte[1]);
      expect(lu[3], attendusTexte[3]);
      expect(lu[2], contains('😀🎉'));
    }, skip: skip);

    test('VTT ($nom) : temps lus par ffprobe', () {
      final f = File('${tmp.path}/t_$nom.vtt')
        ..writeAsBytesSync(utf8.encode(exporterVtt(_l, finDeLigne: eol)));
      expect(temps(f.path), attendusTemps);
    }, skip: skip);

    test('VTT ($nom) : texte relu par ffmpeg', () {
      final f = File('${tmp.path}/x_$nom.vtt')
        ..writeAsBytesSync(utf8.encode(exporterVtt(_l, finDeLigne: eol)));
      final lu = texteVia(f.path);
      expect(lu.length, _l.length);
      expect(lu[0], attendusTexte[0]);
      expect(lu[1], attendusTexte[1]);
      expect(lu[3], attendusTexte[3]);
      expect(lu[2], contains('😀🎉'));
    }, skip: skip);
  }
}
