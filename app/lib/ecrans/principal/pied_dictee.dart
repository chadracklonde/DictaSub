import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../dictee/machine_bouton.dart';
import '../../onde/format_temps.dart';
import '../../theme/jetons.dart';
import 'controleur_principal.dart';
import 'touche.dart';

/// Bas de l'écran : choix du mode du bouton Dicter, bouton Dicter, ligne
/// d'aide (maquette : 164 dp de haut).
class PiedDictee extends StatefulWidget {
  const PiedDictee({super.key, required this.controleur});

  final ControleurPrincipal controleur;

  @override
  State<PiedDictee> createState() => _EtatPiedDictee();
}

class _EtatPiedDictee extends State<PiedDictee> with WidgetsBindingObserver {
  bool _focus = false;

  ControleurPrincipal get c => widget.controleur;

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
    // Passer en arrière-plan arrête proprement la dictée (l'audio est gardé).
    if (etat == AppLifecycleState.paused ||
        etat == AppLifecycleState.hidden ||
        etat == AppLifecycleState.detached) {
      c.dictee.perteFocus();
    }
  }

  bool get _bloque => c.demande != null || c.enSauvegarde;

  String _libelle() {
    if (c.enSauvegarde) return 'Sauvegarde…';
    if (c.enRegistrement) {
      return c.modeDictee == ModeDictee.maintenir && !c.dicteeManuelle
          ? 'Relâcher pour terminer'
          : 'Arrêter';
    }
    return c.cible != null ? 'Redicter' : 'Dicter';
  }

  String _aide() {
    final p = c.passage;
    final plage = p == null
        ? 'aucun passage écouté'
        : formaterPlage(p.debutMs, p.finMs);
    if (c.enRegistrement) {
      return 'Dictée ${formaterTemps(c.dictee.duree.inMilliseconds)} · '
          'passage $plage';
    }
    if (c.demande != null) return 'Répondez à la question ci-dessus.';
    return 'Passage $plage';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enregistre = c.enRegistrement;
    final duree = dureeAnimation(context);
    final fond = enregistre ? Jetons.enregistrement : Jetons.accent;
    final texte = enregistre ? Jetons.surEnregistrement : Jetons.surAccent;
    final libelle = _libelle();
    return Container(
      height: 164,
      padding: const EdgeInsets.fromLTRB(
        Jetons.marge,
        Jetons.marge * 2 / 3,
        Jetons.marge,
        Jetons.marge - 1,
      ),
      decoration: const BoxDecoration(
        color: Jetons.panneau,
        border: Border(top: BorderSide(color: Jetons.bordureDouce)),
      ),
      child: Column(
        children: [
          Semantics(
            container: true,
            label: 'Mode du bouton Dicter',
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: Jetons.surfaceHaute,
                borderRadius: BorderRadius.circular(Jetons.rayonBouton),
              ),
              child: Row(
                children: [
                  for (final m in const [
                    (ModeDictee.maintenir, 'Maintenir pour parler'),
                    (ModeDictee.basculer, 'Appuyer / réappuyer'),
                  ])
                    Expanded(child: _segment(theme, m.$1, m.$2, enregistre)),
                ],
              ),
            ),
          ),
          const SizedBox(height: Jetons.marge * 2 / 3),
          Semantics(
            button: true,
            enabled: !_bloque,
            label: 'Dicter',
            value: libelle,
            onTap: _bloque ? null : c.dictee.activationAccessible,
            excludeSemantics: true,
            child: FocusableActionDetector(
              enabled: !_bloque,
              onShowFocusHighlight: (v) => setState(() => _focus = v),
              actions: {
                ActivateIntent: CallbackAction<ActivateIntent>(
                  onInvoke: (_) {
                    c.dictee.activationAccessible();
                    return null;
                  },
                ),
              },
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _bloque
                    ? null
                    : (_) {
                        HapticFeedback.mediumImpact();
                        c.dictee.appuiDebut();
                      },
                onPointerUp: _bloque ? null : (_) => c.dictee.appuiFin(),
                onPointerCancel: _bloque ? null : (_) => c.dictee.appuiAnnule(),
                child: AnimatedContainer(
                  key: const ValueKey('bouton-dicter'),
                  duration: duree,
                  height: Jetons.boutonDicter,
                  decoration: BoxDecoration(
                    color: _bloque && !enregistre ? Jetons.surfaceHaute : fond,
                    borderRadius: BorderRadius.circular(Jetons.boutonDicter / 2),
                    border: _focus
                        ? Border.all(color: Jetons.texte, width: 3)
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (c.enSauvegarde)
                        SizedBox(
                          width: Jetons.margeLarge * 2,
                          height: Jetons.margeLarge * 2,
                          child: const CircularProgressIndicator(strokeWidth: 3),
                        )
                      else
                        Icon(
                          enregistre ? Icons.stop_rounded : Icons.mic,
                          size: Jetons.margeLarge * 2,
                          color: _bloque && !enregistre ? Jetons.texte : texte,
                        ),
                      const SizedBox(width: Jetons.marge),
                      Flexible(
                        child: Text(
                          libelle,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium!.copyWith(
                            fontWeight: FontWeight.w700,
                            color: _bloque && !enregistre ? Jetons.texte : texte,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: Jetons.marge / 3),
          Semantics(
            liveRegion: true,
            child: Text(
              _aide(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  Widget _segment(ThemeData theme, ModeDictee mode, String nom, bool enregistre) {
    final on = c.modeDictee == mode;
    return Touche(
      libelle: nom,
      selectionne: on,
      rayon: Jetons.rayonChamp,
      couleurBord: Colors.transparent,
      fond: on ? Jetons.accent : Colors.transparent,
      surAppui: enregistre ? null : () => c.dictee.changerMode(mode),
      enfant: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (on) ...[
            Icon(Icons.check, size: Jetons.margeLarge, color: Jetons.surAccent),
            const SizedBox(width: Jetons.marge / 3),
          ],
          Flexible(
            child: Text(
              nom,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall!.copyWith(
                fontWeight: FontWeight.w600,
                color: on ? Jetons.surAccent : Jetons.texte,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
