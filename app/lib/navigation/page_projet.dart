import 'dart:async';

import 'package:edition/edition.dart' show Document, Edition;
import 'package:formats/formats.dart' show ProjetDictaSub;
import 'package:horodatage/horodatage.dart';
import 'package:material_ui/material_ui.dart';

import '../dictee/controleur_dictee.dart';
import '../dictee/clips.dart';
import '../donnees/depot_projets.dart';
import '../ecrans/corriger/controleur_corriger.dart';
import '../ecrans/corriger/ecran_corriger.dart';
import '../ecrans/exporter/ecran_exporter.dart';
import '../ecrans/exporter/preparation_export.dart';
import '../ecrans/principal/controleur_principal.dart';
import '../ecrans/principal/ecran_principal.dart';
import '../ecrans/projets/ecran_rattachement.dart';
import '../lecture/controleur_lecture.dart';
import '../theme/jetons.dart';
import '../transcription/fournisseur_moteur.dart';
import '../onde/onde_du_projet.dart';
import 'composants_navigation.dart';
import 'dependances.dart';
import 'sauvegarde_projet.dart';

/// Projet ouvert : charge le projet, assemble lecture, dictée, transcription,
/// forme d'onde et sauvegarde automatique, puis montre l'écran principal.
///
/// Navigation depuis ici :
/// * Exporter (menu de l'écran principal) : l'écran Exporter, après
///   enregistrement de tout ce qui est en cours ;
/// * Corriger : toucher un sous-titre ouvre le panneau de correction en
///   ligne ; son bouton « Régler en détail » ouvre l'écran Corriger complet
///   (bornes, découpage, conflits) pour ce sous-titre ;
/// * retour (flèche ou retour système) : ferme d'abord le panneau de
///   correction, puis enregistre tout et revient aux projets.
class PageProjet extends StatefulWidget {
  const PageProjet({super.key, required this.projet, required this.deps});

  final ResumeProjet projet;
  final DependancesApp deps;

  @override
  State<PageProjet> createState() => _EtatPageProjet();
}

class _EtatPageProjet extends State<PageProjet> with WidgetsBindingObserver {
  DependancesApp get _d => widget.deps;
  ResumeProjet get _p => widget.projet;

  bool _chargement = true;
  String? _erreur;
  bool _peutRattacher = false;

  ProjetOuvert? _ouvert;
  ControleurLecture? _lecture;
  ControleurPrincipal? _c;
  SauvegardeProjet? _sauvegarde;
  EnregistreurExplique? _enreg;
  OndeDuProjet? _onde;
  ControleurDictee? _dicteeCorriger;
  StreamSubscription<int>? _abonnementPosition;
  bool _quitte = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_charger());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_abonnementPosition?.cancel());
    _c?.dispose(); // enregistre le texte en cours de saisie
    final sauvegarde = _sauvegarde;
    final lecture = _lecture;
    final enreg = _enreg;
    _dicteeCorriger?.dispose();
    // Les écritures déjà en file se terminent, puis tout est libéré.
    if (sauvegarde != null) {
      unawaited(
        sauvegarde.terminer().whenComplete(() {
          sauvegarde.liberer();
          sauvegarde.erreur.dispose();
        }),
      );
    }
    _onde?.arreter();
    lecture?.dispose();
    if (enreg != null) unawaited(enreg.liberer());
    super.dispose();
  }

  Future<void> _charger() async {
    setState(() {
      _chargement = true;
      _erreur = null;
    });
    final d = _d;
    ProjetOuvert ouvert;
    try {
      ouvert = await d.depot.ouvrir(_p.id);
    } on ErreurDepot catch (e) {
      return _echec(e.message, rattacher: false);
    } catch (_) {
      return _echec('Le projet n\'a pas pu être ouvert.', rattacher: false);
    }
    final chemin = ouvert.cheminVideo;
    if (chemin == null) {
      return _echec(
        'La vidéo de ce projet est introuvable. Retrouvez-la pour continuer : '
        'vos sous-titres sont intacts.',
        rattacher: true,
      );
    }

    // Un contrôleur de lecture et un suivi NEUFS à chaque ouverture.
    final lecture = d.creerLecture();
    final prefs = d.reglages.preferences;
    lecture.reglerPas(
      courtS: prefs.pasCourtS,
      longS: prefs.pasLongS,
      rejeuS: prefs.rejeuS,
    );
    await lecture.ouvrir(chemin);
    if (!mounted) {
      lecture.dispose();
      return;
    }
    if (lecture.erreur != null) {
      final message = lecture.erreur!;
      lecture.dispose();
      return _echec(message, rattacher: true);
    }
    if (ouvert.positionMs > 0) await lecture.allerA(ouvert.positionMs);
    if (!mounted) {
      lecture.dispose();
      return;
    }

    final suivi = SuiviSegment();
    final sauvegarde = SauvegardeProjet(depot: d.depot, projetId: _p.id);
    final enreg = EnregistreurExplique(
      d.creerEnregistreur(),
      expliquer: d.expliquerMicro == null
          ? null
          : () => d.expliquerMicro!(context),
    );
    final dossier = d.depot.dossierClips(_p.id);
    final onde = d.creerOnde(chemin);
    if (onde is OndeDuProjet) {
      _onde = onde;
      final ref = await d.depot.referenceVideo(_p.id);
      await onde.demarrer(
        cheminPics: '${dossier.parent.path}/onde.pics',
        tailleOctets: ref?.tailleOctets ?? 0,
        dureeMs: lecture.dureeMs > 0 ? lecture.dureeMs : (ref?.dureeMs ?? 0),
      );
    }

    final c = ControleurPrincipal(
      titre: ouvert.resume.nom,
      lecture: lecture,
      suivi: suivi,
      creerDictee: (surClip) => ControleurDictee(
        enregistreur: enreg,
        dossier: DossierClips(dossier),
        mode: prefs.modeDicter,
        surClipPret: (clip) => _clipPret(clip, surClip),
      ),
      transcripteur: d.transcripteur,
      onde: onde,
      configLisibilite: prefs.lisibilite,
      langue: ouvert.resume.langueCible ?? ouvert.resume.langueSource,
      edition: Edition(Document.depuis(ouvert.sousTitres)),
      surDocument: sauvegarde.documentChange,
    );
    sauvegarde.erreur.addListener(() {
      final e = sauvegarde.erreur.value;
      if (e != null) c.annoncerErreur('$e Vos dictées restent sur l\'appareil.');
    });
    _abonnementPosition = lecture.positions.listen(sauvegarde.positionChange);

    // Dictées interrompues par une fermeture forcée : mises à l'abri.
    unawaited(_recupererDictees(c, dossier.path));

    setState(() {
      _ouvert = ouvert;
      _lecture = lecture;
      _c = c;
      _sauvegarde = sauvegarde;
      _enreg = enreg;
      _chargement = false;
    });
  }

  /// Dès qu'un clip est complet : brouillon (audio copié dans le stockage),
  /// puis seulement la suite (pose du sous-titre, transcription).
  void _clipPret(ClipDictee clip, void Function(ClipDictee) suite) {
    unawaited(() async {
      try {
        await _d.depot.mettreDicteeAbri(
          _p.id,
          idDictee: clip.id,
          cheminAudio: clip.cheminUtile,
        );
      } catch (e) {
        _c?.annoncerErreur(
          'La dictée n\'a pas pu être copiée dans le stockage ; elle reste '
          'dans le dossier de travail de l\'appareil.',
        );
      }
      suite(clip);
    }());
  }

  Future<void> _recupererDictees(ControleurPrincipal c, String _) async {
    try {
      final reprises = await c.dictee.recupererClips();
      for (final clip in reprises.where((x) => x.recupere)) {
        await _d.depot.mettreDicteeAbri(
          _p.id,
          idDictee: clip.id,
          cheminAudio: clip.cheminUtile,
        );
      }
      if (reprises.any((x) => x.recupere)) {
        c.annoncer(
          'Une dictée interrompue a été retrouvée et mise à l\'abri.',
        );
      }
    } catch (_) {
      // Rien à faire : le dossier sera relu à la prochaine ouverture.
    }
  }

  void _echec(String message, {required bool rattacher}) {
    if (!mounted) return;
    setState(() {
      _chargement = false;
      _erreur = message;
      _peutRattacher = rattacher;
    });
  }

  // ---------------------------------------------------------------- cycle

  @override
  void didChangeAppLifecycleState(AppLifecycleState etat) {
    if (etat == AppLifecycleState.resumed) return;
    // L'application part au second plan : elle peut être arrêtée sans
    // prévenir. Le texte en cours et la position sont écrits maintenant.
    _c?.validerBrouillon();
    unawaited(_sauvegarde?.vider());
  }

  // ---------------------------------------------------------------- retour

  Future<void> _retour() async {
    if (_quitte) return;
    final c = _c;
    if (c == null) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    if (c.enRegistrement || c.enSauvegarde) {
      c.annoncer('Terminez la dictée avant de quitter.');
      return;
    }
    if (c.idEdition != null) {
      c.terminer(); // le retour ferme d'abord le panneau de correction
      return;
    }
    c.validerBrouillon();
    await _lecture?.pause();
    final ok = await _sauvegarde?.vider() ?? true;
    if (!ok && mounted) {
      final reste = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Jetons.surface,
          title: const Text('La sauvegarde a échoué'),
          content: const Text(
            'Les derniers changements n\'ont pas pu être enregistrés. Les '
            'audios dictés restent sur l\'appareil. Rester pour réessayer ?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Quitter quand même'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Rester'),
            ),
          ],
        ),
      );
      if (reste ?? true) return;
    }
    _quitte = true;
    if (mounted) Navigator.of(context).pop();
  }

  // ---------------------------------------------------------------- export

  Future<void> _exporter(String format) async {
    final c = _c;
    if (c == null) return;
    c.validerBrouillon();
    await _lecture?.pause();
    await _sauvegarde?.vider();
    // On exporte ce qui est enregistré : les chemins d'audio sont alors ceux
    // du fichier projet.
    final ouvert = await _d.depot.ouvrir(_p.id);
    final reference = await _d.depot.referenceVideo(_p.id);
    if (!mounted) return;
    final projet = ProjetDictaSub(
      nom: ouvert.resume.nom,
      langues: [
        ouvert.resume.langueSource,
        if (ouvert.resume.langueCible != null) ouvert.resume.langueCible!,
      ],
      sousTitres: ouvert.sousTitres,
      video: reference,
    );
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (ctx) => EcranExporter(
          nomProjet: ouvert.resume.nom,
          sousTitres: ouvert.sousTitres,
          lisibilite: _d.reglages.preferences.lisibilite,
          ecriture: EcritureMarqueExporte(
            _d.ecriture,
            () => _d.depot.marquerExporte(_p.id),
          ),
          dureeVideoMs: ouvert.resume.dureeMs,
          projet: projet,
          chargerClips: () => _d.depot.chargerClips(_p.id),
          formatInitial: switch (format.toUpperCase()) {
            'VTT' => FormatExport.vtt,
            _ => FormatExport.srt,
          },
          onRetour: () => Navigator.of(ctx).pop(),
          onVoirAlertes: () => Navigator.of(ctx).pop(),
        ),
      ),
    );
  }

  // --------------------------------------------------------------- corriger

  Future<void> _corrigerEnDetail(String id) async {
    final c = _c;
    if (c == null || c.document.parId(id) == null) return;
    await _lecture?.pause();
    if (!mounted) return;
    final prefs = _d.reglages.preferences;
    // Un contrôleur de dictée propre à cet écran : celui de l'écran principal
    // poserait un nouveau sous-titre à la place de redicter celui-ci.
    final dictee = ControleurDictee(
      enregistreur: _enreg!,
      dossier: DossierClips(_d.depot.dossierClips(_p.id)),
      mode: prefs.modeDicter,
      surClipPret: (clip) => _clipPret(clip, (_) {}),
    );
    final corriger = ControleurCorriger(
      edition: c.edition,
      idSousTitre: id,
      transcripteur: TranscripteurPourCorriger(
        _d.transcripteur,
        langue:
            _ouvert?.resume.langueCible ?? _ouvert?.resume.langueSource,
      ),
      dictee: dictee,
      config: prefs.lisibilite,
      surChangement: c.adopterEdition,
    );
    _dicteeCorriger = dictee;
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (ctx) => PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (didPop) return;
              corriger.validerBrouillon();
              Navigator.of(ctx).pop();
            },
            child: EcranCorriger(
              controleur: corriger,
              surRetour: () {
                corriger.validerBrouillon();
                Navigator.of(ctx).pop();
              },
            ),
          ),
        ),
      );
    } finally {
      corriger.validerBrouillon(silencieux: true);
      corriger.dispose();
      dictee.dispose();
      _dicteeCorriger = null;
    }
    c.adopterEdition(corriger.edition);
  }

  // ------------------------------------------------------------ rattacher

  Future<void> _rattacher() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (ctx) => EcranRattachement.pourProjet(
          depot: _d.depot,
          analyseur: _d.analyseur,
          projet: _p,
          surRetour: () => Navigator.of(ctx).pop(),
          surTermine: (_) => Navigator.of(ctx).pop(),
        ),
      ),
    );
    if (mounted) unawaited(_charger());
  }

  // ----------------------------------------------------------------- vue

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c != null) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_retour());
        },
        child: EcranPrincipal(
          controleur: c,
          surExporter: (f) => unawaited(_exporter(f)),
          surCorrigerComplet: (id) => unawaited(_corrigerEnDetail(id)),
          surRetour: () => unawaited(_retour()),
        ),
      );
    }
    return Scaffold(
      backgroundColor: Jetons.fond,
      appBar: AppBar(
        backgroundColor: Jetons.fond,
        title: Text(_p.nom),
        leading: IconButton(
          tooltip: 'Retour aux projets',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(Jetons.marge * 2),
            child: _chargement
                ? Semantics(
                    liveRegion: true,
                    label: 'Ouverture du projet',
                    child: const CircularProgressIndicator(),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _erreur ?? 'Le projet n\'a pas pu être ouvert.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Jetons.dangerTexte),
                        ),
                      ),
                      const SizedBox(height: Jetons.marge * 2),
                      if (_peutRattacher)
                        FilledButton(
                          onPressed: _rattacher,
                          child: const Text('Retrouver la vidéo'),
                        ),
                      TextButton(
                        onPressed: _charger,
                        child: const Text('Réessayer'),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
