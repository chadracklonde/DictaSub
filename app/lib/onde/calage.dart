/// Calage d'une borne sur le silence le plus proche (EF20). Fonctions pures,
/// sans interface ni entrée-sortie.
library;

/// Un silence repéré dans la forme d'onde.
class Silence {
  const Silence(this.debutMs, this.finMs);

  final int debutMs;
  final int finMs;

  int get centreMs => debutMs + (finMs - debutMs) ~/ 2;
  int get dureeMs => finMs - debutMs;

  /// Distance entre l'instant [ms] et le silence (0 si [ms] est dedans).
  int distanceA(int ms) {
    if (ms < debutMs) return debutMs - ms;
    if (ms > finMs) return ms - finMs;
    return 0;
  }

  @override
  bool operator ==(Object other) =>
      other is Silence && other.debutMs == debutMs && other.finMs == finMs;

  @override
  int get hashCode => Object.hash(debutMs, finMs);

  @override
  String toString() => 'Silence($debutMs-$finMs)';
}

/// Repère les silences : suites d'intervalles dont le pic est sous [seuil],
/// d'au moins [dureeMinMs]. [pics] couvre la fenêtre qui commence à
/// [debutFenetreMs], chaque valeur représentant [pasMs] millisecondes.
List<Silence> reperer({
  required List<double> pics,
  required int debutFenetreMs,
  required int pasMs,
  double seuil = 0.1,
  int dureeMinMs = 200,
}) {
  if (pasMs <= 0) throw ArgumentError.value(pasMs, 'pasMs');
  final trouves = <Silence>[];
  int? debut;
  void fermer(int finIndex) {
    final d = debut;
    if (d == null) return;
    final s = Silence(debutFenetreMs + d * pasMs, debutFenetreMs + finIndex * pasMs);
    if (s.dureeMs >= dureeMinMs) trouves.add(s);
    debut = null;
  }

  for (var i = 0; i < pics.length; i++) {
    if (pics[i] < seuil) {
      debut ??= i;
    } else {
      fermer(i);
    }
  }
  fermer(pics.length);
  return trouves;
}

/// Résultat d'un calage : où poser la borne et de combien elle bouge.
class CalageSilence {
  const CalageSilence({required this.positionMs, required this.silence, required this.deplacementMs});

  /// Nouvelle position de la borne : le centre du silence.
  final int positionMs;
  final Silence silence;

  /// Écart signé entre la nouvelle position et la borne de départ.
  final int deplacementMs;

  @override
  String toString() => 'CalageSilence($positionMs, $silence)';
}

/// Propose le silence le plus proche de [bordMs], ou `null` s'il n'y en a pas
/// à moins de [rayonMs]. La borne est posée au centre du silence, pour
/// couper loin de la voix des deux côtés. Si deux silences sont à égale
/// distance, le plus tôt l'emporte.
CalageSilence? proposerCalage({
  required List<double> pics,
  required int debutFenetreMs,
  required int pasMs,
  required int bordMs,
  int rayonMs = 1500,
  double seuil = 0.1,
  int dureeMinMs = 200,
}) {
  final silences = reperer(
    pics: pics,
    debutFenetreMs: debutFenetreMs,
    pasMs: pasMs,
    seuil: seuil,
    dureeMinMs: dureeMinMs,
  );
  Silence? meilleur;
  var distance = 0;
  for (final s in silences) {
    final d = s.distanceA(bordMs);
    if (d > rayonMs) continue;
    if (meilleur == null || d < distance) {
      meilleur = s;
      distance = d;
    }
  }
  if (meilleur == null) return null;
  final position = meilleur.centreMs;
  return CalageSilence(
    positionMs: position,
    silence: meilleur,
    deplacementMs: position - bordMs,
  );
}
