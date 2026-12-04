import 'dart:typed_data';

import 'package:flutter/services.dart';

import 'extracteur_pics.dart';

/// Extracteur Android : MediaExtractor + MediaCodec côté Kotlin
/// (`android/.../onde/OndeAndroid.kt`), sans FFmpeg. Accepte un chemin ou une
/// URI `content://`.
///
/// NON VÉRIFIÉ SUR APPAREIL : ni compilé ni exécuté dans l'environnement de
/// développement (pas de SDK Android). Protocole d'essai : docs/forme-onde.md.
class ExtracteurAndroid implements ExtracteurPics {
  const ExtracteurAndroid();

  static const EventChannel _canal = EventChannel('dev.dictasub/onde');

  /// Le canal de plateforme vit sur l'isolate principal ; le décodage lourd,
  /// lui, tourne sur un fil natif.
  @override
  bool get fonctionneDansIsolate => false;

  @override
  Stream<Uint16List> extraire({
    required String source,
    required int fenetreMs,
    required int depuisFenetre,
    required int dureeMs,
  }) {
    return _canal.receiveBroadcastStream(<String, Object>{
      'source': source,
      'fenetreMs': fenetreMs,
      'depuisFenetre': depuisFenetre,
    }).map((dynamic octets) => decoderPaquet(octets as Uint8List));
  }

  /// uint16 petit-boutiste -> crêtes. Public pour être testé sans appareil.
  static Uint16List decoderPaquet(Uint8List octets) {
    final v = ByteData.sublistView(octets);
    final n = octets.length ~/ 2;
    final sortie = Uint16List(n);
    for (var i = 0; i < n; i++) {
      sortie[i] = v.getUint16(2 * i, Endian.little);
    }
    return sortie;
  }
}
