import 'package:dictasub/dictee/bouton_dicter.dart';
import 'package:dictasub/theme/jetons.dart';
import 'package:edition/edition.dart';
import 'package:lisibilite/lisibilite.dart';
import 'package:material_ui/material_ui.dart';
import 'package:modele/modele.dart';

import 'controleur_corriger.dart';
import 'format_temps.dart';

/// Écran « Corriger un sous-titre » (maquette `Corriger.dc.html`).
///
/// Dépendances injectées : le [controleur] (qui porte l'édition, le
/// transcripteur et le contrôleur de dictée) et, pour la zone vidéo, un
/// constructeur de widget. La navigation passe par [surRetour]. L'appelant
/// possède le contrôleur et le libère.
class EcranCorriger extends StatefulWidget {
  const EcranCorriger({
    super.key,
    required this.controleur,
    this.surRetour,
    this.zoneVideo,
  });

  final ControleurCorriger controleur;

  /// Retour à l'écran précédent. Le texte en cours est enregistré avant.
  final VoidCallback? surRetour;

  /// Zone vidéo de 150 dp ; un substitut est affiché par défaut.
  final WidgetBuilder? zoneVideo;

  @override
  State<EcranCorriger> createState() => _EtatEcranCorriger();
}

class _EtatEcranCorriger extends State<EcranCorriger> {
  late final TextEditingController _texte;
  final FocusNode _focus = FocusNode();

  ControleurCorriger get _c => widget.controleur;

  @override
  void initState() {
    super.initState();
    _texte = TextEditingController(text: _c.brouillon);
    _c.addListener(_synchroniser);
    _focus.addListener(() {
      if (!_focus.hasFocus) _c.validerBrouillon();
    });
  }

  /// Après annuler / rétablir, le champ reprend le texte du document.
  void _synchroniser() {
    if (_texte.text != _c.brouillon) {
      _texte.value = TextEditingValue(
        text: _c.brouillon,
        selection: TextSelection.collapsed(offset: _c.brouillon.length),
      );
    }
  }

  @override
  void dispose() {
    // Fermer l'écran ne perd pas le texte saisi.
    _c.validerBrouillon(silencieux: true);
    _c.removeListener(_synchroniser);
    _texte.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _retour() {
    _c.validerBrouillon();
    widget.surRetour?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Jetons.fond,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _c,
          builder: (context, _) => Column(
            children: [
              _EnTete(controleur: _c, surRetour: _retour),
              SizedBox(
                height: 150,
                child:
                    widget.zoneVideo?.call(context) ?? const _ZoneVideoSubstitut(),
              ),
              Expanded(child: _Corps(controleur: _c, texte: _texte, focus: _focus)),
              _BarreActions(controleur: _c),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------- en-tête

/// Bouton-icône de 44 dp, nommé pour les lecteurs d'écran et par une
/// info-bulle.
class _BoutonIcone extends StatelessWidget {
  const _BoutonIcone({
    required this.cle,
    required this.libelle,
    required this.onPressed,
    required this.icon,
  });
  final Key cle;
  final String libelle;
  final VoidCallback onPressed;
  final Icon icon;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: libelle,
    excludeSemantics: true,
    child: IconButton(
      key: cle,
      tooltip: libelle,
      constraints: const BoxConstraints.tightFor(
        width: Jetons.cibleMin,
        height: Jetons.cibleMin,
      ),
      onPressed: onPressed,
      icon: icon,
    ),
  );
}

class _EnTete extends StatelessWidget {
  const _EnTete({required this.controleur, required this.surRetour});
  final ControleurCorriger controleur;
  final VoidCallback surRetour;

  @override
  Widget build(BuildContext context) {
    final c = controleur;
    return SizedBox(
      height: 60,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Jetons.marge),
        child: Row(
          children: [
            _BoutonIcone(
              cle: const ValueKey('retour'),
              libelle: 'Retour',
              onPressed: surRetour,
              icon: const Icon(Icons.arrow_back),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  'Corriger',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            if (c.peutRetablir)
              _BoutonIcone(
                cle: const ValueKey('retablir'),
                libelle: 'Rétablir',
                onPressed: c.retablir,
                icon: const Icon(Icons.redo),
              ),
            const SizedBox(width: 4),
            OutlinedButton(
              key: const ValueKey('annuler'),
              onPressed: c.peutAnnuler ? c.annuler : null,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                disabledForegroundColor: Jetons.texteAttenue,
                side: BorderSide(
                  color: c.peutAnnuler ? Jetons.bordure : Jetons.bordureDouce,
                ),
              ),
              child: const Text('Annuler l’action'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoneVideoSubstitut extends StatelessWidget {
  const _ZoneVideoSubstitut();

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: Jetons.surface,
    child: Center(
      child: Text(
        'Zone vidéo (substitut)',
        style: TextStyle(color: Jetons.texteAttenue, fontSize: 13),
      ),
    ),
  );
}

// -------------------------------------------------------------------- corps

class _Corps extends StatelessWidget {
  const _Corps({
    required this.controleur,
    required this.texte,
    required this.focus,
  });
  final ControleurCorriger controleur;
  final TextEditingController texte;
  final FocusNode focus;

  @override
  Widget build(BuildContext context) {
    final c = controleur;
    final enfants = <Widget>[];
    switch (c.phase) {
      case PhaseCorriger.edition:
        enfants.addAll([
          _Bornes(controleur: c),
          const Text(
            'Texte du sous-titre',
            style: TextStyle(fontSize: 12, color: Jetons.texteAttenue),
          ),
          Semantics(
            label: 'Texte du sous-titre',
            textField: true,
            child: TextField(
              key: const ValueKey('champ-texte'),
              controller: texte,
              focusNode: focus,
              minLines: 4,
              maxLines: 4,
              onChanged: c.modifierBrouillon,
              style: const TextStyle(fontSize: 15, height: 1.4),
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.all(10),
                enabledBorder: _bordureChamp(),
                focusedBorder: _bordureChamp(),
              ),
            ),
          ),
          _Statistiques(controleur: c),
          ..._alertesEnTexte(c),
          if (c.proposition != null) _CarteDecoupage(controleur: c),
          if (c.conflit != null) _PanneauConflit(controleur: c),
          if (c.notice != null && c.conflit == null)
            _Notice(controleur: c, avecAnnulation: false),
        ]);
      case PhaseCorriger.supprime:
      case PhaseCorriger.decoupe:
        enfants.add(_Notice(controleur: c, avecAnnulation: true));
      case PhaseCorriger.redictee:
        enfants.add(_PanneauRedictee(controleur: c));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(Jetons.marge),
      itemCount: enfants.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) => enfants[i],
    );
  }

  static OutlineInputBorder _bordureChamp() => OutlineInputBorder(
    borderRadius: BorderRadius.circular(Jetons.rayonChamp),
    borderSide: const BorderSide(color: Jetons.accent, width: 2),
  );

  /// Les alertes sont écrites en toutes lettres avec une icône : jamais la
  /// couleur seule.
  static List<Widget> _alertesEnTexte(ControleurCorriger c) {
    final decoupage = c.proposition != null;
    return [
      for (final a in c.alertes)
        // Quand un découpage est proposé, il traite déjà le nombre et la
        // longueur des lignes ; la vitesse reste signalée.
        if (!decoupage || a.type == TypeAlerte.vitesseDeLecture)
          _LigneAlerte(
            a.type == TypeAlerte.vitesseDeLecture
                ? '${a.message}. Raccourcissez le texte ou prolongez la fin.'
                : a.message,
          ),
    ];
  }
}

class _LigneAlerte extends StatelessWidget {
  const _LigneAlerte(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Alerte de lisibilité : $message',
    excludeSemantics: true,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(Icons.warning_amber_rounded, size: 18, color: Jetons.alerte),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(fontSize: 12, color: Jetons.alerte),
          ),
        ),
      ],
    ),
  );
}

// ------------------------------------------------------------------- bornes

class _Bornes extends StatelessWidget {
  const _Bornes({required this.controleur});
  final ControleurCorriger controleur;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _Reglage(
          nom: 'Début',
          valeur: formaterTemps(controleur.debutMs),
          moins: () => controleur.ajuster(Bord.debut, -ControleurCorriger.pasMs),
          plus: () => controleur.ajuster(Bord.debut, ControleurCorriger.pasMs),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: _Reglage(
          nom: 'Fin',
          valeur: formaterTemps(controleur.finMs),
          moins: () => controleur.ajuster(Bord.fin, -ControleurCorriger.pasMs),
          plus: () => controleur.ajuster(Bord.fin, ControleurCorriger.pasMs),
        ),
      ),
    ],
  );
}

class _Reglage extends StatelessWidget {
  const _Reglage({
    required this.nom,
    required this.valeur,
    required this.moins,
    required this.plus,
  });
  final String nom;
  final String valeur;
  final VoidCallback moins;
  final VoidCallback plus;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Jetons.surface,
        borderRadius: BorderRadius.circular(Jetons.rayonChamp),
      ),
      child: Row(
        children: [
          _BoutonIcone(
            cle: ValueKey('${nom.toLowerCase()}-moins'),
            libelle: '$nom moins 0,1 seconde',
            onPressed: moins,
            icon: const Icon(Icons.remove),
          ),
          Expanded(
            child: Semantics(
              label: '$nom : $valeur',
              excludeSemantics: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    nom,
                    style: const TextStyle(fontSize: 12, color: Jetons.texteAttenue),
                  ),
                  Text(
                    valeur,
                    key: ValueKey('valeur-${nom.toLowerCase()}'),
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          _BoutonIcone(
            cle: ValueKey('${nom.toLowerCase()}-plus'),
            libelle: '$nom plus 0,1 seconde',
            onPressed: plus,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------- statistiques

class _Statistiques extends StatelessWidget {
  const _Statistiques({required this.controleur});
  final ControleurCorriger controleur;

  @override
  Widget build(BuildContext context) {
    final c = controleur;
    final cfg = c.config;
    final vitesse = c.caracteresParSeconde;
    final trop = c.caracteres > cfg.capaciteMaxCaracteres;
    final tropVite = vitesse > cfg.maxCaracteresParSeconde;
    final vitesseTexte = vitesse.isInfinite ? '∞' : vitesse.round().toString();
    return Row(
      children: [
        Expanded(
          child: _Stat(
            nom: 'Caractères (${cfg.capaciteMaxCaracteres} au plus)',
            valeur: '${c.caracteres}',
            alerte: trop,
            cle: 'stat-caracteres',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Stat(
            nom: 'Car. par seconde (${_nombre(cfg.maxCaracteresParSeconde)})',
            valeur: vitesseTexte,
            alerte: tropVite,
            cle: 'stat-vitesse',
          ),
        ),
      ],
    );
  }

  static String _nombre(num n) => n == n.roundToDouble()
      ? n.round().toString()
      : n.toStringAsFixed(1).replaceAll('.', ',');
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.nom,
    required this.valeur,
    required this.alerte,
    required this.cle,
  });
  final String nom;
  final String valeur;
  final bool alerte;
  final String cle;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$nom : $valeur${alerte ? ', limite dépassée' : ''}',
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Jetons.surface,
        borderRadius: BorderRadius.circular(Jetons.rayonChamp),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(nom, style: const TextStyle(fontSize: 11, color: Jetons.texteAttenue)),
          Row(
            children: [
              Text(
                valeur,
                key: ValueKey(cle),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: alerte ? Jetons.alerte : Jetons.texte,
                ),
              ),
              if (alerte) ...[
                const SizedBox(width: 4),
                const Icon(Icons.warning_amber_rounded, size: 16, color: Jetons.alerte),
                const Text(
                  ' dépassé',
                  style: TextStyle(fontSize: 11, color: Jetons.alerte),
                ),
              ],
            ],
          ),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------- découpage

class _CarteDecoupage extends StatelessWidget {
  const _CarteDecoupage({required this.controleur});
  final ControleurCorriger controleur;

  @override
  Widget build(BuildContext context) {
    final p = controleur.proposition!;
    return Container(
      key: const ValueKey('carte-decoupage'),
      padding: const EdgeInsets.all(Jetons.marge),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Jetons.rayonBouton),
        border: Border.all(color: Jetons.alerte),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: const Text(
              'Texte trop long : découpage proposé',
              style: TextStyle(fontWeight: FontWeight.w600, color: Jetons.alerte),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Rien n’est changé tant que vous n’acceptez pas. '
            'Les parties restent dans le passage écouté.',
            style: TextStyle(fontSize: 12, color: Jetons.texteAttenue),
          ),
          for (final s in p.segments) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Jetons.surface,
                borderRadius: BorderRadius.circular(Jetons.rayonPetit),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    formaterPassage(s.debutMs, s.finMs),
                    style: const TextStyle(fontSize: 11, color: Jetons.texteAttenue),
                  ),
                  Text(s.texte, style: const TextStyle(height: 1.35)),
                  for (final a in s.alertes) ...[
                    const SizedBox(height: 4),
                    _LigneAlerte(a.message),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          FilledButton(
            key: const ValueKey('accepter-decoupage'),
            onPressed: controleur.accepterDecoupage,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              backgroundColor: Jetons.alerte,
              foregroundColor: Jetons.surAlerte,
            ),
            child: const Text('Accepter le découpage'),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ conflit

class _PanneauConflit extends StatelessWidget {
  const _PanneauConflit({required this.controleur});
  final ControleurCorriger controleur;

  static String _libelle(Resolution r) => switch (r) {
    Resolution.remplacer => 'Remplacer : supprimer les sous-titres chevauchés',
    Resolution.ajusterVoisins => 'Ajuster les voisins pour libérer la place',
    Resolution.ajusterElement => 'Ajuster ce sous-titre pour qu’il tienne',
  };

  @override
  Widget build(BuildContext context) {
    final conflit = controleur.conflit!;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: const ValueKey('panneau-conflit'),
        padding: const EdgeInsets.all(Jetons.marge),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Jetons.rayonBouton),
          border: Border.all(color: Jetons.alerte),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: Jetons.alerte),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Chevauchement avec un autre sous-titre',
                    style: TextStyle(fontWeight: FontWeight.w600, color: Jetons.alerte),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${conflit.description}. Rien n’est appliqué : choisissez.',
              style: const TextStyle(fontSize: 12, color: Jetons.texteAttenue),
            ),
            for (final s in conflit.concernes) ...[
              const SizedBox(height: 6),
              _SousTitreEnConflit(
                s,
                irreductible: conflit.irreductibles.contains(s),
              ),
            ],
            if (controleur.notice != null) ...[
              const SizedBox(height: 8),
              Text(
                controleur.notice!,
                style: const TextStyle(fontSize: 12, color: Jetons.alerte),
              ),
            ],
            const SizedBox(height: 8),
            for (final r in conflit.resolutionsPossibles) ...[
              OutlinedButton(
                key: ValueKey('resolution-${r.name}'),
                onPressed: () => controleur.resoudreConflit(r),
                style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
                child: Text(_libelle(r)),
              ),
              const SizedBox(height: 6),
            ],
            FilledButton(
              key: const ValueKey('resolution-abandonner'),
              onPressed: controleur.abandonnerConflit,
              child: const Text('Annuler, ne rien changer'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SousTitreEnConflit extends StatelessWidget {
  const _SousTitreEnConflit(this.s, {required this.irreductible});
  final SousTitre s;
  final bool irreductible;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Jetons.surface,
      borderRadius: BorderRadius.circular(Jetons.rayonPetit),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          formaterPassage(s.debutMs, s.finMs) +
              (irreductible ? ' (ne peut pas être ajusté)' : ''),
          style: const TextStyle(fontSize: 11, color: Jetons.texteAttenue),
        ),
        Text(s.texte, maxLines: 2, overflow: TextOverflow.ellipsis),
      ],
    ),
  );
}

// ------------------------------------------------------------------ notices

class _Notice extends StatelessWidget {
  const _Notice({required this.controleur, required this.avecAnnulation});
  final ControleurCorriger controleur;
  final bool avecAnnulation;

  @override
  Widget build(BuildContext context) {
    final c = controleur;
    final message = c.notice ?? '';
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: const ValueKey('notice'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Jetons.surface,
          borderRadius: BorderRadius.circular(Jetons.rayonBouton),
          border: c.noticeEstErreur ? Border.all(color: Jetons.alerte) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              message,
              style: const TextStyle(height: 1.5),
            ),
            if (avecAnnulation && c.peutAnnuler) ...[
              const SizedBox(height: 10),
              OutlinedButton(
                key: const ValueKey('annuler-dans-notice'),
                onPressed: c.annuler,
                child: Text(
                  c.phase == PhaseCorriger.supprime
                      ? 'Annuler la suppression'
                      : 'Annuler le découpage',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- redictée

class _PanneauRedictee extends StatelessWidget {
  const _PanneauRedictee({required this.controleur});
  final ControleurCorriger controleur;

  @override
  Widget build(BuildContext context) {
    final c = controleur;
    final dictee = c.dictee;
    return Container(
      key: const ValueKey('panneau-redictee'),
      padding: const EdgeInsets.all(Jetons.margeLarge),
      decoration: BoxDecoration(
        color: Jetons.surface,
        borderRadius: BorderRadius.circular(Jetons.rayonCarte),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: const Text(
              'Redicter ce sous-titre',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Passage conservé : ${formaterPassage(c.debutMs, c.finMs)}. '
            'Seul le texte sera remplacé.',
            key: const ValueKey('passage-conserve'),
            style: const TextStyle(fontSize: 12, color: Jetons.texteAttenue),
          ),
          const SizedBox(height: 12),
          if (c.transcriptionEnCours)
            Semantics(
              liveRegion: true,
              child: Row(
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 10),
                  Expanded(child: Text('Transcription en cours…')),
                ],
              ),
            )
          else if (dictee != null)
            Center(child: BoutonDicter(controleur: dictee)),
          if (c.erreurRedictee != null) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              container: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.warning_amber_rounded, size: 18, color: Jetons.alerte),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      c.erreurRedictee!,
                      key: const ValueKey('erreur-redictee'),
                      style: const TextStyle(fontSize: 13, color: Jetons.alerte),
                    ),
                  ),
                ],
              ),
            ),
            if (c.clipEnAttente != null && !c.transcriptionEnCours) ...[
              const SizedBox(height: 8),
              FilledButton(
                key: const ValueKey('reessayer'),
                onPressed: c.reessayerTranscription,
                child: const Text('Réessayer la transcription'),
              ),
            ],
          ],
          const SizedBox(height: 10),
          OutlinedButton(
            key: const ValueKey('annuler-redictee'),
            onPressed: c.annulerRedictee,
            child: const Text('Annuler la redictée'),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ barre du bas

class _BarreActions extends StatelessWidget {
  const _BarreActions({required this.controleur});
  final ControleurCorriger controleur;

  @override
  Widget build(BuildContext context) {
    final c = controleur;
    final actif = c.phase == PhaseCorriger.edition && c.conflit == null;
    return Container(
      padding: const EdgeInsets.fromLTRB(Jetons.marge, 10, Jetons.marge, 14),
      decoration: const BoxDecoration(
        color: Jetons.panneau,
        border: Border(top: BorderSide(color: Jetons.bordureDouce)),
      ),
      child: Row(
        children: [
          OutlinedButton(
            key: const ValueKey('supprimer'),
            onPressed: actif ? c.supprimer : null,
            style: OutlinedButton.styleFrom(
              fixedSize: const Size(110, 52),
              foregroundColor: Jetons.dangerTexte,
              disabledForegroundColor: Jetons.texteAttenue,
              side: BorderSide(
                color: actif ? Jetons.enregistrement : Jetons.bordureDouce,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Jetons.rayonCarte),
              ),
            ),
            child: const Text('Supprimer'),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton(
              key: const ValueKey('redicter'),
              onPressed: actif ? c.commencerRedictee : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Jetons.rayonCarte),
                ),
              ),
              child: const Text('Redicter'),
            ),
          ),
        ],
      ),
    );
  }
}
