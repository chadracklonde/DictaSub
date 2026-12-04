/// Événements de lecture destinés au suivi d'horodatage
/// (`packages/horodatage`, classe `SuiviSegment`).
///
/// La distinction clé : [Lecture] est une avance normale de la lecture ;
/// [Saut] est un déplacement voulu (curseur, avance/recul, rejeu). Un saut
/// n'est jamais annoncé comme une lecture, même si la position qui suit
/// l'est.
sealed class EvenementLecture {
  const EvenementLecture();
}

/// La lecture est arrivée à la position [positionMs] en jouant normalement.
class Lecture extends EvenementLecture {
  const Lecture(this.positionMs);
  final int positionMs;
  @override
  String toString() => 'Lecture($positionMs)';
}

/// La vidéo a été mise en pause.
class MisEnPause extends EvenementLecture {
  const MisEnPause();
  @override
  String toString() => 'MisEnPause';
}

/// La lecture a repris après une pause.
class Reprise extends EvenementLecture {
  const Reprise();
  @override
  String toString() => 'Reprise';
}

/// Déplacement voulu vers [positionMs].
class Saut extends EvenementLecture {
  const Saut(this.positionMs);
  final int positionMs;
  @override
  String toString() => 'Saut($positionMs)';
}
