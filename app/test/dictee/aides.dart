import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dictasub/dictee/enregistreur.dart';

/// Un passage du signal de test.
class Passage {
  const Passage.silence(this.secondes, {this.bruit = 0.002})
    : voix = false,
      amplitude = 0;
  const Passage.voix(this.secondes, {this.amplitude = 0.3, this.bruit = 0.002})
    : voix = true;

  final double secondes;
  final bool voix;
  final double amplitude;
  final double bruit;
}

/// Génère un signal : la voix est simulée par trois tonalités avec une
/// enveloppe douce, les silences par un bruit léger.
Int16List genererSignal(
  List<Passage> passages, {
  int frequence = 16000,
  int graine = 7,
}) {
  final hasard = math.Random(graine);
  final sortie = <int>[];
  for (final p in passages) {
    final n = (p.secondes * frequence).round();
    for (var i = 0; i < n; i++) {
      final t = i / frequence;
      var v = (hasard.nextDouble() * 2 - 1) * p.bruit;
      if (p.voix) {
        final env = math.min(1.0, math.min(i, n - i) / (0.01 * frequence));
        v +=
            env *
            p.amplitude *
            (math.sin(2 * math.pi * 220 * t) * 0.5 +
                math.sin(2 * math.pi * 440 * t) * 0.3 +
                math.sin(2 * math.pi * 880 * t) * 0.2);
      }
      sortie.add((v * 32767).round().clamp(-32768, 32767));
    }
  }
  return Int16List.fromList(sortie);
}

Uint8List enOctets(Int16List e) =>
    e.buffer.asUint8List(e.offsetInBytes, e.length * 2);

/// Enregistreur simulé : on y injecte des blocs PCM à la main.
class EnregistreurSimule implements Enregistreur {
  bool permission = true;
  Object? echecDemarrage;
  int demarrages = 0;
  int arrets = 0;
  StreamController<Uint8List>? _flux;
  final _interruptions = StreamController<InterruptionEnregistreur>.broadcast();

  @override
  Future<bool> permissionAccordee({bool demander = true}) async => permission;

  @override
  Future<Stream<Uint8List>> demarrer() async {
    if (echecDemarrage != null) throw echecDemarrage!;
    demarrages++;
    final flux = StreamController<Uint8List>();
    _flux = flux;
    // Ce qui a été « dit » avant que le micro soit prêt est livré au départ.
    for (final b in _enAttente) {
      flux.add(b);
    }
    _enAttente.clear();
    return flux.stream;
  }

  /// Envoie de l'audio comme le ferait le micro.
  void emettre(Uint8List octets) {
    final f = _flux;
    if (f == null) {
      _enAttente.add(octets);
    } else {
      f.add(octets);
    }
  }

  final _enAttente = <Uint8List>[];

  void emettreErreur(Object e) => _flux?.addError(e);

  void interrompre(InterruptionEnregistreur i) => _interruptions.add(i);

  @override
  Future<void> arreter() async {
    arrets++;
    final f = _flux;
    _flux = null;
    await f?.close();
  }

  @override
  Stream<InterruptionEnregistreur> get interruptions => _interruptions.stream;

  @override
  Future<void> liberer() async {}
}
