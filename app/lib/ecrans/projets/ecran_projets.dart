import 'dart:async';

import 'package:formats/formats.dart' show CodeErreurProjet, ErreurProjet;
import 'package:material_ui/material_ui.dart';

import '../../donnees/depot_projets.dart';
import '../../donnees/formats_affichage.dart';
import '../../donnees/langues.dart';
import '../../donnees/selecteurs_reels.dart' show SelecteurDocument;
import '../../theme/jetons.dart';
import 'composants.dart';
import 'ecran_nouveau_projet.dart';
import 'ecran_rattachement.dart';

enum _Chargement { enCours, erreur, pret }

class _Message {
  const _Message(this.texte, {this.erreur = false});
  final String texte;
  final bool erreur;
}

/// Écran « Mes projets » (maquette `Projets.dc.html`, statut « À valider »).
///
/// Navigation : [surOuvrirProjet] et [surReglages] sont fournis par
/// l'appelant. « Nouveau projet », « Importer un fichier projet » et le
/// rattachement d'une vidéo sont gérés ici, par des écrans empilés qui
/// reviennent à cette liste.
class EcranProjets extends StatefulWidget {
  const EcranProjets({
    super.key,
    required this.depot,
    required this.analyseur,
    required this.selecteurDocument,
    required this.surOuvrirProjet,
    this.surReglages,
    this.recupererAuDemarrage = true,
  });

  final DepotProjets depot;
  final AnalyseurVideo analyseur;
  final SelecteurDocument selecteurDocument;

  /// Appelé quand on touche un projet dont la vidéo est présente.
  final FutureOr<void> Function(ResumeProjet projet) surOuvrirProjet;
  final VoidCallback? surReglages;

  /// Appelle `depot.recuperer()` une fois au lancement de l'écran.
  final bool recupererAuDemarrage;

  @override
  State<EcranProjets> createState() => _EtatEcranProjets();
}

class _EtatEcranProjets extends State<EcranProjets> {
  _Chargement _etat = _Chargement.enCours;
  List<ResumeProjet> _projets = const [];
  _Message? _message;
  bool _importEnCours = false;

  @override
  void initState() {
    super.initState();
    _demarrer();
  }

  Future<void> _demarrer() async {
    if (widget.recupererAuDemarrage) {
      try {
        final r = await widget.depot.recuperer();
        if (mounted && !r.rienAVoir) {
          setState(() => _message = _messageRecuperation(r));
        }
      } catch (_) {
        // La reprise ne doit jamais empêcher d'ouvrir la liste.
      }
    }
    await _charger();
  }

  _Message _messageRecuperation(RapportRecuperation r) {
    final parties = <String>[];
    if (r.dicteesEnAttente > 0) {
      parties.add(r.dicteesEnAttente == 1
          ? '1 dictée enregistrée a été retrouvée'
          : '${r.dicteesEnAttente} dictées enregistrées ont été retrouvées');
    }
    if (r.clipsOrphelins > 0) {
      parties.add(r.clipsOrphelins == 1
          ? '1 audio dicté a été conservé'
          : '${r.clipsOrphelins} audios dictés ont été conservés');
    }
    if (r.clipsManquants > 0) {
      parties.add(r.clipsManquants == 1
          ? '1 audio dicté est introuvable'
          : '${r.clipsManquants} audios dictés sont introuvables');
    }
    if (!r.integriteOk) {
      parties.add('la base de données signale une anomalie');
    }
    final t = parties.join(' ; ');
    return _Message(
      '${t[0].toUpperCase()}${t.substring(1)} après la dernière fermeture. '
      'Rien n\'est perdu.',
      erreur: r.clipsManquants > 0 || !r.integriteOk,
    );
  }

  Future<void> _charger({bool silencieux = false}) async {
    if (!silencieux) setState(() => _etat = _Chargement.enCours);
    try {
      final l = await widget.depot.lister();
      if (!mounted) return;
      setState(() {
        _projets = l;
        _etat = _Chargement.pret;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _etat = _Chargement.erreur);
    }
  }

  Future<void> _nouveauProjet() async {
    final resultat = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (ctx) => EcranNouveauProjet(
          depot: widget.depot,
          analyseur: widget.analyseur,
          selecteurDocument: widget.selecteurDocument,
          surRetour: () => Navigator.of(ctx).pop(),
          surCree: (projet, message) => Navigator.of(ctx).pop(message),
        ),
      ),
    );
    if (!mounted) return;
    if (resultat != null) setState(() => _message = _Message(resultat));
    await _charger(silencieux: true);
  }

  Future<void> _importerProjet() async {
    setState(() {
      _importEnCours = true;
      _message = null;
    });
    ProjetEnAttente? attente;
    try {
      final doc = await widget.selecteurDocument
          .choisir(extensions: const ['dictasub', 'zip']);
      if (doc == null) return;
      final octets = await doc.lire();
      attente = await widget.depot.lireFichierProjet(octets);
    } on ErreurProjet catch (e) {
      _message = _Message('Ce fichier n\'est pas un projet DictaSub '
          'utilisable : ${_raison(e)}', erreur: true);
    } catch (_) {
      _message = const _Message(
          'Le fichier n\'a pas pu être lu. Vérifiez qu\'il est bien sur '
          'cet appareil, puis réessayez.',
          erreur: true);
    } finally {
      if (mounted) setState(() => _importEnCours = false);
    }
    if (attente == null || !mounted) return;
    final termine = attente;
    final texte = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (ctx) => EcranRattachement.pourImport(
          depot: widget.depot,
          analyseur: widget.analyseur,
          attente: termine,
          surRetour: () => Navigator.of(ctx).pop(),
          surTermine: (message) => Navigator.of(ctx).pop(message),
        ),
      ),
    );
    if (!mounted) return;
    if (texte != null) setState(() => _message = _Message(texte));
    await _charger(silencieux: true);
  }

  String _raison(ErreurProjet e) {
    switch (e.code) {
      case CodeErreurProjet.versionNonSupportee:
        return 'il vient d\'une version plus récente de DictaSub. '
            'Mettez l\'application à jour.';
      case CodeErreurProjet.formatInconnu:
        return 'ce n\'est pas un fichier créé par DictaSub.';
      case CodeErreurProjet.archiveIllisible:
        return 'le fichier est abîmé ou incomplet.';
      case CodeErreurProjet.integriteClip:
      case CodeErreurProjet.clipManquant:
        return 'un audio dicté est abîmé ou manque. Exportez-le de nouveau '
            'depuis l\'autre appareil.';
      default:
        return 'le contenu est invalide.';
    }
  }

  Future<void> _ouvrir(ResumeProjet p) async {
    if (p.etat != EtatProjet.videoAReattacher) {
      await widget.surOuvrirProjet(p);
      if (mounted) await _charger(silencieux: true);
      return;
    }
    final texte = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (ctx) => EcranRattachement.pourProjet(
          depot: widget.depot,
          analyseur: widget.analyseur,
          projet: p,
          surRetour: () => Navigator.of(ctx).pop(),
          surTermine: (message) => Navigator.of(ctx).pop(message),
        ),
      ),
    );
    if (!mounted) return;
    if (texte != null) setState(() => _message = _Message(texte));
    await _charger(silencieux: true);
  }

  Future<void> _confirmerSuppression(ResumeProjet p) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Jetons.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Jetons.rayonCarte)),
        title: const Text('Supprimer ce projet ?'),
        content: Text(
          '« ${p.nom} » et ses ${libelleSousTitres(p.nombreSousTitres)} '
          'seront supprimés de cet appareil, avec les audios dictés. '
          'Cette action est définitive. La vidéo n\'est pas touchée.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            style: TextButton.styleFrom(
                minimumSize: const Size(Jetons.cibleMin, Jetons.cibleMin)),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(
              minimumSize: const Size(Jetons.cibleMin, Jetons.cibleMin),
              foregroundColor: Jetons.dangerTexte,
            ),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirme != true || !mounted) return;
    try {
      await widget.depot.supprimer(p.id);
      if (!mounted) return;
      setState(() => _message = _Message('Projet « ${p.nom} » supprimé. '
          'La vidéo n\'a pas été touchée.'));
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = const _Message(
          'Le projet n\'a pas pu être supprimé. Réessayez.',
          erreur: true));
    }
    await _charger(silencieux: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Jetons.fond,
      body: SafeArea(
        child: Column(
          children: [
            _entete(),
            Expanded(child: _corps()),
            _barreActions(),
          ],
        ),
      ),
    );
  }

  Widget _entete() {
    return SizedBox(
      height: 64,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Jetons.margeLarge),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: const Text('DictaSub',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              ),
            ),
            if (widget.surReglages != null)
              BoutonIcone(
                key: const Key('bouton_reglages'),
                icone: Icons.tune,
                libelle: 'Réglages',
                onPressed: widget.surReglages,
                avecContour: true,
              ),
          ],
        ),
      ),
    );
  }

  Widget _corps() {
    switch (_etat) {
      case _Chargement.enCours:
        return _chargement();
      case _Chargement.erreur:
        return _erreur();
      case _Chargement.pret:
        return _projets.isEmpty ? _vide() : _liste();
    }
  }

  Widget _chargement() {
    return Semantics(
      label: 'Chargement des projets',
      liveRegion: true,
      child: ListView(
        key: const Key('chargement'),
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: Jetons.margeLarge),
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Etiquette('Mes projets'),
          ),
          for (var i = 0; i < 3; i++) _carteSquelette(),
        ],
      ),
    );
  }

  Widget _carteSquelette() {
    Widget barre(double l, double h) => Container(
          width: l,
          height: h,
          decoration: BoxDecoration(
            color: Jetons.surfaceHaute,
            borderRadius: BorderRadius.circular(4),
          ),
        );
    return ExcludeSemantics(
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Jetons.surface,
          borderRadius: BorderRadius.circular(Jetons.rayonCarte),
          border: Border.all(color: Jetons.bordureDouce),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            barre(160, 16),
            const SizedBox(height: 10),
            barre(210, 12),
            const SizedBox(height: 10),
            barre(double.infinity, 6),
            const SizedBox(height: 10),
            barre(180, 12),
          ],
        ),
      ),
    );
  }

  Widget _erreur() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Jetons.margeLarge * 1.5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline,
                size: 40, color: Jetons.dangerTexte),
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: const Text(
                'Les projets n\'ont pas pu être chargés.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Vos projets et vos dictées ne sont pas effacés. '
              'Réessayez ; si le problème continue, fermez puis rouvrez '
              'l\'application.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Jetons.texteAttenue),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 48,
              child: OutlinedButton(
                key: const Key('bouton_reessayer'),
                onPressed: _charger,
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(160, 48),
                    shape: const StadiumBorder()),
                child: const Text('Réessayer'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _vide() {
    return ListView(
      key: const Key('etat_vide'),
      padding: const EdgeInsets.symmetric(horizontal: Jetons.margeLarge),
      children: [
        if (_message != null) _zoneMessage(),
        const SizedBox(height: 48),
        const ExcludeSemantics(
          child: Icon(Icons.subtitles_outlined,
              size: 48, color: Jetons.texteAttenue),
        ),
        const SizedBox(height: 16),
        const Text(
          'Aucun projet pour l\'instant',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        const Text(
          'Créez un projet à partir d\'une vidéo de cet appareil, ou importez '
          'un fichier projet reçu d\'un autre appareil.',
          textAlign: TextAlign.center,
          style:
              TextStyle(fontSize: 14, color: Jetons.texteAttenue, height: 1.4),
        ),
      ],
    );
  }

  Widget _zoneMessage() => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 4),
        child: Bandeau(texte: _message!.texte, erreur: _message!.erreur),
      );

  Widget _liste() {
    return RefreshIndicator(
      onRefresh: () => _charger(silencieux: true),
      child: ListView(
        key: const Key('liste_projets'),
        padding: const EdgeInsets.symmetric(horizontal: Jetons.margeLarge),
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Etiquette('Mes projets'),
          ),
          for (final p in _projets)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _CarteProjet(
                key: Key('projet_${p.id}'),
                projet: p,
                surOuvrir: () => _ouvrir(p),
                surSupprimer: () => _confirmerSuppression(p),
              ),
            ),
          if (_message != null) _zoneMessage(),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _barreActions() {
    return Container(
      padding: const EdgeInsets.fromLTRB(
          Jetons.margeLarge, Jetons.marge, Jetons.margeLarge, Jetons.margeLarge),
      decoration: const BoxDecoration(
        color: Jetons.panneau,
        border: Border(top: BorderSide(color: Jetons.bordureDouce)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_message != null && _etat != _Chargement.pret)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Bandeau(texte: _message!.texte, erreur: _message!.erreur),
            ),
          BoutonPrincipal(
            key: const Key('bouton_nouveau_projet'),
            libelle: 'Nouveau projet',
            onPressed: _nouveauProjet,
          ),
          const SizedBox(height: 8),
          Semantics(
            button: true,
            child: SizedBox(
              height: 48,
              width: double.infinity,
              child: OutlinedButton(
                key: const Key('bouton_importer_projet'),
                onPressed: _importEnCours ? null : _importerProjet,
                style: OutlinedButton.styleFrom(
                  shape: const StadiumBorder(),
                  side: const BorderSide(color: Jetons.bordure),
                ),
                child: _importEnCours
                    ? const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2)),
                          SizedBox(width: 10),
                          Text('Lecture du fichier…'),
                        ],
                      )
                    : const Text('Importer un fichier projet'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Carte d'un projet dans la liste.
class _CarteProjet extends StatelessWidget {
  const _CarteProjet({
    super.key,
    required this.projet,
    required this.surOuvrir,
    required this.surSupprimer,
  });

  final ResumeProjet projet;
  final VoidCallback surOuvrir;
  final VoidCallback surSupprimer;

  String get _info {
    final langues = projet.langueCible == null
        ? nomLangue(projet.langueSource)
        : '${nomLangue(projet.langueSource)} → ${nomLangue(projet.langueCible)}';
    final d = projet.dureeMs;
    return d == null ? langues : '$langues · ${formaterDuree(d)}';
  }

  String get _statut {
    switch (projet.etat) {
      case EtatProjet.aCommencer:
        return 'Prêt à commencer';
      case EtatProjet.enCours:
        return '${projet.pourcentage} % · '
            '${libelleSousTitres(projet.nombreSousTitres)} · '
            'reprendre à ${formaterDuree(projet.reprendreAMs)}';
      case EtatProjet.exporte:
        return '${libelleSousTitres(projet.nombreSousTitres)} · exporté';
      case EtatProjet.videoAReattacher:
        return 'Vidéo à retrouver sur cet appareil : toucher pour la rattacher';
    }
  }

  @override
  Widget build(BuildContext context) {
    final alerte = projet.etat == EtatProjet.videoAReattacher;
    return Material(
      color: Jetons.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Jetons.rayonCarte),
        side: BorderSide(color: alerte ? Jetons.alerte : Jetons.bordureDouce),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: InkWell(
              onTap: surOuvrir,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 0, 14),
                child: Semantics(
                  button: true,
                  label: '${projet.nom}. $_info. $_statut',
                  excludeSemantics: true,
                  onTap: surOuvrir,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 0),
                        child: Text(projet.nom,
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w600)),
                      ),
                      const SizedBox(height: 8),
                      Text(_info,
                          style: const TextStyle(
                              fontSize: 12, color: Jetons.texteAttenue)),
                      const SizedBox(height: 8),
                      BarreProgression(valeur: projet.progression),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (alerte)
                            const Padding(
                              padding: EdgeInsets.only(right: 6, top: 1),
                              child: Icon(Icons.link_off,
                                  size: 14, color: Jetons.alerte),
                            ),
                          Expanded(
                            child: Text(_statut,
                                style: TextStyle(
                                    fontSize: 12,
                                    color: alerte
                                        ? Jetons.alerte
                                        : Jetons.texteAttenue)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(2),
            child: PopupMenuButton<String>(
              key: Key('menu_${projet.id}'),
              tooltip: 'Actions sur le projet ${projet.nom}',
              icon: const Icon(Icons.more_vert, color: Jetons.texte),
              iconSize: 22,
              constraints: const BoxConstraints(minWidth: 200),
              color: Jetons.surfaceHaute,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Jetons.rayonBouton)),
              onSelected: (v) {
                if (v == 'supprimer') surSupprimer();
              },
              itemBuilder: (_) => const [
                PopupMenuItem<String>(
                  value: 'supprimer',
                  height: Jetons.cibleMin,
                  child: Row(children: [
                    Icon(Icons.delete_outline,
                        size: 20, color: Jetons.dangerTexte),
                    SizedBox(width: 10),
                    Text('Supprimer le projet…',
                        style: TextStyle(color: Jetons.dangerTexte)),
                  ]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
