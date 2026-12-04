import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// Audio synthétique connu : tonalités à 440 Hz sur les intervalles
/// [tonalitesMs] (début, fin), silence numérique ailleurs.
Int16List pcmSynthetique({
  required int dureeMs,
  required List<(int, int)> tonalitesMs,
  int frequence = 8000,
  double amplitude = 0.3,
}) {
  final n = dureeMs * frequence ~/ 1000;
  final pcm = Int16List(n);
  for (final (d, f) in tonalitesMs) {
    final a = d * frequence ~/ 1000, b = math.min(n, f * frequence ~/ 1000);
    for (var i = a; i < b; i++) {
      pcm[i] = (math.sin(2 * math.pi * 440 * i / frequence) * amplitude * 32767).round();
    }
  }
  return pcm;
}

/// Écrit un WAV mono 16 bits.
void ecrireWav(String chemin, Int16List pcm, {int frequence = 8000}) {
  final donnees = pcm.buffer.asUint8List(pcm.offsetInBytes, pcm.lengthInBytes);
  final b = ByteData(44);
  void txt(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      b.setUint8(o + i, s.codeUnitAt(i));
    }
  }

  txt(0, 'RIFF');
  b.setUint32(4, 36 + donnees.length, Endian.little);
  txt(8, 'WAVEfmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 1, Endian.little);
  b.setUint32(24, frequence, Endian.little);
  b.setUint32(28, frequence * 2, Endian.little);
  b.setUint16(32, 2, Endian.little);
  b.setUint16(34, 16, Endian.little);
  txt(36, 'data');
  b.setUint32(40, donnees.length, Endian.little);
  File(chemin).writeAsBytesSync([...b.buffer.asUint8List(), ...donnees]);
}

/// Tonalités de la piste d'essai : silences de 500 ms centrés sur 3250,
/// 6600 et 9500 ms (+ silence final).
const List<(int, int)> tonalitesEssai = [
  (1000, 3000),
  (3500, 6100),
  (7100, 9000),
  (10000, 11800),
];
const int dureeEssaiMs = 13000;

bool ffmpegDisponible() {
  try {
    return Process.runSync('ffmpeg', ['-version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}
