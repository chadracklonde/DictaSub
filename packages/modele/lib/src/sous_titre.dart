/// Un sous-titre. Les temps sont en millisecondes et viennent du passage écouté,
/// jamais de la dictée. Corriger ou redicter le texte ne change pas les temps.
class SousTitre {
  const SousTitre({
    required this.id,
    required this.debutMs,
    required this.finMs,
    required this.texte,
    this.clipAudio,
  }) : assert(debutMs >= 0),
       assert(finMs >= debutMs);

  final String id;
  final int debutMs;
  final int finMs;
  final String texte;

  /// Chemin relatif du clip audio dicté, gardé avec le projet.
  final String? clipAudio;

  int get dureeMs => finMs - debutMs;

  SousTitre avecTexte(String nouveau) =>
      SousTitre(id: id, debutMs: debutMs, finMs: finMs, texte: nouveau, clipAudio: clipAudio);

  SousTitre avecTemps({int? debutMs, int? finMs}) => SousTitre(
        id: id,
        debutMs: debutMs ?? this.debutMs,
        finMs: finMs ?? this.finMs,
        texte: texte,
        clipAudio: clipAudio,
      );

  SousTitre avecClip(String? clip) =>
      SousTitre(id: id, debutMs: debutMs, finMs: finMs, texte: texte, clipAudio: clip);

  @override
  bool operator ==(Object o) =>
      o is SousTitre && o.id == id && o.debutMs == debutMs && o.finMs == finMs &&
      o.texte == texte && o.clipAudio == clipAudio;

  @override
  int get hashCode => Object.hash(id, debutMs, finMs, texte, clipAudio);

  @override
  String toString() => 'SousTitre($id, $debutMs-$finMs, "$texte")';
}
