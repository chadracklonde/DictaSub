import 'package:material_ui/material_ui.dart';

import '../../donnees/depot_projets.dart';
import '../../donnees/formats_affichage.dart';
import '../../theme/jetons.dart';
import 'composants.dart';
import 'zone_video.dart';

/// Rattachement de la vidéo d'un projet sur cet appareil (EF24) : après
/// l'import d'un fichier projet, ou quand la vidéo d'un projet est
/// introuvable. Le fichier projet ne contient pas la vidéo : on la choisit à
/// nouveau, et son poids et sa durée sont comparés à ceux de l'original.
class EcranRattachement extends StatefulWidget {
  const EcranRattachement._({
    super.key,
    required this.analyseur,
    required this.titre,
    required this.nomProjet,
    required this.consigne,
    required this.chargerAttendue,
    required this.rattacher,
    required this.surTermine,
    required this.surRetour,
  });

  /// Après « Importer un fichier projet » : crée le projet une fois la
  /// vidéo vérifiée.
  factory EcranRattachement.pourImport({
    Key? key,
    required DepotProjets depot,
    required AnalyseurVideo analyseur,
    required ProjetEnAttente attente,
    required void Function(String message) surTermine,
    required VoidCallback surRetour,
  }) =>
      EcranRattachement._(
        key: key,
        analyseur: analyseur,
        titre: 'Projet importé',
        nomProjet: attente.nom,
        consigne: 'Le fichier projet contient les textes, les temps et les '
            'audios dictés, mais pas la vidéo. Choisissez la même vidéo sur '
            'cet appareil.',
        chargerAttendue: () async => attente.video,
        rattacher: (video) async {
          final r = await depot.terminerImport(attente, video);
          return 'Projet « ${r.nom} » importé · '
              '${libelleSousTitres(r.nombreSousTitres)}.';
        },
        surTermine: surTermine,
        surRetour: surRetour,
      );

  /// Pour un projet existant dont la vidéo est introuvable.
  factory EcranRattachement.pourProjet({
    Key? key,
    required DepotProjets depot,
    required AnalyseurVideo analyseur,
    required ResumeProjet projet,
    required void Function(String message) surTermine,
    required VoidCallback surRetour,
  }) =>
      EcranRattachement._(
        key: key,
        analyseur: analyseur,
        titre: 'Vidéo à retrouver',
        nomProjet: projet.nom,
        consigne: 'La vidéo de ce projet n\'est plus à l\'endroit où elle '
            'avait été choisie (déplacée, supprimée ou projet venu d\'un autre '
            'appareil). Choisissez la même vidéo.',
        chargerAttendue: () => depot.referenceVideo(projet.id),
        rattacher: (video) async {
          await depot.rattacherVideo(projet.id, video);
          return 'Vidéo rattachée au projet « ${projet.nom} ».';
        },
        surTermine: surTermine,
        surRetour: surRetour,
      );

  final AnalyseurVideo analyseur;
  final String titre;
  final String nomProjet;
  final String consigne;
  final Future<ReferenceVideo?> Function() chargerAttendue;

  /// Rattache la vidéo et rend le message de confirmation.
  final Future<String> Function(InfosVideo video) rattacher;
  final void Function(String message) surTermine;
  final VoidCallback surRetour;

  @override
  State<EcranRattachement> createState() => _EtatRattachement();
}

class _EtatRattachement extends State<EcranRattachement> {
  ReferenceVideo? _attendue;
  bool _attendueChargee = false;

  EtatZoneVideo _zone = EtatZoneVideo.aucune;
  InfosVideo? _video;
  VerificationVideo? _verification;
  String? _erreur;
  bool _enCours = false;

  @override
  void initState() {
    super.initState();
    widget.chargerAttendue().then((r) {
      if (mounted) {
        setState(() {
          _attendue = r;
          _attendueChargee = true;
        });
      }
    }).catchError((_) {
      if (mounted) setState(() => _attendueChargee = true);
    });
  }

  Future<void> _choisir() async {
    setState(() {
      _zone = EtatZoneVideo.analyse;
      _erreur = null;
    });
    try {
      final v = await widget.analyseur.choisirEtAnalyser();
      if (!mounted) return;
      if (v == null) {
        setState(() => _zone =
            _video == null ? EtatZoneVideo.aucune : EtatZoneVideo.choisie);
        return;
      }
      final verif = verifierVideo(_attendue, v);
      setState(() {
        _video = v;
        _verification = verif;
        _zone = verif.identique ? EtatZoneVideo.choisie : EtatZoneVideo.erreur;
      });
    } on ErreurVideo catch (e) {
      if (!mounted) return;
      setState(() {
        _video = null;
        _verification = null;
        _erreur = e.message;
        _zone = EtatZoneVideo.erreur;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _video = null;
        _verification = null;
        _erreur = 'Cette vidéo n\'a pas pu être lue. Choisissez-en une autre.';
        _zone = EtatZoneVideo.erreur;
      });
    }
  }

  Future<void> _terminer() async {
    final v = _video;
    if (v == null || _verification?.identique != true) return;
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      final message = await widget.rattacher(v);
      if (!mounted) return;
      widget.surTermine(message);
    } on ErreurDepot catch (e) {
      if (!mounted) return;
      setState(() {
        _enCours = false;
        _erreur = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _enCours = false;
        _erreur = 'L\'opération n\'a pas pu aboutir. Vérifiez l\'espace libre '
            'sur l\'appareil, puis réessayez.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _video;
    final verif = _verification;
    final accepte = v != null && verif?.identique == true;
    final refuse = v != null && verif != null && !verif.identique;

    final String titreZone;
    final String indicationZone;
    switch (_zone) {
      case EtatZoneVideo.analyse:
        titreZone = 'Lecture de la vidéo…';
        indicationZone = 'Cela peut prendre quelques secondes.';
      case EtatZoneVideo.erreur:
        titreZone = refuse ? v.nom : 'Vidéo illisible';
        indicationZone = refuse
            ? 'Ce n\'est pas la même vidéo. Toucher pour en choisir une autre.'
            : '${_erreur ?? ''} Toucher pour réessayer.';
      case EtatZoneVideo.choisie:
        titreZone = v!.nom;
        indicationZone = '${formaterDuree(v.dureeMs)} · '
            '${formaterTaille(v.tailleOctets)} · '
            '${_attendue == null ? 'sélectionnée' : 'c\'est la bonne vidéo'}. '
            'Toucher pour changer.';
      case EtatZoneVideo.aucune:
        titreZone = 'Choisir la vidéo';
        indicationZone = 'Sur cet appareil';
    }

    return PopScope(
      canPop: !_enCours,
      child: Scaffold(
        backgroundColor: Jetons.fond,
        body: SafeArea(
          child: Column(
            children: [
              SizedBox(
                height: 64,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      BoutonIcone(
                        key: const Key('bouton_retour'),
                        icone: Icons.arrow_back,
                        libelle: 'Retour',
                        onPressed: _enCours ? null : widget.surRetour,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(widget.titre,
                              style: const TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: Jetons.margeLarge),
                  children: [
                    Text(widget.nomProjet,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Text(widget.consigne,
                        style: const TextStyle(
                            fontSize: 14,
                            color: Jetons.texteAttenue,
                            height: 1.4)),
                    const SizedBox(height: 14),
                    _blocAttendue(),
                    const SizedBox(height: 14),
                    ZoneVideo(
                      key: const Key('zone_video'),
                      etat: _zone,
                      titre: titreZone,
                      indication: indicationZone,
                      onTap: _enCours ? () {} : _choisir,
                    ),
                    if (refuse) ...[
                      const SizedBox(height: 12),
                      _messageDifference(verif),
                    ],
                    if (_erreur != null && !refuse && _zone != EtatZoneVideo.erreur)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Bandeau(
                            key: const Key('erreur_rattachement'),
                            texte: _erreur!,
                            erreur: true),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Jetons.margeLarge,
                    Jetons.marge, Jetons.margeLarge, Jetons.margeLarge),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BoutonPrincipal(
                      key: const Key('bouton_terminer'),
                      libelle: _enCours ? 'Enregistrement…' : 'Rattacher la vidéo',
                      actif: accepte,
                      occupe: _enCours,
                      onPressed: accepte ? _terminer : _choisir,
                    ),
                    const SizedBox(height: 6),
                    const Text('La vidéo reste sur l\'appareil.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 12, color: Jetons.texteAttenue)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _blocAttendue() {
    final String texte;
    if (!_attendueChargee) {
      texte = 'Lecture des informations du projet…';
    } else if (_attendue == null) {
      texte = 'Ce projet ne mémorise pas sa vidéo : aucune vérification '
          'n\'est possible, choisissez la bonne.';
    } else {
      final a = _attendue!;
      texte = '${a.nom} · ${formaterDuree(a.dureeMs)} · '
          '${formaterTaille(a.tailleOctets)}';
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Jetons.surface,
        borderRadius: BorderRadius.circular(Jetons.rayonBouton),
        border: Border.all(color: Jetons.bordureDouce),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Etiquette('Vidéo attendue'),
          const SizedBox(height: 4),
          Text(texte, key: const Key('video_attendue'),
              style: const TextStyle(fontSize: 14)),
        ],
      ),
    );
  }

  Widget _messageDifference(VerificationVideo verif) {
    return Container(
      key: const Key('video_differente'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Jetons.surAlerte,
        borderRadius: BorderRadius.circular(Jetons.rayonBouton),
        border: Border.all(color: Jetons.alerte),
      ),
      child: Semantics(
        liveRegion: true,
        container: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(children: [
              Icon(Icons.warning_amber_rounded, size: 20, color: Jetons.alerte),
              SizedBox(width: 8),
              Expanded(
                child: Text('Ce n\'est pas la même vidéo.',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: Jetons.alerte)),
              ),
            ]),
            const SizedBox(height: 8),
            for (final l in verif.lignes)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(l,
                    style: const TextStyle(
                        fontSize: 13, color: Jetons.alerte, height: 1.3)),
              ),
            const SizedBox(height: 4),
            const Text(
              'Choisissez le fichier d\'origine, tel qu\'il a servi à '
              'préparer le projet : une version recompressée, coupée ou '
              'renvoyée par une messagerie décalerait les sous-titres.',
              style: TextStyle(
                  fontSize: 13, color: Jetons.alerte, height: 1.3),
            ),
          ],
        ),
      ),
    );
  }
}
