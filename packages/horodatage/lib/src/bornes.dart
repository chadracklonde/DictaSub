part of '../horodatage.dart';

/// Intervalle de temps en millisecondes, début inclus, fin exclue.
/// Toujours non vide : `finMs > debutMs`.
class Bornes {
  Bornes(this.debutMs, this.finMs) {
    if (debutMs < 0) {
      throw ArgumentError.value(debutMs, 'debutMs', 'ne peut pas être négatif');
    }
    if (finMs <= debutMs) {
      throw ArgumentError.value(
          finMs, 'finMs', 'doit être supérieur au début ($debutMs)');
    }
  }

  final int debutMs;
  final int finMs;

  int get dureeMs => finMs - debutMs;

  /// Vrai si les deux intervalles se recouvrent sur une durée non nulle.
  /// Deux intervalles qui se touchent (fin = début) ne se chevauchent pas.
  bool chevauche(Bornes autre) =>
      debutMs < autre.finMs && autre.debutMs < finMs;

  /// Vrai si [autre] est entièrement dans ces bornes.
  bool contient(Bornes autre) =>
      debutMs <= autre.debutMs && autre.finMs <= finMs;

  @override
  bool operator ==(Object other) =>
      other is Bornes && other.debutMs == debutMs && other.finMs == finMs;

  @override
  int get hashCode => Object.hash(debutMs, finMs);

  @override
  String toString() => 'Bornes($debutMs-$finMs ms)';
}

/// Un sous-titre déjà posé, vu par le suivi : son identifiant et ses bornes.
/// L'appelant le construit à partir de son propre modèle (par exemple
/// `SousTitre.id`, `debutMs`, `finMs`).
class SegmentExistant {
  const SegmentExistant(this.id, this.bornes);

  final String id;
  final Bornes bornes;

  @override
  bool operator ==(Object other) =>
      other is SegmentExistant && other.id == id && other.bornes == bornes;

  @override
  int get hashCode => Object.hash(id, bornes);

  @override
  String toString() => 'SegmentExistant($id, $bornes)';
}

/// Retire [aRetirer] de [base] et renvoie les morceaux restants, triés.
List<Bornes> _soustraire(Bornes base, Iterable<Bornes> aRetirer) {
  var morceaux = <Bornes>[base];
  for (final r in aRetirer) {
    final suite = <Bornes>[];
    for (final m in morceaux) {
      if (!m.chevauche(r)) {
        suite.add(m);
        continue;
      }
      if (m.debutMs < r.debutMs) suite.add(Bornes(m.debutMs, r.debutMs));
      if (r.finMs < m.finMs) suite.add(Bornes(r.finMs, m.finMs));
    }
    morceaux = suite;
  }
  morceaux.sort((a, b) => a.debutMs.compareTo(b.debutMs));
  return morceaux;
}
