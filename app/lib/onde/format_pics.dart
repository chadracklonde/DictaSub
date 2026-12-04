/// Format du fichier de pics de la forme d'onde (EF20). Dart pur, sans
/// Flutter : il tourne aussi dans un isolate et dans les essais en ligne de
/// commande.
///
/// Un fichier de pics résume l'audio d'une vidéo : un octet par fenêtre de
/// [fenetrePicsMsDefaut] ms (180 Ko par heure de vidéo). Il est calculé UNE
/// seule fois, puis relu par morceaux (accès aléatoire) : l'audio entier n'est
/// jamais gardé en mémoire.
///
/// Disposition (petit-boutiste, 40 octets d'en-tête puis un octet par fenêtre) :
///
/// | Octets | Type  | Contenu |
/// |--------|-------|---------|
/// | 0–3    | ASCII | `DSPK` |
/// | 4–5    | u16   | version du format ([versionFormatPics]) |
/// | 6–7    | i16   | plancher en dB (le pic à ce niveau, ou plus faible, vaut 0) |
/// | 8–11   | u32   | durée d'une fenêtre, en ms |
/// | 12–15  | u32   | durée de la vidéo, en ms |
/// | 16–23  | u64   | taille de la vidéo, en octets (invalidation du cache) |
/// | 24–27  | u32   | nombre total de fenêtres |
/// | 28–31  | u32   | nombre de fenêtres prêtes (progression, reprise) |
/// | 32–35  | u32   | état : 0 = partiel, 1 = complet |
/// | 36–39  | u32   | réservé (0) |
library;

import 'dart:math' as math;
import 'dart:typed_data';

const int versionFormatPics = 1;

/// Taille de l'en-tête, en octets.
const int tailleEntetePics = 40;

/// Durée d'une fenêtre : 20 ms (très en dessous des 0,1 s visés au calage).
const int fenetrePicsMsDefaut = 20;

/// Plancher de l'échelle : un pic à -50 dB (ou moins) vaut 0, un pic à
/// 0 dB (pleine échelle) vaut 1. L'échelle en dB suit l'oreille : une voix
/// normale (-30 à -10 dB) donne 0,4 à 0,8, un bruit de pièce (-45 dB) 0,1.
/// Le seuil de silence par défaut de `calage.dart` (0,1) tombe donc vers
/// -45 dB ; à ajuster aux essais sur le terrain.
const int plancherPicsDb = -50;

/// Pleine échelle d'un échantillon 16 bits signé.
const int pleineEchelle16 = 32768;

const List<int> _magie = [0x44, 0x53, 0x50, 0x4B]; // « DSPK »

/// Convertit une crête linéaire (0 à 32768) en octet (0 à 255), en dB.
int quantifierCrete(int crete) {
  if (crete <= 0) return 0;
  final db = 20 * math.log(crete / pleineEchelle16) / math.ln10;
  final v = (db - plancherPicsDb) / -plancherPicsDb;
  if (v <= 0) return 0;
  if (v >= 1) return 255;
  return (v * 255).round();
}

/// Valeur de 0 à 1 d'un octet de pic.
double picEnDecimal(int octet) => octet / 255;

/// En-tête décodé d'un fichier de pics.
class EntetePics {
  const EntetePics({
    required this.fenetreMs,
    required this.dureeMs,
    required this.tailleOctets,
    required this.nombreTotal,
    required this.nombrePrets,
    required this.complet,
    this.version = versionFormatPics,
    this.plancherDb = plancherPicsDb,
  });

  /// En-tête d'une extraction qui commence, pour une vidéo de [dureeMs] ms.
  factory EntetePics.neuf({
    required int dureeMs,
    required int tailleOctets,
    int fenetreMs = fenetrePicsMsDefaut,
  }) =>
      EntetePics(
        fenetreMs: fenetreMs,
        dureeMs: dureeMs,
        tailleOctets: tailleOctets,
        nombreTotal: (dureeMs + fenetreMs - 1) ~/ fenetreMs,
        nombrePrets: 0,
        complet: false,
      );

  final int version;
  final int plancherDb;
  final int fenetreMs;
  final int dureeMs;
  final int tailleOctets;
  final int nombreTotal;
  final int nombrePrets;
  final bool complet;

  /// Durée couverte par les fenêtres prêtes, en ms.
  int get pretJusqueMs => math.min(nombrePrets * fenetreMs, dureeMs);

  EntetePics avec({int? nombrePrets, bool? complet}) => EntetePics(
        version: version,
        plancherDb: plancherDb,
        fenetreMs: fenetreMs,
        dureeMs: dureeMs,
        tailleOctets: tailleOctets,
        nombreTotal: nombreTotal,
        nombrePrets: nombrePrets ?? this.nombrePrets,
        complet: complet ?? this.complet,
      );

  /// Vrai si ce fichier décrit la même vidéo et le même calcul que [autre] :
  /// sinon le cache est périmé (vidéo changée, format ou échelle changés).
  bool memeContenuQue(EntetePics autre) =>
      version == autre.version &&
      plancherDb == autre.plancherDb &&
      fenetreMs == autre.fenetreMs &&
      dureeMs == autre.dureeMs &&
      tailleOctets == autre.tailleOctets &&
      nombreTotal == autre.nombreTotal;

  Uint8List encoder() {
    final b = ByteData(tailleEntetePics);
    for (var i = 0; i < 4; i++) {
      b.setUint8(i, _magie[i]);
    }
    b.setUint16(4, version, Endian.little);
    b.setInt16(6, plancherDb, Endian.little);
    b.setUint32(8, fenetreMs, Endian.little);
    b.setUint32(12, dureeMs, Endian.little);
    b.setUint64(16, tailleOctets, Endian.little);
    b.setUint32(24, nombreTotal, Endian.little);
    b.setUint32(28, nombrePrets, Endian.little);
    b.setUint32(32, complet ? 1 : 0, Endian.little);
    return b.buffer.asUint8List();
  }

  /// Décode un en-tête ; `null` si les octets ne sont pas un fichier de pics
  /// d'une version connue.
  static EntetePics? decoder(Uint8List octets) {
    if (octets.length < tailleEntetePics) return null;
    for (var i = 0; i < 4; i++) {
      if (octets[i] != _magie[i]) return null;
    }
    final b = ByteData.sublistView(octets);
    final version = b.getUint16(4, Endian.little);
    if (version != versionFormatPics) return null;
    final fenetre = b.getUint32(8, Endian.little);
    if (fenetre == 0) return null;
    return EntetePics(
      version: version,
      plancherDb: b.getInt16(6, Endian.little),
      fenetreMs: fenetre,
      dureeMs: b.getUint32(12, Endian.little),
      tailleOctets: b.getUint64(16, Endian.little),
      nombreTotal: b.getUint32(24, Endian.little),
      nombrePrets: b.getUint32(28, Endian.little),
      complet: b.getUint32(32, Endian.little) == 1,
    );
  }
}

/// Chemin du fichier temporaire d'une extraction en cours.
String cheminPartiel(String cheminFinal) => '$cheminFinal.partiel';
