import 'dart:math' as math;
import 'dart:typed_data';

/// Réglages de la coupe des silences en début et fin de clip.
class ParametresDecoupe {
  const ParametresDecoupe({
    this.seuilDb = -45,
    this.seuilMaxDb = -30,
    this.margeSurBruitDb = 10,
    this.fenetre = const Duration(milliseconds: 20),
    this.dureeVoixMin = const Duration(milliseconds: 80),
    this.margeAvant = const Duration(milliseconds: 250),
    this.margeApres = const Duration(milliseconds: 350),
  });

  /// Niveau RMS (dB par rapport au maximum numérique) sous lequel une
  /// fenêtre est considérée comme silencieuse, au minimum.
  final double seuilDb;

  /// Plafond du seuil adaptatif : évite de couper une voix douce quand tout
  /// le clip est parlé.
  final double seuilMaxDb;

  /// Le seuil est relevé à (bruit de fond + cette marge) si le bruit de fond
  /// est plus fort que [seuilDb] ; borné par [seuilMaxDb].
  final double margeSurBruitDb;

  /// Taille des fenêtres d'analyse.
  final Duration fenetre;

  /// Durée minimale de fenêtres « sonores » consécutives pour compter comme
  /// de la voix (ignore un claquement ou un bruit de toucher).
  final Duration dureeVoixMin;

  /// Silence conservé avant la première voix (ne pas couper l'attaque d'un mot).
  final Duration margeAvant;

  /// Silence conservé après la dernière voix (ne pas couper la fin d'un mot).
  final Duration margeApres;
}

/// Résultat de l'analyse : l'intervalle d'échantillons à garder.
class ResultatDecoupe {
  const ResultatDecoupe({
    required this.voixDetectee,
    required this.debut,
    required this.fin,
    required this.totalEchantillons,
    required this.seuilUtiliseDb,
  });

  /// Faux si le clip est entièrement silencieux : rien n'est à couper et
  /// l'appelant doit garder l'original.
  final bool voixDetectee;

  /// Premier échantillon gardé (inclus).
  final int debut;

  /// Dernier échantillon gardé (exclu).
  final int fin;

  final int totalEchantillons;
  final double seuilUtiliseDb;

  int get gardes => fin - debut;
  bool get modifieLeClip =>
      voixDetectee && (debut > 0 || fin < totalEchantillons);
}

/// Niveau RMS d'un bloc, entre 0 et 1 (1 = pleine échelle).
double rmsNormalise(Int16List echantillons, [int debut = 0, int? fin]) {
  final f = fin ?? echantillons.length;
  if (f <= debut) return 0;
  var somme = 0.0;
  for (var i = debut; i < f; i++) {
    final v = echantillons[i] / 32768.0;
    somme += v * v;
  }
  return math.sqrt(somme / (f - debut));
}

double _enDb(double rms) => rms <= 1e-9 ? -180 : 20 * math.log(rms) / math.ln10;

/// Détecte le début et la fin de la voix par énergie RMS fenêtre par fenêtre.
/// Fonction pure : ne modifie pas [echantillons].
ResultatDecoupe analyserSilences(
  Int16List echantillons,
  int frequence, [
  ParametresDecoupe parametres = const ParametresDecoupe(),
]) {
  final total = echantillons.length;
  final taille = math.max(
    1,
    frequence * parametres.fenetre.inMicroseconds ~/ 1000000,
  );
  final nbFenetres = total ~/ taille;
  if (nbFenetres == 0) {
    return ResultatDecoupe(
      voixDetectee: false,
      debut: 0,
      fin: total,
      totalEchantillons: total,
      seuilUtiliseDb: parametres.seuilDb,
    );
  }

  final niveaux = List<double>.generate(
    nbFenetres,
    (i) => _enDb(rmsNormalise(echantillons, i * taille, (i + 1) * taille)),
  );

  // Bruit de fond estimé : 10e centile des niveaux.
  final tries = [...niveaux]..sort();
  final bruit = tries[(nbFenetres * 0.1).floor().clamp(0, nbFenetres - 1)];
  final seuil = math.min(
    parametres.seuilMaxDb,
    math.max(parametres.seuilDb, bruit + parametres.margeSurBruitDb),
  );

  final minFenetres = math.max(
    1,
    (parametres.dureeVoixMin.inMicroseconds / parametres.fenetre.inMicroseconds)
        .ceil(),
  );

  int? premiere;
  int? derniere; // fenêtre incluse
  var serie = 0;
  for (var i = 0; i < nbFenetres; i++) {
    if (niveaux[i] > seuil) {
      serie++;
      if (serie >= minFenetres) {
        premiere ??= i - serie + 1;
        derniere = i;
      }
    } else {
      serie = 0;
    }
  }

  if (premiere == null || derniere == null) {
    return ResultatDecoupe(
      voixDetectee: false,
      debut: 0,
      fin: total,
      totalEchantillons: total,
      seuilUtiliseDb: seuil,
    );
  }

  int enEchantillons(Duration d) => frequence * d.inMicroseconds ~/ 1000000;
  final debut = math.max(
    0,
    premiere * taille - enEchantillons(parametres.margeAvant),
  );
  final fin = math.min(
    total,
    (derniere + 1) * taille + enEchantillons(parametres.margeApres),
  );
  return ResultatDecoupe(
    voixDetectee: true,
    debut: debut,
    fin: fin,
    totalEchantillons: total,
    seuilUtiliseDb: seuil,
  );
}

/// Applique la découpe : retourne une copie des échantillons gardés.
Int16List appliquerDecoupe(Int16List echantillons, ResultatDecoupe resultat) =>
    Int16List.fromList(echantillons.sublist(resultat.debut, resultat.fin));
