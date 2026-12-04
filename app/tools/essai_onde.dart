// Essai de charge de l'extraction de la forme d'onde (ffmpeg, ordinateur).
//
// Usage : dart run tools/essai_onde.dart <vidéo> [cache.pics]
// Mesure à l'extérieur la mémoire de pointe :
//   /usr/bin/time -v dart run tools/essai_onde.dart video.mp4 2>&1 | grep -E "Maximum resident|Elapsed"
//
// Écrit le temps d'extraction, le nombre de pics et quelques lectures de
// fenêtres de 14 s (début, milieu, fin) avec leur durée.
// ignore_for_file: avoid_relative_lib_imports
import 'dart:io';

import '../lib/onde/extracteur_ffmpeg.dart';
import '../lib/onde/extraction_onde.dart';
import '../lib/onde/source_onde_fichier.dart';

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln('Usage : dart run tools/essai_onde.dart <vidéo> [cache.pics]');
    exit(64);
  }
  final video = args[0];
  final cache = args.length > 1 ? args[1] : '${Directory.systemTemp.path}/essai_onde.pics';
  final sonde = await Process.run('ffprobe', [
    '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', video,
  ]);
  final dureeMs = (double.parse((sonde.stdout as String).trim()) * 1000).round();
  final taille = File(video).lengthSync();
  stdout.writeln('Vidéo : ${(dureeMs / 60000).toStringAsFixed(1)} min, ${(taille / 1048576).toStringAsFixed(0)} Mo');

  final src = SourceOndeFichier(cache);
  final chrono = Stopwatch()..start();
  final x = ExtractionOnde.lancer(
    source: video,
    cheminPics: cache,
    tailleOctets: taille,
    dureeMs: dureeMs,
    extracteur: const ExtracteurFfmpeg(),
  );
  var premiere = false;
  x.progression.listen((ms) async {
    if (!premiere && ms > 0) {
      premiere = true;
      stdout.writeln('Premiers pics prêts après ${chrono.elapsedMilliseconds} ms');
    }
  });
  final r = await x.terminee;
  stdout.writeln('Extraction $r en ${chrono.elapsedMilliseconds} ms');

  final etat = await src.etat();
  stdout.writeln('Fichier : ${File(cache).lengthSync()} octets, complet=${etat.complet}');
  for (final t in [0, dureeMs ~/ 2, dureeMs - 14000]) {
    final c = Stopwatch()..start();
    final p = await src.pics(debutMs: t, finMs: t + 14000, nombre: 50);
    stdout.writeln('Fenêtre à $t ms : ${c.elapsedMicroseconds} µs, max=${p.reduce((a, b) => a > b ? a : b).toStringAsFixed(2)}');
  }
  // Deuxième lancement : le cache doit être reconnu sans recalcul.
  final c2 = Stopwatch()..start();
  await ExtractionOnde.lancer(
    source: video,
    cheminPics: cache,
    tailleOctets: taille,
    dureeMs: dureeMs,
    extracteur: const ExtracteurFfmpeg(),
  ).terminee;
  stdout.writeln('Relance avec cache : ${c2.elapsedMilliseconds} ms');
}
