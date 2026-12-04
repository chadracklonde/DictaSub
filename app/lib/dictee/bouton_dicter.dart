import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'controleur_dictee.dart';
import 'machine_bouton.dart';

/// Taille minimale (dp) de la zone tactile du bouton Dicter.
const double tailleMinimaleBouton = 72;

/// Gros bouton Dicter avec choix du mode (maintenir ou appuyer puis réappuyer),
/// durée écoulée et niveau sonore.
class BoutonDicter extends StatefulWidget {
  const BoutonDicter({
    super.key,
    required this.controleur,
    this.taille = 88,
    this.afficherChoixMode = true,
  }) : assert(taille >= tailleMinimaleBouton);

  final ControleurDictee controleur;

  /// Diamètre du bouton, au moins [tailleMinimaleBouton].
  final double taille;

  final bool afficherChoixMode;

  @override
  State<BoutonDicter> createState() => _EtatBoutonDicter();
}

class _EtatBoutonDicter extends State<BoutonDicter>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState etat) {
    // « inactive » est ignoré : il survient aussi pendant la fenêtre
    // d'autorisation du micro. Les appels sont traités par l'enregistreur.
    if (etat == AppLifecycleState.paused ||
        etat == AppLifecycleState.hidden ||
        etat == AppLifecycleState.detached) {
      widget.controleur.perteFocus();
    }
  }

  static String _formaterDuree(Duration d) {
    final minutes = d.inMinutes.toString().padLeft(2, '0');
    final secondes = (d.inSeconds % 60).toString().padLeft(2, '0');
    final dixiemes = (d.inMilliseconds % 1000) ~/ 100;
    return '$minutes:$secondes,$dixiemes';
  }

  String _libelle(EtatDictee etat, ModeDictee mode) => switch (etat) {
    EtatDictee.enregistrement =>
      mode == ModeDictee.maintenir
          ? 'Enregistrement : relâchez pour terminer'
          : 'Enregistrement : touchez pour terminer',
    EtatDictee.sauvegarde => 'Sauvegarde du clip…',
    EtatDictee.erreur => 'Erreur',
    EtatDictee.inactif =>
      mode == ModeDictee.maintenir
          ? 'Maintenez pour dicter'
          : 'Touchez pour dicter',
  };

  @override
  Widget build(BuildContext context) {
    final c = widget.controleur;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final theme = Theme.of(context);
        final etat = c.etat;
        final enregistre = etat == EtatDictee.enregistrement;
        final occupe = etat == EtatDictee.sauvegarde;
        final couleur = enregistre
            ? Colors.red.shade700
            : occupe
            ? theme.colorScheme.outline
            : etat == EtatDictee.erreur
            ? theme.colorScheme.error
            : theme.colorScheme.primary;
        final halo = widget.taille + 36;
        final libelle = _libelle(etat, c.mode);

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              button: true,
              label: 'Dicter',
              value: libelle,
              onTap: c.activationAccessible,
              excludeSemantics: true,
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (_) {
                  HapticFeedback.mediumImpact();
                  c.appuiDebut();
                },
                onPointerUp: (_) => c.appuiFin(),
                onPointerCancel: (_) => c.appuiAnnule(),
                child: SizedBox(
                  key: const ValueKey('zone-bouton-dicter'),
                  width: halo,
                  height: halo,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Halo proportionnel au niveau sonore.
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 90),
                        width: widget.taille + 36 * (enregistre ? c.niveau : 0),
                        height:
                            widget.taille + 36 * (enregistre ? c.niveau : 0),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: couleur.withValues(alpha: 0.2),
                        ),
                      ),
                      Container(
                        key: const ValueKey('bouton-dicter'),
                        width: widget.taille,
                        height: widget.taille,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: couleur,
                        ),
                        child: occupe
                            ? const Padding(
                                padding: EdgeInsets.all(26),
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 3,
                                ),
                              )
                            : Icon(
                                enregistre ? Icons.stop : Icons.mic,
                                color: Colors.white,
                                size: widget.taille * 0.45,
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _formaterDuree(c.duree),
              key: const ValueKey('duree-dictee'),
              style: theme.textTheme.titleMedium,
            ),
            Text(libelle, textAlign: TextAlign.center),
            if (c.message != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  c.message!,
                  key: const ValueKey('message-dictee'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            if (widget.afficherChoixMode) ...[
              const SizedBox(height: 12),
              SegmentedButton<ModeDictee>(
                key: const ValueKey('choix-mode'),
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: ModeDictee.maintenir,
                    label: Text('Maintenir'),
                    icon: Icon(Icons.touch_app),
                  ),
                  ButtonSegment(
                    value: ModeDictee.basculer,
                    label: Text('Appuyer'),
                    icon: Icon(Icons.radio_button_checked),
                  ),
                ],
                selected: {c.mode},
                // Le mode ne change pas pendant un enregistrement.
                onSelectionChanged: (enregistre || occupe)
                    ? null
                    : (s) => c.changerMode(s.first),
              ),
            ],
          ],
        );
      },
    );
  }
}
