import 'package:material_ui/material_ui.dart';

import '../../theme/jetons.dart';
import 'composants.dart';

enum EtatZoneVideo { aucune, analyse, choisie, erreur }

/// Grande zone de choix d'une vidéo (maquette : bord pointillé accent,
/// 104 dp). Quatre états : rien, lecture en cours, choisie, erreur.
class ZoneVideo extends StatelessWidget {
  const ZoneVideo({
    super.key,
    required this.etat,
    required this.titre,
    required this.indication,
    required this.onTap,
  });

  final EtatZoneVideo etat;
  final String titre;
  final String indication;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final erreur = etat == EtatZoneVideo.erreur;
    final couleurBord = erreur ? Jetons.dangerTexte : Jetons.accent;
    final analyse = etat == EtatZoneVideo.analyse;
    return Semantics(
      button: true,
      label: '$titre. $indication',
      excludeSemantics: true,
      liveRegion: erreur || analyse,
      onTap: analyse ? null : onTap,
      child: CustomPaint(
        foregroundPainter: BordPointille(couleurBord),
        child: Material(
          color: Jetons.surface,
          borderRadius: BorderRadius.circular(Jetons.rayonCarte),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: analyse ? null : onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 104),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (analyse)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5)),
                      )
                    else if (erreur)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 6),
                        child: Icon(Icons.error_outline,
                            size: 22, color: Jetons.dangerTexte),
                      ),
                    Text(titre,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color:
                                erreur ? Jetons.dangerTexte : Jetons.texte)),
                    const SizedBox(height: 6),
                    Text(indication,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 12, color: Jetons.texteAttenue)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
