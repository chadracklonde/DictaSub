import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:media_kit/media_kit.dart';

/// Mémoire résidente du processus en Mo (Linux et Android : /proc).
/// Renvoie null si la mesure n'est pas disponible sur la plateforme.
double? memoireResidenteMo() {
  try {
    final lignes = File('/proc/self/status').readAsLinesSync();
    final ligne = lignes.firstWhere((l) => l.startsWith('VmRSS:'));
    final ko = int.parse(RegExp(r'\d+').firstMatch(ligne)!.group(0)!);
    return ko / 1024;
  } catch (_) {
    return null;
  }
}

/// Banc d'essai reproductible du lecteur : ouverture, lecture continue puis
/// sauts de position. Chaque étape est écrite en une ligne JSON (préfixe
/// `ESSAI `) pour pouvoir être relevée dans les journaux.
class BancEssai {
  BancEssai(this.player, {this.graine = 42, this.nbSauts = 30});

  final Player player;
  final int graine;
  final int nbSauts;

  final List<Map<String, Object?>> resultats = [];

  void _noter(Map<String, Object?> m) {
    m['rss_mo'] = memoireResidenteMo()?.toStringAsFixed(1);
    resultats.add(m);
    // ignore: avoid_print
    print('ESSAI ${jsonEncode(m)}');
  }

  Future<void> executer(String chemin) async {
    final taille = File(chemin).lengthSync();
    _noter({'etape': 'depart', 'fichier': chemin, 'taille_mo': taille / 1048576});

    // Version et configuration de libmpv/FFmpeg (utile pour la licence).
    final p = player.platform;
    if (p is NativePlayer) {
      final infos = <String, Object?>{'etape': 'infos_libmpv'};
      for (final k in ['mpv-version', 'ffmpeg-version', 'mpv-configuration']) {
        try {
          infos[k] = await p.getProperty(k);
        } catch (e) {
          infos[k] = 'indisponible';
        }
      }
      _noter(infos);
    }

    // Ouverture : on mesure jusqu'à la connaissance de la durée.
    final chrono = Stopwatch()..start();
    final duree = Completer<Duration>();
    final abo = player.stream.duration.listen((d) {
      if (d > Duration.zero && !duree.isCompleted) duree.complete(d);
    });
    await player.open(Media(chemin), play: false);
    final d = await duree.future.timeout(const Duration(seconds: 60));
    await abo.cancel();
    _noter({
      'etape': 'ouverture',
      'duree_s': d.inSeconds,
      'delai_ms': chrono.elapsedMilliseconds,
    });

    // Lecture continue pendant 15 s.
    final rssAvant = memoireResidenteMo();
    await player.play();
    await Future<void>.delayed(const Duration(seconds: 15));
    final posLue = player.state.position;
    _noter({
      'etape': 'lecture_15s',
      'position_s': posLue.inSeconds,
      'rss_avant_mo': rssAvant?.toStringAsFixed(1),
    });

    // Sauts de position pseudo-aléatoires (graine fixe : reproductible).
    final alea = Random(graine);
    final delais = <int>[];
    var echecs = 0;
    for (var i = 0; i < nbSauts; i++) {
      final cible = Duration(
          milliseconds: (alea.nextDouble() * (d.inMilliseconds - 10000)).round());
      final t = Stopwatch()..start();
      final arrive = Completer<void>();
      final s = player.stream.position.listen((p) {
        // mpv annonce la cible dès la commande de saut : on attend que la
        // lecture ait réellement repris (0,5 s de vidéo décodée après la cible).
        final ecart = p - cible;
        if (ecart >= const Duration(milliseconds: 500) &&
            ecart < const Duration(seconds: 5) &&
            !arrive.isCompleted) {
          arrive.complete();
        }
      });
      await player.seek(cible);
      try {
        await arrive.future.timeout(const Duration(seconds: 10));
        delais.add(t.elapsedMilliseconds);
      } on TimeoutException {
        echecs++;
      }
      await s.cancel();
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    delais.sort();
    int pct(double p) => delais.isEmpty ? -1 : delais[((delais.length - 1) * p).round()];
    _noter({
      'etape': 'sauts',
      'nb': nbSauts,
      'echecs': echecs,
      'mediane_ms': pct(0.5),
      'p95_ms': pct(0.95),
      'max_ms': delais.isEmpty ? -1 : delais.last,
    });

    // Lecture accélérée (16x) pendant 120 s : environ 32 min de vidéo
    // parcourues, pour voir si la mémoire monte avec la durée lue.
    await player.seek(Duration.zero);
    await player.setRate(16);
    final echantillons = <String>[];
    for (var i = 0; i < 4; i++) {
      await Future<void>.delayed(const Duration(seconds: 30));
      echantillons.add(memoireResidenteMo()?.toStringAsFixed(0) ?? '?');
    }
    _noter({
      'etape': 'lecture_16x_120s',
      'position_s': player.state.position.inSeconds,
      'rss_toutes_30s_mo': echantillons,
    });
    await player.setRate(1);

    // Saut tout près de la fin, puis retour au début.
    await player.seek(d - const Duration(seconds: 20));
    await Future<void>.delayed(const Duration(seconds: 3));
    await player.seek(Duration.zero);
    await Future<void>.delayed(const Duration(seconds: 2));
    _noter({'etape': 'fin', 'position_s': player.state.position.inSeconds});
  }
}
