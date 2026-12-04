import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/jetons.dart';

/// Vrai si l'utilisateur a demandé de réduire les animations.
bool animationsReduites(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

Duration dureeAnimation(BuildContext context) =>
    animationsReduites(context) ? Duration.zero : Jetons.dureeCourte;

/// Bouton plein d'action principale : 56 dp, pilule (maquette).
/// [actif] à faux garde le bouton touchable (pour pouvoir expliquer ce qui
/// manque) mais le grise comme dans la maquette.
class BoutonPrincipal extends StatelessWidget {
  const BoutonPrincipal({
    super.key,
    required this.libelle,
    required this.onPressed,
    this.actif = true,
    this.occupe = false,
  });

  final String libelle;
  final VoidCallback? onPressed;
  final bool actif;
  final bool occupe;

  @override
  Widget build(BuildContext context) {
    final fond = actif ? Jetons.accent : Jetons.surfaceHaute;
    final texte = actif ? Jetons.surAccent : Jetons.texteAttenue;
    return Semantics(
      button: true,
      enabled: !occupe,
      child: SizedBox(
        height: Jetons.boutonPrincipal,
        width: double.infinity,
        child: Material(
          color: fond,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: occupe ? null : onPressed,
            child: Center(
              child: occupe
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: texte),
                        ),
                        const SizedBox(width: 10),
                        Text(libelle,
                            style: TextStyle(
                                color: texte,
                                fontSize: 17,
                                fontWeight: FontWeight.w700)),
                      ],
                    )
                  : Text(libelle,
                      style: TextStyle(
                          color: texte,
                          fontSize: 17,
                          fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bouton secondaire à contour : 48 dp, pilule (maquette).
class BoutonSecondaire extends StatelessWidget {
  const BoutonSecondaire({
    super.key,
    required this.libelle,
    required this.onPressed,
  });

  final String libelle;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          shape: const StadiumBorder(),
          side: const BorderSide(color: Jetons.bordure),
        ),
        child: Text(libelle),
      ),
    );
  }
}

/// Bouton-icône carré de 44 dp, avec nom accessible et info-bulle.
class BoutonIcone extends StatelessWidget {
  const BoutonIcone({
    super.key,
    required this.icone,
    required this.libelle,
    required this.onPressed,
    this.avecContour = false,
  });

  final IconData icone;
  final String libelle;
  final VoidCallback? onPressed;
  final bool avecContour;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: libelle,
      child: Semantics(
        button: true,
        label: libelle,
        excludeSemantics: true,
        onTap: onPressed,
        child: SizedBox(
          width: Jetons.cibleMin,
          height: Jetons.cibleMin,
          child: Material(
            color: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Jetons.rayonBouton),
              side: avecContour
                  ? const BorderSide(color: Jetons.bordure)
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: Icon(icone, size: 22, color: Jetons.texte),
            ),
          ),
        ),
      ),
    );
  }
}

/// Barre de progression de la maquette (6 dp). Son texte est porté ailleurs
/// (le pourcentage est écrit) : la barre est décorative pour les lecteurs
/// d'écran.
class BarreProgression extends StatelessWidget {
  const BarreProgression({super.key, required this.valeur});
  final double valeur;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: LayoutBuilder(builder: (context, c) {
        return Stack(children: [
          Container(
            height: 6,
            decoration: BoxDecoration(
              color: Jetons.bordureDouce,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: valeur.clamp(0.0, 1.0)),
            duration: dureeAnimation(context),
            builder: (context, v, _) => Container(
              height: 6,
              width: c.maxWidth * v,
              decoration: BoxDecoration(
                color: Jetons.accent,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ]);
      }),
    );
  }
}

/// Message d'état : confirmation (annoncée par `status`) ou erreur
/// (annoncée par `alert`), avec une icône pour ne pas dépendre de la seule
/// couleur.
class Bandeau extends StatelessWidget {
  const Bandeau({
    super.key,
    required this.texte,
    this.erreur = false,
    this.action,
    this.libelleAction,
  });

  final String texte;
  final bool erreur;
  final VoidCallback? action;
  final String? libelleAction;

  @override
  Widget build(BuildContext context) {
    final couleur = erreur ? Jetons.dangerTexte : Jetons.accent;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1, right: 8),
            child: Icon(
                erreur ? Icons.error_outline : Icons.check_circle_outline,
                size: 18,
                color: couleur),
          ),
          Expanded(
            child: Text(texte,
                style: TextStyle(fontSize: 13, color: couleur, height: 1.3)),
          ),
          if (action != null && libelleAction != null)
            TextButton(
              onPressed: action,
              style: TextButton.styleFrom(
                minimumSize: const Size(Jetons.cibleMin, Jetons.cibleMin),
                foregroundColor: couleur,
              ),
              child: Text(libelleAction!),
            ),
        ],
      ),
    );
  }
}

/// Rectangle à bord pointillé de la zone « Choisir une vidéo » (maquette).
class BordPointille extends CustomPainter {
  const BordPointille(this.couleur, {this.rayon = Jetons.rayonCarte});
  final Color couleur;
  final double rayon;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = couleur
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final rect = RRect.fromRectAndRadius(
        Offset.zero & size, Radius.circular(rayon))
        .deflate(1);
    final path = Path()..addRRect(rect);
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + 8, m.length)), paint);
        d += 13;
      }
    }
  }

  @override
  bool shouldRepaint(BordPointille old) =>
      old.couleur != couleur || old.rayon != rayon;
}

/// Étiquette visible au-dessus d'un champ (maquette : 12 dp, atténuée).
class Etiquette extends StatelessWidget {
  const Etiquette(this.texte, {super.key});
  final String texte;

  @override
  Widget build(BuildContext context) => Text(texte,
      style: const TextStyle(fontSize: 12, color: Jetons.texteAttenue));
}
