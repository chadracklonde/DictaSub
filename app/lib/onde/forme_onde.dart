import 'package:material_ui/material_ui.dart';

import '../theme/jetons.dart';
import 'fenetre.dart';
import 'format_temps.dart';
import 'source_onde.dart';

/// Forme d'onde d'une fenêtre de 14 s autour du passage (maquette : 50
/// barres, passage encadré, tête de lecture). Les pics viennent d'une
/// [SourceOnde], une fenêtre à la fois : l'audio entier n'est jamais chargé.
class FormeOnde extends StatefulWidget {
  const FormeOnde({
    super.key,
    required this.source,
    required this.positionMs,
    this.debutPassageMs,
    this.finPassageMs,
    this.surPosition,
    this.fenetreMs = 14000,
    this.nombreBarres = 50,
  });

  final SourceOnde source;
  final int positionMs;
  final int? debutPassageMs;
  final int? finPassageMs;

  /// Appelé avec l'instant touché (ms) : l'appelant déplace la lecture.
  final ValueChanged<int>? surPosition;
  final int fenetreMs;
  final int nombreBarres;

  @override
  State<FormeOnde> createState() => _EtatFormeOnde();
}

class _EtatFormeOnde extends State<FormeOnde> {
  static const double _hauteur = 44;
  static const double _largeurBarre = 3;
  static const double _hauteurBarreMin = 4;
  static const double _hauteurBarreMax = 34;
  static const double _bordSelection = 3;
  static const double _largeurTete = 2;

  int? _debut;
  List<double> _pics = const [];
  int _generation = 0;
  Object? _erreur;

  @override
  void initState() {
    super.initState();
    _actualiserFenetre();
  }

  @override
  void didUpdateWidget(FormeOnde ancien) {
    super.didUpdateWidget(ancien);
    _actualiserFenetre(sourceChangee: ancien.source != widget.source);
  }

  void _actualiserFenetre({bool sourceChangee = false}) {
    final nouveau = debutFenetreOnde(
      courante: sourceChangee ? null : _debut,
      fenetreMs: widget.fenetreMs,
      positionMs: widget.positionMs,
      passageDebutMs: widget.debutPassageMs,
    );
    if (nouveau == _debut && !sourceChangee) return;
    _debut = nouveau;
    _charger(nouveau);
  }

  Future<void> _charger(int debut) async {
    final generation = ++_generation;
    try {
      final pics = await widget.source.pics(
        debutMs: debut,
        finMs: debut + widget.fenetreMs,
        nombre: widget.nombreBarres,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _pics = pics;
        _erreur = null;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() => _erreur = e);
    }
  }

  double _fraction(int ms) {
    final debut = _debut ?? 0;
    return ((ms - debut) / widget.fenetreMs).clamp(0.0, 1.0);
  }

  String _libelle() {
    final d = widget.debutPassageMs, f = widget.finPassageMs;
    final passage = (d != null && f != null)
        ? 'Passage sélectionné de ${formaterTemps(d)} à ${formaterTemps(f)}.'
        : 'Aucun passage sélectionné.';
    final etat = _erreur != null ? ' Forme d’onde indisponible.' : '';
    return 'Position ${formaterTemps(widget.positionMs)}. $passage$etat';
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.debutPassageMs, f = widget.finPassageMs;
    final aPassage = d != null && f != null && f > d;
    return Semantics(
      container: true,
      image: true,
      label: 'Forme d’onde avec le passage sélectionné',
      value: _libelle(),
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, c) {
            final largeur = c.maxWidth;
            final gauche = _fraction(aPassage ? d : 0) * largeur;
            final droite = _fraction(aPassage ? f : 0) * largeur;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: widget.surPosition == null
                  ? null
                  : (e) {
                      final ms = (_debut ?? 0) +
                          (e.localPosition.dx / largeur * widget.fenetreMs)
                              .round();
                      widget.surPosition!(ms < 0 ? 0 : ms);
                    },
              child: Container(
                height: _hauteur,
                decoration: BoxDecoration(
                  color: Jetons.surface,
                  borderRadius: BorderRadius.circular(Jetons.rayonPetit),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        key: const ValueKey('barres-onde'),
                        painter: _PeintreBarres(
                          pics: _pics,
                          nombre: widget.nombreBarres,
                          debutFenetreMs: _debut ?? 0,
                          fenetreMs: widget.fenetreMs,
                          debutPassageMs: aPassage ? d : null,
                          finPassageMs: aPassage ? f : null,
                          largeurBarre: _largeurBarre,
                          hauteurMin: _hauteurBarreMin,
                          hauteurMax: _hauteurBarreMax,
                        ),
                      ),
                    ),
                    if (aPassage)
                      Positioned(
                        left: gauche,
                        top: 0,
                        bottom: 0,
                        width: (droite - gauche).clamp(0.0, largeur),
                        child: DecoratedBox(
                          key: const ValueKey('selection-onde'),
                          decoration: BoxDecoration(
                            color: Jetons.accent.withValues(alpha: 0.12),
                            border: const Border.symmetric(
                              vertical: BorderSide(
                                color: Jetons.accent,
                                width: _bordSelection,
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      left: _fraction(widget.positionMs) * largeur,
                      top: 0,
                      bottom: 0,
                      width: _largeurTete,
                      child: const ColoredBox(
                        key: ValueKey('tete-lecture'),
                        color: Jetons.texte,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PeintreBarres extends CustomPainter {
  _PeintreBarres({
    required this.pics,
    required this.nombre,
    required this.debutFenetreMs,
    required this.fenetreMs,
    required this.debutPassageMs,
    required this.finPassageMs,
    required this.largeurBarre,
    required this.hauteurMin,
    required this.hauteurMax,
  });

  final List<double> pics;
  final int nombre;
  final int debutFenetreMs;
  final int fenetreMs;
  final int? debutPassageMs;
  final int? finPassageMs;
  final double largeurBarre;
  final double hauteurMin;
  final double hauteurMax;

  @override
  void paint(Canvas canvas, Size size) {
    final actif = Paint()..color = Jetons.accent;
    final inactif = Paint()..color = Jetons.ondeInactive;
    final n = pics.length;
    if (n == 0) return;
    // Barres réparties sur toute la largeur (espace entre les barres).
    final libre = size.width - n * largeurBarre;
    final ecart = n > 1 ? libre / (n - 1) : 0.0;
    for (var i = 0; i < n; i++) {
      final h = hauteurMin + pics[i].clamp(0.0, 1.0) * (hauteurMax - hauteurMin);
      final x = i * (largeurBarre + ecart);
      final t = debutFenetreMs + (i + 0.5) * fenetreMs / n;
      final dedans = debutPassageMs != null &&
          t >= debutPassageMs! &&
          t <= finPassageMs!;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, (size.height - h) / 2, largeurBarre, h),
          const Radius.circular(2),
        ),
        dedans ? actif : inactif,
      );
    }
  }

  @override
  bool shouldRepaint(_PeintreBarres o) =>
      o.pics != pics ||
      o.debutPassageMs != debutPassageMs ||
      o.finPassageMs != finPassageMs ||
      o.debutFenetreMs != debutFenetreMs;
}
