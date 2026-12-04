import 'dart:math' as math;

import 'source_onde.dart';

/// Source simulée : une « parole » déterministe, faite de phrases de 2 à 4 s
/// séparées de silences de 0,5 s, sans aucun audio. Sert aux tests et aux
/// démonstrations ; elle n'alloue que le résultat demandé.
class SourceOndeSimulee implements SourceOnde {
  const SourceOndeSimulee({this.dureeMs = 3600000, this.graine = 11});

  /// Durée du média simulé ; au-delà, l'onde est plate.
  final int dureeMs;
  final int graine;

  /// Cycle de 4 s : 3,5 s de parole puis 0,5 s de silence.
  static const int cycleMs = 4000;
  static const int silenceMs = 500;

  /// Vrai si l'instant [ms] tombe dans un des silences simulés.
  static bool estSilence(int ms) => ms % cycleMs >= cycleMs - silenceMs;

  double _amplitude(int ms) {
    if (ms < 0 || ms >= dureeMs || estSilence(ms)) return 0;
    // Pseudo-bruit stable : même valeur à chaque appel pour un même instant.
    final h = ((ms ~/ 60) * 2654435761 + graine * 40503) & 0xFFFF;
    final base = 0.25 + 0.75 * (h / 0xFFFF);
    final enveloppe =
        0.6 + 0.4 * math.sin((ms % cycleMs) / (cycleMs - silenceMs) * math.pi);
    return (base * enveloppe).clamp(0.0, 1.0);
  }

  @override
  Future<List<double>> pics({
    required int debutMs,
    required int finMs,
    required int nombre,
  }) async {
    verifierFenetre(debutMs, finMs, nombre);
    final pas = (finMs - debutMs) / nombre;
    final sortie = List<double>.filled(nombre, 0);
    for (var i = 0; i < nombre; i++) {
      final a = debutMs + (i * pas).round();
      final b = debutMs + ((i + 1) * pas).round();
      // Le pic d'un intervalle est le maximum d'échantillons répartis dedans.
      var pic = 0.0;
      final echantillons = math.max(1, math.min(8, (b - a) ~/ 20));
      for (var k = 0; k < echantillons; k++) {
        final t = a + ((b - a) * k / echantillons).floor();
        pic = math.max(pic, _amplitude(t));
      }
      sortie[i] = pic;
    }
    return sortie;
  }
}
