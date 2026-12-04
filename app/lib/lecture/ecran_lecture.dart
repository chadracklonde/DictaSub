import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'controleur_lecture.dart';
import 'format.dart';
import 'lecteur_media_kit.dart';
import 'selecteur_video.dart';

/// Taille minimale (dp) des boutons tactiles (EF21).
const double tailleBoutonMin = 56;

/// Écran de lecture : importer une vidéo, lire, pause, avancer, reculer,
/// rejouer le dernier passage. Raccourcis sur ordinateur : espace (lecture /
/// pause), flèches gauche et droite (pas court), Maj + flèches (pas long),
/// R (rejouer).
///
/// Si [controleur] est fourni, l'appelant le garde (pour le suivi
/// d'horodatage) ; sinon l'écran crée et libère son propre contrôleur
/// media_kit.
class EcranLecture extends StatefulWidget {
  const EcranLecture({super.key, this.controleur, this.selecteur});

  final ControleurLecture? controleur;
  final SelecteurVideo? selecteur;

  @override
  State<EcranLecture> createState() => _EtatEcranLecture();
}

class _EtatEcranLecture extends State<EcranLecture> {
  late final ControleurLecture _c;
  late final bool _possede;
  late final SelecteurVideo _selecteur;
  String? _nom;
  bool _enChoix = false;

  @override
  void initState() {
    super.initState();
    _possede = widget.controleur == null;
    _c = widget.controleur ?? creerControleurMediaKit();
    _selecteur = widget.selecteur ?? const SelecteurFilePicker();
    _c.addListener(_rafraichir);
  }

  @override
  void dispose() {
    _c.removeListener(_rafraichir);
    if (_possede) _c.dispose();
    super.dispose();
  }

  void _rafraichir() {
    if (mounted) setState(() {});
  }

  Future<void> _importer() async {
    if (_enChoix) return;
    setState(() => _enChoix = true);
    try {
      final v = await _selecteur.choisir();
      if (v == null || !mounted) return;
      _nom = v.nom;
      await _c.ouvrir(v.source);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Impossible de choisir la vidéo : $e'),
        ));
      }
    } finally {
      if (mounted) setState(() => _enChoix = false);
    }
  }

  Future<void> _reglages() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (_) => _FeuilleReglages(controleur: _c),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pret = _c.ouvert;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): _c.basculer,
        const SingleActivator(LogicalKeyboardKey.arrowLeft): _c.reculerCourt,
        const SingleActivator(LogicalKeyboardKey.arrowRight): _c.avancerCourt,
        const SingleActivator(LogicalKeyboardKey.arrowLeft, shift: true):
            _c.reculerLong,
        const SingleActivator(LogicalKeyboardKey.arrowRight, shift: true):
            _c.avancerLong,
        const SingleActivator(LogicalKeyboardKey.keyR): _c.rejouer,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('DictaSub – lecture'),
            actions: [
              IconButton(
                key: const Key('bouton_reglages'),
                tooltip: 'Réglages des pas et du rejeu',
                icon: const Icon(Icons.tune),
                onPressed: _reglages,
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ColoredBox(
                    color: Colors.black,
                    child: Center(
                      child: pret
                          ? AspectRatio(
                              aspectRatio: 16 / 9,
                              child: _c.lecteur.construireVideo(context),
                            )
                          : _Accueil(
                              nom: _nom,
                              enOuverture: _c.enOuverture,
                            ),
                    ),
                  ),
                ),
                if (_c.erreur != null) _BandeauErreur(message: _c.erreur!),
                _Curseur(controleur: _c),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                  child: _Boutons(
                    controleur: _c,
                    surImporter: _enChoix ? null : _importer,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Accueil extends StatelessWidget {
  const _Accueil({required this.nom, required this.enOuverture});
  final String? nom;
  final bool enOuverture;

  @override
  Widget build(BuildContext context) {
    final style = const TextStyle(color: Colors.white70, fontSize: 16);
    if (enOuverture) {
      return Text('Ouverture de ${nom ?? 'la vidéo'}…', style: style);
    }
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Text(
        'Importez une vidéo de l\'appareil pour commencer.',
        style: style,
        textAlign: TextAlign.center,
      ),
    );
  }
}

class _BandeauErreur extends StatelessWidget {
  const _BandeauErreur({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    return Container(
      key: const Key('bandeau_erreur'),
      width: double.infinity,
      color: couleurs.errorContainer,
      padding: const EdgeInsets.all(12),
      child: Text(message, style: TextStyle(color: couleurs.onErrorContainer)),
    );
  }
}

class _Curseur extends StatelessWidget {
  const _Curseur({required this.controleur});
  final ControleurLecture controleur;

  @override
  Widget build(BuildContext context) {
    final duree = controleur.dureeMs;
    final actif = controleur.ouvert && duree > 0;
    final valeur =
        controleur.positionMs.clamp(0, duree > 0 ? duree : 1).toDouble();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          Text(formaterPosition(controleur.positionMs),
              key: const Key('texte_position')),
          Expanded(
            // Exclu du focus : les flèches pilotent le saut, pas le curseur.
            child: ExcludeFocus(
              child: Slider(
                key: const Key('curseur_position'),
                value: valeur,
                max: duree > 0 ? duree.toDouble() : 1,
                onChanged: actif ? (v) => controleur.allerA(v.round()) : null,
              ),
            ),
          ),
          Text(formaterPosition(duree), key: const Key('texte_duree')),
        ],
      ),
    );
  }
}

class _Boutons extends StatelessWidget {
  const _Boutons({required this.controleur, required this.surImporter});
  final ControleurLecture controleur;
  final VoidCallback? surImporter;

  @override
  Widget build(BuildContext context) {
    final c = controleur;
    final pret = c.ouvert;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        _Bouton(
          cle: 'bouton_importer',
          icone: Icons.video_library,
          texte: 'Importer',
          infobulle: 'Importer une vidéo de l\'appareil',
          action: surImporter,
        ),
        _Bouton(
          cle: 'bouton_reculer_long',
          icone: Icons.replay_10,
          texte: '−${c.pasLongS} s',
          infobulle: 'Reculer de ${c.pasLongS} s (Maj + flèche gauche)',
          action: pret ? c.reculerLong : null,
        ),
        _Bouton(
          cle: 'bouton_reculer_court',
          icone: Icons.fast_rewind,
          texte: '−${c.pasCourtS} s',
          infobulle: 'Reculer de ${c.pasCourtS} s (flèche gauche)',
          action: pret ? c.reculerCourt : null,
        ),
        _Bouton(
          cle: 'bouton_lecture',
          icone: c.enLecture ? Icons.pause : Icons.play_arrow,
          texte: c.enLecture ? 'Pause' : 'Lecture',
          infobulle: 'Lecture ou pause (espace)',
          action: pret ? c.basculer : null,
          principal: true,
        ),
        _Bouton(
          cle: 'bouton_avancer_court',
          icone: Icons.fast_forward,
          texte: '+${c.pasCourtS} s',
          infobulle: 'Avancer de ${c.pasCourtS} s (flèche droite)',
          action: pret ? c.avancerCourt : null,
        ),
        _Bouton(
          cle: 'bouton_avancer_long',
          icone: Icons.forward_10,
          texte: '+${c.pasLongS} s',
          infobulle: 'Avancer de ${c.pasLongS} s (Maj + flèche droite)',
          action: pret ? c.avancerLong : null,
        ),
        _Bouton(
          cle: 'bouton_rejouer',
          icone: Icons.replay,
          texte: 'Rejouer ${c.rejeuS} s',
          infobulle: 'Rejouer les ${c.rejeuS} dernières secondes (R)',
          action: pret ? c.rejouer : null,
        ),
      ],
    );
  }
}

class _Bouton extends StatelessWidget {
  const _Bouton({
    required this.cle,
    required this.icone,
    required this.texte,
    required this.infobulle,
    required this.action,
    this.principal = false,
  });

  final String cle;
  final IconData icone;
  final String texte;
  final String infobulle;
  final VoidCallback? action;
  final bool principal;

  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(
          Size(tailleBoutonMin, tailleBoutonMin)),
    );
    final bouton = principal
        ? FilledButton.icon(
            key: Key(cle), onPressed: action, style: style,
            icon: Icon(icone), label: Text(texte))
        : FilledButton.tonalIcon(
            key: Key(cle), onPressed: action, style: style,
            icon: Icon(icone), label: Text(texte));
    return Tooltip(message: infobulle, child: bouton);
  }
}

class _FeuilleReglages extends StatefulWidget {
  const _FeuilleReglages({required this.controleur});
  final ControleurLecture controleur;

  @override
  State<_FeuilleReglages> createState() => _EtatFeuilleReglages();
}

class _EtatFeuilleReglages extends State<_FeuilleReglages> {
  static const _courts = [1, 2, 3, 5, 10, 15];
  static const _longs = [10, 15, 20, 30, 60];
  static const _rejeux = [3, 5, 10, 15, 20, 30];

  @override
  Widget build(BuildContext context) {
    final c = widget.controleur;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Réglages de lecture',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            _ligne('Pas court', 'reglage_pas_court', _courts, c.pasCourtS,
                (v) => c.reglerPas(courtS: v)),
            _ligne('Pas long', 'reglage_pas_long', _longs, c.pasLongS,
                (v) => c.reglerPas(longS: v)),
            _ligne('Rejeu du dernier passage', 'reglage_rejeu', _rejeux,
                c.rejeuS, (v) => c.reglerPas(rejeuS: v)),
          ],
        ),
      ),
    );
  }

  Widget _ligne(String titre, String cle, List<int> valeurs, int courante,
      void Function(int) change) {
    final options = {...valeurs, courante}.toList()..sort();
    return Row(
      children: [
        Expanded(child: Text(titre)),
        DropdownButton<int>(
          key: Key(cle),
          value: courante,
          items: [
            for (final v in options)
              DropdownMenuItem(value: v, child: Text('$v s')),
          ],
          onChanged: (v) {
            if (v == null) return;
            change(v);
            setState(() {});
          },
        ),
      ],
    );
  }
}
