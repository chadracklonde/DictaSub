import 'package:material_ui/material_ui.dart';

import '../../theme/jetons.dart';

/// Durée d'une animation courte, ou zéro si l'utilisateur a demandé de
/// réduire les animations.
Duration dureeAnimation(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : Jetons.dureeCourte;

/// Bouton de l'écran principal : zone tactile d'au moins 44 dp, étiquette
/// sémantique, retour visuel à l'appui (encre) et cadre de focus clavier
/// bien visible. Aucun état ne passe par la seule couleur : l'appelant ajoute
/// icône ou texte.
class Touche extends StatefulWidget {
  const Touche({
    super.key,
    required this.enfant,
    required this.surAppui,
    this.libelle,
    this.largeur,
    this.hauteur = Jetons.cibleMin,
    this.fond,
    this.couleurBord = Jetons.bordure,
    this.epaisseurBord = 1,
    this.rayon = Jetons.rayonBouton,
    this.selectionne,
    this.padding = EdgeInsets.zero,
  }) : assert(hauteur >= Jetons.cibleMin);

  final Widget enfant;

  /// `null` : bouton inactif.
  final VoidCallback? surAppui;

  /// Libellé lu par le lecteur d'écran (obligatoire pour une icône seule).
  final String? libelle;
  final double? largeur;
  final double hauteur;
  final Color? fond;
  final Color couleurBord;
  final double epaisseurBord;
  final double rayon;

  /// Pour un bouton à bascule : état coché ou non.
  final bool? selectionne;
  final EdgeInsetsGeometry padding;

  @override
  State<Touche> createState() => _EtatTouche();
}

class _EtatTouche extends State<Touche> {
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final actif = widget.surAppui != null;
    final forme = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(widget.rayon),
      side: BorderSide(
        color: _focus ? Jetons.texte : widget.couleurBord,
        width: _focus ? 2 : widget.epaisseurBord,
      ),
    );
    Widget corps = Material(
      color: widget.fond ?? Colors.transparent,
      shape: forme,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.surAppui,
        onFocusChange: (v) => setState(() => _focus = v),
        customBorder: forme,
        child: Padding(
          padding: widget.padding,
          child: Center(widthFactor: widget.largeur == null ? 1 : null, child: widget.enfant),
        ),
      ),
    );
    corps = ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: Jetons.cibleMin,
        minHeight: widget.hauteur,
        maxHeight: widget.hauteur,
      ),
      child: SizedBox(width: widget.largeur, height: widget.hauteur, child: corps),
    );
    if (!actif) corps = Opacity(opacity: 0.5, child: corps);
    return Semantics(
      button: true,
      enabled: actif,
      toggled: widget.selectionne,
      label: widget.libelle,
      excludeSemantics: widget.libelle != null,
      onTap: widget.surAppui,
      child: corps,
    );
  }
}
