import 'dart:io';
import 'dart:math' as math;

import 'format_pics.dart';
import 'source_onde.dart';

/// Avancement de l'extraction, relu dans l'en-tête du fichier de pics.
class EtatOnde {
  const EtatOnde({required this.pretJusqueMs, required this.dureeMs, required this.complet});

  /// Les pics sont prêts de 0 à cet instant ; au-delà l'onde est plate.
  final int pretJusqueMs;
  final int dureeMs;
  final bool complet;

  static const EtatOnde absent = EtatOnde(pretJusqueMs: 0, dureeMs: 0, complet: false);
}

/// [SourceOnde] qui lit un fichier de pics (voir `format_pics.dart`) : accès
/// aléatoire, seule la fenêtre demandée est lue (quelques centaines d'octets).
/// Lit le fichier final, ou à défaut le fichier partiel d'une extraction en
/// cours : l'onde est alors plate au-delà de [EtatOnde.pretJusqueMs].
class SourceOndeFichier implements SourceOnde {
  SourceOndeFichier(this.cheminFinal);

  final String cheminFinal;

  /// Avancement actuel (lit l'en-tête).
  Future<EtatOnde> etat() async {
    for (final chemin in [cheminFinal, cheminPartiel(cheminFinal)]) {
      final f = await _ouvrir(chemin);
      if (f == null) continue;
      try {
        final e = EntetePics.decoder(await f.read(tailleEntetePics));
        if (e != null) {
          return EtatOnde(
            pretJusqueMs: e.pretJusqueMs,
            dureeMs: e.dureeMs,
            complet: e.complet,
          );
        }
      } finally {
        await f.close();
      }
    }
    return EtatOnde.absent;
  }

  Future<RandomAccessFile?> _ouvrir(String chemin) async {
    try {
      return await File(chemin).open();
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<List<double>> pics({
    required int debutMs,
    required int finMs,
    required int nombre,
  }) async {
    verifierFenetre(debutMs, finMs, nombre);
    final sortie = List<double>.filled(nombre, 0);
    // Le fichier final peut apparaître (renommage) entre deux essais.
    for (final chemin in [cheminFinal, cheminPartiel(cheminFinal)]) {
      final f = await _ouvrir(chemin);
      if (f == null) continue;
      try {
        final e = EntetePics.decoder(await f.read(tailleEntetePics));
        if (e == null) continue;
        await _remplir(f, e, debutMs, finMs, sortie);
        return sortie;
      } finally {
        await f.close();
      }
    }
    return sortie; // pas encore de fichier : onde plate
  }

  Future<void> _remplir(
    RandomAccessFile f,
    EntetePics e,
    int debutMs,
    int finMs,
    List<double> sortie,
  ) async {
    final nombre = sortie.length;
    final longueur = await f.length();
    final disponibles = math.min(
      math.min(e.nombrePrets, e.nombreTotal),
      math.max(0, longueur - tailleEntetePics),
    );
    final pas = (finMs - debutMs) / nombre;
    // Plage de fenêtres à lire, d'un seul bloc.
    final w0 = math.max(0, (debutMs / e.fenetreMs).floor());
    final w1 = math.min(disponibles, (finMs / e.fenetreMs).ceil());
    if (w1 <= w0) return;
    await f.setPosition(tailleEntetePics + w0);
    final octets = await f.read(w1 - w0);
    for (var i = 0; i < nombre; i++) {
      final a = (debutMs + i * pas) / e.fenetreMs;
      final b = (debutMs + (i + 1) * pas) / e.fenetreMs;
      var d = a.floor();
      var g = b.ceil();
      if (g <= d) g = d + 1; // intervalle plus fin qu'une fenêtre
      d = math.max(d, w0);
      g = math.min(g, w0 + octets.length);
      var pic = 0;
      for (var w = d; w < g; w++) {
        final v = octets[w - w0];
        if (v > pic) pic = v;
      }
      sortie[i] = picEnDecimal(pic);
    }
  }
}
