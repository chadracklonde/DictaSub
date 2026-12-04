import 'dart:typed_data';

import 'package:dictasub/theme/jetons.dart';
import 'package:formats/formats.dart' show ProjetDictaSub;
import 'package:lisibilite/lisibilite.dart';
import 'package:material_ui/material_ui.dart';
import 'package:modele/modele.dart';

import 'ecriture_export.dart';
import 'preparation_export.dart';

/// Pas du décalage en bloc, en millisecondes.
const int pasDecalageMs = 100;

/// Écran « Exporter » (EF16, EF24) : SRT, VTT ou fichier projet, décalage
/// global facultatif, avertissements avant export, écriture et partage.
///
/// Dépendances injectables : [ecriture] écrit et partage, [chargerClips]
/// fournit les audios dictés du fichier projet. [onRetour] et [onVoirAlertes]
/// sont branchés par l'appelant. L'export n'est jamais bloqué par un
/// avertissement.
class EcranExporter extends StatefulWidget {
  const EcranExporter({
    super.key,
    required this.nomProjet,
    required this.sousTitres,
    required this.lisibilite,
    required this.ecriture,
    this.dureeVideoMs,
    this.projet,
    this.chargerClips,
    this.onRetour,
    this.onVoirAlertes,
    this.formatInitial = FormatExport.srt,
    this.seuilPassageSansSousTitreMs = seuilPassageSansSousTitreParDefautMs,
  });

  final String nomProjet;
  final List<SousTitre> sousTitres;
  final ConfigurationLisibilite lisibilite;
  final EcritureExport ecriture;

  /// Durée de la vidéo, pour signaler la fin restée sans sous-titre.
  final int? dureeVideoMs;

  /// Projet complet (langues, référence vidéo). Par défaut : nom et sous-titres.
  final ProjetDictaSub? projet;

  /// Audios dictés par chemin relatif, pour le fichier projet.
  final Future<Map<String, Uint8List>> Function()? chargerClips;

  final VoidCallback? onRetour;

  /// Ouvre la liste des sous-titres en alerte pour les corriger.
  final VoidCallback? onVoirAlertes;

  /// Format proposé à l'ouverture (celui choisi dans le menu Exporter).
  final FormatExport formatInitial;

  final int seuilPassageSansSousTitreMs;

  @override
  State<EcranExporter> createState() => _EtatEcranExporter();
}

enum _Etat { repos, enCours, reussi, annule, echec }

class _EtatEcranExporter extends State<EcranExporter> {
  late FormatExport _format = widget.formatInitial;
  int _decalageMs = 0;
  _Etat _etat = _Etat.repos;
  String _message = '';
  FichierExport? _dernier;
  bool _partageEnCours = false;
  late AvertissementsExport _avertissements;

  @override
  void initState() {
    super.initState();
    _calculerAvertissements();
  }

  @override
  void didUpdateWidget(EcranExporter ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.sousTitres != widget.sousTitres ||
        ancien.lisibilite != widget.lisibilite ||
        ancien.dureeVideoMs != widget.dureeVideoMs) {
      _calculerAvertissements();
    }
  }

  void _calculerAvertissements() {
    _avertissements = analyserAvantExport(
      widget.sousTitres,
      config: widget.lisibilite,
      dureeVideoMs: widget.dureeVideoMs,
      seuilTrouMs: widget.seuilPassageSansSousTitreMs,
    );
  }

  bool get _decalageActif => _format != FormatExport.projet;

  void _choisir(FormatExport f) => setState(() {
    _format = f;
    _etat = _Etat.repos;
    _dernier = null;
  });

  void _decaler(int delta) => setState(() {
    _decalageMs += delta;
    _etat = _Etat.repos;
    _dernier = null;
  });

  Future<void> _exporter() async {
    if (_etat == _Etat.enCours) return;
    final format = _format;
    setState(() {
      _etat = _Etat.enCours;
      _message = 'Préparation du fichier…';
    });
    try {
      final prep = await preparerExport(
        format: format,
        nomProjet: widget.nomProjet,
        sousTitres: widget.sousTitres,
        decalageMs: _decalageActif ? _decalageMs : 0,
        projet: widget.projet,
        chargerClips: widget.chargerClips,
      );
      final r = await widget.ecriture.enregistrer(prep.fichier);
      if (!mounted) return;
      switch (r) {
        case Annule():
          setState(() {
            _etat = _Etat.annule;
            _message = 'Export annulé : aucun fichier n’a été enregistré.';
            _dernier = prep.fichier;
          });
        case Ecrit():
          setState(() {
            _etat = _Etat.reussi;
            _dernier = prep.fichier;
            _message = _messageSucces(prep);
          });
      }
    } on ErreurEcritureExport catch (e) {
      _echec('${e.message} Vérifiez la place disponible puis réessayez.');
    } on ArgumentError {
      _echec(
        'Un audio dicté du projet est introuvable ou son chemin est '
        'invalide. Le fichier projet n’a pas été créé.',
      );
    } on Object {
      _echec(
        'L’export a échoué. Réessayez ; vos sous-titres ne sont pas '
        'modifiés.',
      );
    }
  }

  void _echec(String message) {
    if (!mounted) return;
    setState(() {
      _etat = _Etat.echec;
      _message = message;
    });
  }

  String _messageSucces(PreparationExport p) {
    final b = StringBuffer('Fichier enregistré : ${p.fichier.nom}.');
    if (p.ecartes > 0) {
      b.write(
        ' ${_pluriel(p.ecartes, 'sous-titre écarté', 'sous-titres écartés')}'
        ' (décalage avant 0 s).',
      );
    }
    if (p.tronques > 0) {
      b.write(
        ' ${_pluriel(p.tronques, 'début ramené', 'débuts ramenés')} à 0 s.',
      );
    }
    return b.toString();
  }

  Future<void> _partager() async {
    final f = _dernier;
    if (f == null || _partageEnCours) return;
    setState(() => _partageEnCours = true);
    try {
      final r = await widget.ecriture.partager(f);
      if (!mounted) return;
      setState(() {
        _partageEnCours = false;
        if (r is Ecrit) _message = 'Fichier partagé : ${f.nom}.';
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _partageEnCours = false;
        _etat = _Etat.echec;
        _message =
            'Le partage n’a pas pu s’ouvrir. Enregistrez le fichier '
            'puis envoyez-le depuis votre gestionnaire de fichiers, ou '
            'réessayez.';
      });
    }
  }

  String get _texteAction {
    if (_etat == _Etat.enCours) return 'Export en cours…';
    if (_etat == _Etat.echec) return 'Réessayer l’export';
    return switch (_format) {
      FormatExport.srt => 'Exporter en SRT',
      FormatExport.vtt => 'Exporter en VTT',
      FormatExport.projet => 'Exporter le projet',
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final nb = widget.sousTitres.length;
    return Scaffold(
      backgroundColor: Jetons.fond,
      body: SafeArea(
        child: Column(
          children: [
            _BarreTitre(titre: 'Exporter', onRetour: widget.onRetour),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  Jetons.margeLarge,
                  4,
                  Jetons.margeLarge,
                  Jetons.margeLarge,
                ),
                children: [
                  Text(
                    '${widget.nomProjet} · ${_pluriel(nb, 'sous-titre', 'sous-titres')}',
                    style: t.bodySmall,
                  ),
                  const SizedBox(height: Jetons.marge),
                  if (!_avertissements.aucun) ...[
                    _CarteAvertissements(
                      avertissements: _avertissements,
                      onVoirAlertes: widget.onVoirAlertes,
                    ),
                    const SizedBox(height: Jetons.marge),
                  ],
                  Semantics(
                    container: true,
                    label: 'Contenu à exporter',
                    child: Column(
                      children: [
                        _ChoixFormat(
                          titre: 'Sous-titres SRT',
                          detail: 'Le format le plus répandu',
                          choisi: _format == FormatExport.srt,
                          onTap: () => _choisir(FormatExport.srt),
                        ),
                        const SizedBox(height: 8),
                        _ChoixFormat(
                          titre: 'Sous-titres VTT',
                          detail: 'Pour les vidéos sur le web',
                          choisi: _format == FormatExport.vtt,
                          onTap: () => _choisir(FormatExport.vtt),
                        ),
                        const SizedBox(height: 8),
                        _ChoixFormat(
                          titre: 'Fichier projet',
                          detail:
                              'Textes, temps et audios dictés, pour '
                              'continuer sur un autre appareil. Sans la vidéo '
                              'ni la clé d’accès.',
                          choisi: _format == FormatExport.projet,
                          onTap: () => _choisir(FormatExport.projet),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Jetons.marge),
                  _CarteDecalage(
                    decalageMs: _decalageMs,
                    actif: _decalageActif,
                    onMoins: () => _decaler(-pasDecalageMs),
                    onPlus: () => _decaler(pasDecalageMs),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(
                Jetons.margeLarge,
                Jetons.marge,
                Jetons.margeLarge,
                Jetons.margeLarge,
              ),
              decoration: const BoxDecoration(
                color: Jetons.panneau,
                border: Border(top: BorderSide(color: Jetons.bordureDouce)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Le retour d'état reste visible au-dessus du bouton, même
                  // quand la liste défile.
                  if (_etat != _Etat.repos) ...[
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(context).height * 0.3,
                      ),
                      child: SingleChildScrollView(
                        child: _EtatExport(
                          etat: _etat,
                          message: _message,
                          partageEnCours: _partageEnCours,
                          onPartager: _etat == _Etat.reussi ? _partager : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: Jetons.marge),
                  ],
                  SizedBox(
                    width: double.infinity,
                    height: Jetons.boutonPrincipal,
                    child: FilledButton(
                      onPressed: _etat == _Etat.enCours ? null : _exporter,
                      style: FilledButton.styleFrom(
                        disabledBackgroundColor: Jetons.surfaceHaute,
                        disabledForegroundColor: Jetons.texte,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            Jetons.rayonPilule,
                          ),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_etat == _Etat.enCours &&
                              !MediaQuery.disableAnimationsOf(context)) ...[
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Jetons.texte,
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Flexible(child: Text(_texteAction)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _pluriel(int n, String un, String plusieurs) =>
    '$n ${n > 1 ? plusieurs : un}';

class _BarreTitre extends StatelessWidget {
  const _BarreTitre({required this.titre, this.onRetour});
  final String titre;
  final VoidCallback? onRetour;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 60,
      child: Row(
        children: [
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Retour',
            onPressed: onRetour,
            constraints: const BoxConstraints(
              minWidth: Jetons.cibleMin,
              minHeight: Jetons.cibleMin,
            ),
            icon: const Icon(Icons.arrow_back, color: Jetons.texte),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(titre, style: Theme.of(context).textTheme.titleLarge),
            ),
          ),
        ],
      ),
    );
  }
}

class _CarteAvertissements extends StatelessWidget {
  const _CarteAvertissements({
    required this.avertissements,
    this.onVoirAlertes,
  });
  final AvertissementsExport avertissements;
  final VoidCallback? onVoirAlertes;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final a = avertissements;
    final lignes = <String>[
      if (a.sousTitresEnAlerte > 0)
        '${_pluriel(a.sousTitresEnAlerte, 'sous-titre en alerte', 'sous-titres en alerte')} '
            'de lisibilité',
      if (a.sousTitresVides > 0)
        '${_pluriel(a.sousTitresVides, 'sous-titre vide', 'sous-titres vides')} '
            '(omis des fichiers SRT et VTT)',
      if (a.passagesSansSousTitre.isNotEmpty)
        _pluriel(
          a.passagesSansSousTitre.length,
          'passage sans sous-titre',
          'passages sans sous-titre',
        ),
    ];
    final cliquable = onVoirAlertes != null && a.sousTitresEnAlerte > 0;
    final corps = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              Icons.warning_amber_rounded,
              size: 20,
              color: Jetons.alerte,
              semanticLabel: 'Avertissement',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final l in lignes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      l,
                      style: t.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: Jetons.alerte,
                      ),
                    ),
                  ),
                Text(
                  cliquable
                      ? 'Voir et corriger avant d’exporter (facultatif)'
                      : 'Vous pouvez exporter quand même.',
                  style: t.bodySmall,
                ),
              ],
            ),
          ),
          if (cliquable)
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Icon(Icons.chevron_right, color: Jetons.texteAttenue),
            ),
        ],
      ),
    );
    final decoration = BoxDecoration(
      borderRadius: BorderRadius.circular(Jetons.rayonBouton),
      border: Border.all(color: Jetons.alerte),
    );
    return Semantics(
      container: true,
      liveRegion: false,
      label: 'Avertissements avant export',
      child: cliquable
          ? Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(Jetons.rayonBouton),
                onTap: onVoirAlertes,
                child: Ink(
                  decoration: decoration,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: Jetons.boutonPrincipal,
                    ),
                    child: corps,
                  ),
                ),
              ),
            )
          : DecoratedBox(decoration: decoration, child: corps),
    );
  }
}

class _ChoixFormat extends StatelessWidget {
  const _ChoixFormat({
    required this.titre,
    required this.detail,
    required this.choisi,
    required this.onTap,
  });

  final String titre;
  final String detail;
  final bool choisi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final duree = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Jetons.dureeCourte;
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: choisi,
      label: titre,
      hint: detail,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(Jetons.rayonBouton),
        onTap: onTap,
        child: AnimatedContainer(
          duration: duree,
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: Jetons.surface,
            borderRadius: BorderRadius.circular(Jetons.rayonBouton),
            border: Border.all(
              color: choisi ? Jetons.accent : Jetons.surface,
              width: 2,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(titre, style: t.titleMedium?.copyWith(fontSize: 15)),
                    const SizedBox(height: 4),
                    Text(detail, style: t.bodySmall?.copyWith(height: 16 / 12)),
                  ],
                ),
              ),
              // La sélection ne repose pas sur la seule couleur de bordure.
              if (choisi)
                const Padding(
                  padding: EdgeInsets.only(left: 10),
                  child: Icon(Icons.check_circle, color: Jetons.accent),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CarteDecalage extends StatelessWidget {
  const _CarteDecalage({
    required this.decalageMs,
    required this.actif,
    required this.onMoins,
    required this.onPlus,
  });

  final int decalageMs;
  final bool actif;
  final VoidCallback onMoins;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final dixiemes = (decalageMs / 100).round();
    final texte =
        '${dixiemes > 0 ? '+' : ''}${(dixiemes / 10).toStringAsFixed(1).replaceAll('.', ',')} s';
    return Container(
      padding: const EdgeInsets.all(Jetons.marge),
      decoration: BoxDecoration(
        color: Jetons.surface,
        borderRadius: BorderRadius.circular(Jetons.rayonBouton),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Décaler tous les sous-titres',
            style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _BoutonPas(
                symbole: '−',
                etiquette: 'Avancer de 0,1 seconde',
                onTap: actif ? onMoins : null,
              ),
              Expanded(
                child: Semantics(
                  label: 'Décalage',
                  value: texte,
                  liveRegion: true,
                  excludeSemantics: true,
                  child: Text(
                    texte,
                    textAlign: TextAlign.center,
                    style: t.titleMedium?.copyWith(
                      fontSize: 17,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: actif ? Jetons.texte : Jetons.texteAttenue,
                    ),
                  ),
                ),
              ),
              _BoutonPas(
                symbole: '+',
                etiquette: 'Retarder de 0,1 seconde',
                onTap: actif ? onPlus : null,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            actif
                ? 'Ne change que le fichier exporté, pas votre projet.'
                : 'Le décalage ne s’applique qu’aux fichiers SRT et VTT : '
                      'les temps du projet ne changent pas.',
            style: t.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _BoutonPas extends StatelessWidget {
  const _BoutonPas({
    required this.symbole,
    required this.etiquette,
    this.onTap,
  });
  final String symbole;
  final String etiquette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: etiquette,
      excludeSemantics: true,
      onTap: onTap,
      child: SizedBox(
        width: 56,
        height: Jetons.cibleMin,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: const Size(56, Jetons.cibleMin),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Jetons.rayonChamp),
            ),
          ),
          child: Text(symbole, style: const TextStyle(fontSize: 20)),
        ),
      ),
    );
  }
}

class _EtatExport extends StatelessWidget {
  const _EtatExport({
    required this.etat,
    required this.message,
    required this.partageEnCours,
    this.onPartager,
  });

  final _Etat etat;
  final String message;
  final bool partageEnCours;
  final VoidCallback? onPartager;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final (icone, couleur, titre) = switch (etat) {
      _Etat.reussi => (Icons.check_circle, Jetons.accent, 'Export réussi'),
      _Etat.echec => (
        Icons.error_outline,
        Jetons.dangerTexte,
        'Export impossible',
      ),
      _Etat.annule => (
        Icons.info_outline,
        Jetons.texteAttenue,
        'Export annulé',
      ),
      _ => (Icons.hourglass_empty, Jetons.texteAttenue, 'Export en cours'),
    };
    return Semantics(
      liveRegion: true,
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(icone, color: couleur, size: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titre,
                      style: t.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: couleur,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      message,
                      style: t.bodyMedium?.copyWith(height: 19 / 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (onPartager != null) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: partageEnCours ? null : onPartager,
              icon: const Icon(Icons.ios_share, size: 20),
              label: Text(
                partageEnCours ? 'Ouverture du partage…' : 'Partager',
              ),
            ),
          ],
        ],
      ),
    );
  }
}
