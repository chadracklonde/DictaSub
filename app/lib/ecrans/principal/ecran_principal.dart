import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../onde/boucle.dart';
import '../../onde/forme_onde.dart';
import '../../onde/format_temps.dart';
import '../../theme/jetons.dart';
import 'controleur_principal.dart';
import 'pied_dictee.dart';
import 'touche.dart';
import 'transcripteur.dart';
import 'zone_liste.dart';

/// Mesures de la maquette `Main.dc.html` (390 × 844) pour les zones fixes.
abstract final class _Zones {
  static const double barreTitre = 52;
  static const double video = 176;
  static const double transport = 52;
  static const double onde = 96;
  static const double pied = 164;
  static const double listeMin = 160;
  static const double total = barreTitre + video + transport + onde + pied + listeMin;
}

/// Écran principal « Écouter et dicter » (maquette `Main.dc.html`).
///
/// Tout passe par le [ControleurPrincipal] fourni : lecture, dictée,
/// transcription et forme d'onde sont injectables, donc simulables.
class EcranPrincipal extends StatelessWidget {
  const EcranPrincipal({
    super.key,
    required this.controleur,
    this.surExporter,
    this.surCorrigerComplet,
    this.surRetour,
  });

  /// Accès à l'écran Corriger complet depuis le panneau de correction.
  final void Function(String id)? surCorrigerComplet;

  /// Retour à la liste des projets (flèche de la barre de titre).
  final VoidCallback? surRetour;

  final ControleurPrincipal controleur;

  /// Appelé avec `SRT` ou `VTT` quand l'utilisateur choisit un format dans le
  /// menu Exporter. Sans lui, l'écran annonce un export simulé.
  final void Function(String format)? surExporter;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Jetons.fond,
      body: SafeArea(
        child: _Raccourcis(
          controleur: controleur,
          enfant: LayoutBuilder(
            builder: (context, contraintes) {
              final h = contraintes.maxHeight < _Zones.total
                  ? _Zones.total
                  : contraintes.maxHeight;
              return SingleChildScrollView(
                child: SizedBox(
                  height: h,
                  child: _Corps(
                    controleur: controleur,
                    surExporter: surExporter,
                    surCorrigerComplet: surCorrigerComplet,
                    surRetour: surRetour,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Raccourcis clavier (EF21) : espace lecture/pause, flèches ±5 s, Maj+flèches
/// ±10 s, E écouter le passage, L boucle, V vitesse, D dicter/arrêter.
/// Inactifs pendant la saisie d'un texte.
class _Raccourcis extends StatelessWidget {
  const _Raccourcis({required this.controleur, required this.enfant});

  final ControleurPrincipal controleur;
  final Widget enfant;

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        final focus = FocusManager.instance.primaryFocus;
        if (focus?.context?.findAncestorWidgetOfExactType<EditableText>() != null) {
          return KeyEventResult.ignored;
        }
        final c = controleur;
        final maj = HardwareKeyboard.instance.isShiftPressed;
        final k = event.logicalKey;
        if (k == LogicalKeyboardKey.space) {
          c.basculerLecture();
        } else if (k == LogicalKeyboardKey.arrowRight) {
          maj ? c.lecture.avancerLong() : c.lecture.avancerCourt();
        } else if (k == LogicalKeyboardKey.arrowLeft) {
          maj ? c.lecture.reculerLong() : c.lecture.reculerCourt();
        } else if (k == LogicalKeyboardKey.keyE) {
          c.ecouterPassage();
        } else if (k == LogicalKeyboardKey.keyL) {
          c.basculerBoucle();
        } else if (k == LogicalKeyboardKey.keyV) {
          c.changerVitesse();
        } else if (k == LogicalKeyboardKey.keyD) {
          c.dictee.activationAccessible();
        } else {
          return KeyEventResult.ignored;
        }
        return KeyEventResult.handled;
      },
      child: enfant,
    );
  }
}

class _Corps extends StatefulWidget {
  const _Corps({
    required this.controleur,
    required this.surExporter,
    this.surCorrigerComplet,
    this.surRetour,
  });

  final void Function(String id)? surCorrigerComplet;
  final VoidCallback? surRetour;

  final ControleurPrincipal controleur;
  final void Function(String format)? surExporter;

  @override
  State<_Corps> createState() => _EtatCorps();
}

class _EtatCorps extends State<_Corps> {
  bool _menuExport = false;

  ControleurPrincipal get c => widget.controleur;

  void _exporter(String format) {
    setState(() => _menuExport = false);
    final f = widget.surExporter;
    if (f != null) {
      f(format);
    } else {
      c.annoncer('Export $format prêt (simulation)');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final p = c.passage;
        return Stack(
          children: [
            Column(
              children: [
                SizedBox(
                  height: _Zones.barreTitre,
                  child: _BarreTitre(
                    controleur: c,
                    menuOuvert: _menuExport,
                    surExport: () => setState(() => _menuExport = !_menuExport),
                    surRetour: widget.surRetour,
                  ),
                ),
                SizedBox(height: _Zones.video, child: _ZoneVideo(controleur: c)),
                SizedBox(height: _Zones.transport, child: _Transport(controleur: c)),
                SizedBox(
                  height: _Zones.onde,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Jetons.marge),
                    child: Column(
                      children: [
                        FormeOnde(
                          source: c.onde,
                          positionMs: c.lecture.positionMs,
                          debutPassageMs: p?.debutMs,
                          finPassageMs: p?.finMs,
                          surPosition: c.allerA,
                        ),
                        const SizedBox(height: Jetons.marge / 3),
                        Row(
                          children: [
                            Expanded(child: _Borne(controleur: c, debut: true)),
                            const SizedBox(width: Jetons.marge),
                            Expanded(child: _Borne(controleur: c, debut: false)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ZoneListe(
                    controleur: c,
                    surCorrigerComplet: widget.surCorrigerComplet,
                  ),
                ),
                PiedDictee(controleur: c),
              ],
            ),
            if (_menuExport) ...[
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _menuExport = false),
                  child: const SizedBox.expand(),
                ),
              ),
              Positioned(
                top: _Zones.barreTitre,
                right: Jetons.marge,
                width: 180,
                child: Container(
                  key: const ValueKey('menu-export'),
                  padding: const EdgeInsets.all(Jetons.marge / 2),
                  decoration: BoxDecoration(
                    color: Jetons.surfaceHaute,
                    borderRadius: BorderRadius.circular(Jetons.rayonBouton),
                    border: Border.all(color: Jetons.bordure),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final f in const ['SRT', 'VTT'])
                        Touche(
                          libelle: 'Exporter au format $f',
                          rayon: Jetons.rayonChamp,
                          couleurBord: Colors.transparent,
                          surAppui: () => _exporter(f),
                          padding: const EdgeInsets.symmetric(horizontal: Jetons.rayonChamp),
                          enfant: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Fichier $f',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _BarreTitre extends StatelessWidget {
  const _BarreTitre({
    required this.controleur,
    required this.menuOuvert,
    required this.surExport,
    this.surRetour,
  });

  final ControleurPrincipal controleur;
  final bool menuOuvert;
  final VoidCallback surExport;
  final VoidCallback? surRetour;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = controleur;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Jetons.marge),
      child: Row(
        children: [
          if (surRetour != null)
            Touche(
              libelle: 'Retour aux projets',
              largeur: Jetons.cibleMin,
              surAppui: surRetour,
              couleurBord: Colors.transparent,
              enfant: const Icon(Icons.arrow_back, size: Jetons.margeLarge + 4),
            ),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                c.titre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
          _IndicateurReseau(connexion: c.connexion),
          Touche(
            libelle: 'Annuler la dernière action',
            largeur: Jetons.cibleMin,
            surAppui: c.peutAnnuler ? c.annuler : null,
            couleurBord: Colors.transparent,
            enfant: const Icon(Icons.undo, size: Jetons.margeLarge + 4),
          ),
          const SizedBox(width: Jetons.marge / 3),
          Semantics(
            expanded: menuOuvert,
            child: Touche(
              libelle: 'Exporter',
              fond: Jetons.surface,
              surAppui: surExport,
              padding: const EdgeInsets.symmetric(horizontal: Jetons.marge),
              enfant: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.file_upload_outlined, size: Jetons.margeLarge),
                  const SizedBox(width: Jetons.marge / 2),
                  Text(
                    'Exporter',
                    style: theme.textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// État de la transcription : texte et pastille pleine (en ligne) ou vide
/// (hors ligne). Un toucher simule le changement quand la connexion est
/// simulée.
class _IndicateurReseau extends StatelessWidget {
  const _IndicateurReseau({required this.connexion});

  final EtatConnexion? connexion;

  @override
  Widget build(BuildContext context) {
    final cx = connexion;
    if (cx == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: cx,
      builder: (context, enLigne, _) {
        final etat = enLigne ? 'En ligne' : 'Hors ligne';
        final simulee = cx is ConnexionSimulee;
        final contenu = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: Jetons.marge * 2 / 3,
              height: Jetons.marge * 2 / 3,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: enLigne ? Jetons.accent : Colors.transparent,
                border: Border.all(color: Jetons.accent, width: 2),
              ),
            ),
            const SizedBox(width: Jetons.marge / 2),
            Text(etat, style: theme.textTheme.bodySmall),
          ],
        );
        if (!simulee) {
          return Semantics(
            label: 'Transcription : $etat',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Jetons.marge * 5 / 6),
              child: contenu,
            ),
          );
        }
        return Touche(
          libelle: '$etat, toucher pour simuler un changement',
          couleurBord: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: Jetons.marge * 5 / 6),
          surAppui: cx.basculer,
          enfant: contenu,
        );
      },
    );
  }
}

class _ZoneVideo extends StatelessWidget {
  const _ZoneVideo({required this.controleur});

  final ControleurPrincipal controleur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = controleur;
    final ouvert = c.lecture.ouvert;
    final sous = c.sousTitreA(c.lecture.positionMs);
    final etat = c.lecture.enLecture ? 'lecture' : 'en pause';
    return Semantics(
      container: true,
      label: ouvert ? 'Vidéo, $etat' : 'Vidéo non ouverte',
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (ouvert)
            ColoredBox(color: Jetons.fond, child: c.lecture.lecteur.construireVideo(context))
          else
            Container(
              color: Jetons.surface,
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.movie_outlined, size: Jetons.margeLarge * 2, color: Jetons.texteAttenue),
                  const SizedBox(height: Jetons.marge / 2),
                  Text('Zone vidéo · $etat', style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          if (c.enRegistrement)
            Positioned(
              top: Jetons.marge * 5 / 6,
              left: Jetons.marge,
              child: Semantics(
                liveRegion: true,
                child: Container(
                  key: const ValueKey('badge-enregistrement'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: Jetons.marge,
                    vertical: Jetons.marge / 2,
                  ),
                  decoration: BoxDecoration(
                    color: Jetons.fond,
                    borderRadius: BorderRadius.circular(Jetons.rayonPilule),
                    border: Border.all(color: Jetons.enregistrement),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: Jetons.marge,
                        height: Jetons.marge,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Jetons.enregistrement,
                          border: Border.all(
                            color: Jetons.enregistrement.withValues(alpha: 0.3),
                            width: 3,
                          ),
                        ),
                      ),
                      const SizedBox(width: Jetons.marge * 2 / 3),
                      Text(
                        'Enregistrement · vidéo en pause',
                        style: theme.textTheme.bodySmall!.copyWith(
                          color: Jetons.texte,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (sous != null && !c.enRegistrement && sous.texte.isNotEmpty)
            Positioned(
              left: Jetons.margeLarge + 4,
              right: Jetons.margeLarge + 4,
              bottom: Jetons.marge * 2 / 3,
              child: Center(
                child: Container(
                  key: const ValueKey('sous-titre-affiche'),
                  padding: const EdgeInsets.symmetric(horizontal: Jetons.marge / 2),
                  color: Jetons.fond,
                  child: Text(
                    sous.texte,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Transport extends StatelessWidget {
  const _Transport({required this.controleur});

  final ControleurPrincipal controleur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = controleur;
    final lit = c.lecture.enLecture;
    final bloque = c.enRegistrement;
    final gris = bloque ? null : c.basculerLecture;
    final boucle = c.enBoucle;
    const ecart = SizedBox(width: Jetons.marge / 2);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Jetons.marge),
      child: Row(
        children: [
          Touche(
            libelle: lit ? 'Pause' : 'Lecture',
            largeur: Jetons.cibleMin + 4,
            fond: Jetons.surfaceHaute,
            couleurBord: Jetons.surfaceHaute,
            surAppui: gris,
            enfant: Icon(lit ? Icons.pause : Icons.play_arrow, size: Jetons.margeLarge + 4),
          ),
          ecart,
          Expanded(
            child: Semantics(
              label:
                  'Position ${formaterTemps(c.lecture.positionMs)} sur ${formaterDuree(c.lecture.dureeMs)}',
              excludeSemantics: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text.rich(
                  TextSpan(
                    text: formaterTemps(c.lecture.positionMs),
                    children: [
                      TextSpan(
                        text: ' / ${formaterDuree(c.lecture.dureeMs)}',
                        style: const TextStyle(color: Jetons.texteAttenue),
                      ),
                    ],
                  ),
                  style: theme.textTheme.bodyMedium!.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
          ecart,
          Touche(
            libelle: 'Écouter le passage',
            surAppui: bloque ? null : c.ecouterPassage,
            padding: const EdgeInsets.symmetric(horizontal: Jetons.marge * 5 / 6),
            enfant: Text('Écouter', style: theme.textTheme.bodySmall!.copyWith(color: Jetons.texte)),
          ),
          ecart,
          Touche(
            libelle: 'Boucle du segment',
            selectionne: boucle,
            largeur: Jetons.cibleMin,
            fond: boucle ? Jetons.accent.withValues(alpha: 0.16) : null,
            couleurBord: boucle ? Jetons.accent : Jetons.bordure,
            epaisseurBord: boucle ? 2 : 1,
            surAppui: bloque ? null : c.basculerBoucle,
            enfant: Icon(
              boucle ? Icons.repeat_on : Icons.repeat,
              size: Jetons.margeLarge + 4,
              color: boucle ? Jetons.accent : Jetons.texteAttenue,
            ),
          ),
          ecart,
          Touche(
            libelle: 'Changer la vitesse de lecture, actuellement ${libelleVitesse(c.vitesse)}',
            largeur: Jetons.cibleMin + 4,
            surAppui: c.changerVitesse,
            enfant: Text(
              libelleVitesse(c.vitesse),
              style: theme.textTheme.bodySmall!.copyWith(
                color: Jetons.texte,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Réglage d'une borne : − 0,1 s, valeur (un toucher cale sur le silence le
/// plus proche), + 0,1 s.
class _Borne extends StatelessWidget {
  const _Borne({required this.controleur, required this.debut});

  final ControleurPrincipal controleur;
  final bool debut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = controleur;
    final nom = debut ? 'Début' : 'Fin';
    final p = c.passage;
    final valeur = p == null ? '—' : formaterTemps(debut ? p.debutMs : p.finMs);
    final bloque = c.enRegistrement;
    Widget bouton(String signe, int delta, String sens) => Touche(
      libelle: '$nom $sens 0,1 seconde',
      largeur: Jetons.cibleMin,
      couleurBord: Colors.transparent,
      rayon: Jetons.rayonChamp,
      surAppui: bloque ? null : () => c.deplacerBorne(debut: debut, deltaMs: delta),
      enfant: Text(signe, style: theme.textTheme.titleLarge),
    );
    return Container(
      decoration: BoxDecoration(
        color: Jetons.surface,
        borderRadius: BorderRadius.circular(Jetons.rayonChamp),
      ),
      child: Row(
        children: [
          bouton('−', -ControleurPrincipal.pasBorneMs, 'moins'),
          Expanded(
            child: Touche(
              libelle: '$nom $valeur. Toucher pour caler sur le silence le plus proche',
              couleurBord: Colors.transparent,
              rayon: Jetons.rayonPetit,
              surAppui: bloque || p == null ? null : () => c.caler(debut: debut),
              enfant: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(nom, style: theme.textTheme.bodySmall),
                  Text(
                    valeur,
                    style: theme.textTheme.bodySmall!.copyWith(
                      color: Jetons.texte,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
          bouton('+', ControleurPrincipal.pasBorneMs, 'plus'),
        ],
      ),
    );
  }
}
