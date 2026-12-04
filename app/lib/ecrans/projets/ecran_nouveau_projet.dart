import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:stockage/stockage.dart' show nouvelId;

import '../../donnees/depot_projets.dart';
import '../../donnees/formats_affichage.dart';
import '../../donnees/langues.dart';
import '../../donnees/selecteurs_reels.dart' show SelecteurDocument;
import '../../theme/jetons.dart';
import 'composants.dart';
import 'zone_video.dart';

/// Écran « Nouveau projet » (maquette `Projets.dc.html`).
///
/// Une vidéo est nécessaire pour créer le projet ; elle est référencée sur
/// l'appareil, jamais copiée. Le SRT est facultatif et garde ses temps.
class EcranNouveauProjet extends StatefulWidget {
  const EcranNouveauProjet({
    super.key,
    required this.depot,
    required this.analyseur,
    required this.selecteurDocument,
    required this.surCree,
    required this.surRetour,
  });

  final DepotProjets depot;
  final AnalyseurVideo analyseur;
  final SelecteurDocument selecteurDocument;

  /// Projet créé, avec le message de confirmation à afficher dans la liste.
  final void Function(ResumeProjet projet, String message) surCree;
  final VoidCallback surRetour;

  @override
  State<EcranNouveauProjet> createState() => _EtatNouveauProjet();
}

class _EtatNouveauProjet extends State<EcranNouveauProjet> {
  EtatZoneVideo _zone = EtatZoneVideo.aucune;
  InfosVideo? _video;
  String? _erreurVideo;

  String _source = 'fr';
  String _cible = 'sw';

  String? _nomSrt;
  SrtLu? _srt;
  String? _erreurSrt;

  bool _creationTentee = false;
  bool _creation = false;
  String? _erreurCreation;

  Future<void> _choisirVideo() async {
    setState(() {
      _zone = EtatZoneVideo.analyse;
      _erreurVideo = null;
      _erreurCreation = null;
    });
    try {
      final v = await widget.analyseur.choisirEtAnalyser();
      if (!mounted) return;
      setState(() {
        if (v != null) _video = v;
        _zone = _video == null ? EtatZoneVideo.aucune : EtatZoneVideo.choisie;
      });
    } on ErreurVideo catch (e) {
      if (!mounted) return;
      setState(() {
        _erreurVideo = e.message;
        _zone = EtatZoneVideo.erreur;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erreurVideo = 'Cette vidéo n\'a pas pu être lue. Choisissez-en une '
            'autre.';
        _zone = EtatZoneVideo.erreur;
      });
    }
  }

  Future<void> _basculerSrt() async {
    if (_srt != null) {
      setState(() {
        _srt = null;
        _nomSrt = null;
        _erreurSrt = null;
      });
      return;
    }
    try {
      final doc =
          await widget.selecteurDocument.choisir(extensions: const ['srt']);
      if (doc == null) return;
      final octets = await doc.lire();
      final String texte;
      try {
        texte = utf8.decode(octets);
      } on FormatException {
        throw const FormatException(
            'Ce fichier n\'est pas en UTF-8 (accents illisibles). '
            'Réenregistrez-le en UTF-8 puis réessayez.');
      }
      final lu = lireSrt(texte, ids: nouvelId);
      if (!mounted) return;
      setState(() {
        _srt = lu;
        _nomSrt = doc.nom;
        _erreurSrt = null;
      });
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() => _erreurSrt = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _erreurSrt =
          'Le fichier SRT n\'a pas pu être lu. Choisissez-en un autre.');
    }
  }

  String _nomProjet(InfosVideo v) {
    final sansExt = v.nom.replaceFirst(RegExp(r'\.[A-Za-z0-9]{1,5}$'), '').trim();
    return sansExt.isEmpty ? 'Nouveau projet' : sansExt;
  }

  Future<void> _creer() async {
    final v = _video;
    if (v == null) {
      setState(() => _creationTentee = true);
      return;
    }
    setState(() {
      _creation = true;
      _erreurCreation = null;
    });
    try {
      final r = await widget.depot.creer(NouveauProjet(
        nom: _nomProjet(v),
        langueSource: _source,
        langueCible: _cible,
        video: v,
        sousTitres: _srt?.sousTitres ?? const [],
      ));
      if (!mounted) return;
      final n = _srt?.sousTitres.length ?? 0;
      widget.surCree(
          r,
          n > 0
              ? 'Projet créé · ${libelleSousTitres(n)} importés du SRT, '
                  'temps conservés.'
              : 'Projet créé.');
    } on ErreurDepot catch (e) {
      if (!mounted) return;
      setState(() {
        _creation = false;
        _erreurCreation = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _creation = false;
        _erreurCreation =
            'Le projet n\'a pas pu être créé. Vérifiez l\'espace libre sur '
            'l\'appareil, puis réessayez.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _video;
    final String titreVideo;
    final String indicationVideo;
    switch (_zone) {
      case EtatZoneVideo.analyse:
        titreVideo = 'Lecture de la vidéo…';
        indicationVideo = 'Cela peut prendre quelques secondes.';
      case EtatZoneVideo.erreur:
        titreVideo = 'Vidéo illisible';
        indicationVideo = '${_erreurVideo ?? ''} Toucher pour réessayer.';
      case EtatZoneVideo.choisie:
        titreVideo = v!.nom;
        indicationVideo = '${formaterDuree(v.dureeMs)} · '
            '${formaterTaille(v.tailleOctets)} · sélectionnée. '
            'Toucher pour changer.';
      case EtatZoneVideo.aucune:
        titreVideo = 'Choisir une vidéo';
        indicationVideo = 'Depuis le téléphone, une caméra ou un montage';
    }
    final manque = _creationTentee && v == null;

    return PopScope(
      canPop: !_creation,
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
                        onPressed: _creation ? null : widget.surRetour,
                      ),
                      const SizedBox(width: 8),
                      Semantics(
                        header: true,
                        child: const Text('Nouveau projet',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.w700)),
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
                    ZoneVideo(
                      key: const Key('zone_video'),
                      etat: _zone,
                      titre: titreVideo,
                      indication: indicationVideo,
                      onTap: _choisirVideo,
                    ),
                    if (manque)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Bandeau(
                          key: const Key('erreur_video_requise'),
                          texte: 'Choisissez d\'abord la vidéo à sous-titrer.',
                          erreur: true,
                        ),
                      ),
                    const SizedBox(height: 14),
                    _champLangue(
                      cle: const Key('langue_source'),
                      etiquette: 'Langue de la vidéo',
                      valeur: _source,
                      surChoix: (c) => setState(() => _source = c),
                    ),
                    const SizedBox(height: 14),
                    _champLangue(
                      cle: const Key('langue_cible'),
                      etiquette: 'Langue que je vais dicter',
                      valeur: _cible,
                      surChoix: (c) => setState(() => _cible = c),
                    ),
                    const SizedBox(height: 14),
                    _ligneSrt(),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Jetons.margeLarge,
                    Jetons.marge, Jetons.margeLarge, Jetons.margeLarge),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_erreurCreation != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Bandeau(
                            key: const Key('erreur_creation'),
                            texte: _erreurCreation!,
                            erreur: true),
                      ),
                    BoutonPrincipal(
                      key: const Key('bouton_creer'),
                      libelle: _creation ? 'Création…' : 'Créer le projet',
                      actif: v != null,
                      occupe: _creation,
                      onPressed: _creer,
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

  Widget _champLangue({
    required Key cle,
    required String etiquette,
    required String valeur,
    required ValueChanged<String> surChoix,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Etiquette(etiquette),
        const SizedBox(height: 6),
        Semantics(
          label: etiquette,
          child: DropdownButtonFormField<String>(
            key: cle,
            initialValue: valeur,
            isExpanded: true,
            dropdownColor: Jetons.surfaceHaute,
            borderRadius: BorderRadius.circular(Jetons.rayonChamp),
            style: const TextStyle(fontSize: 15, color: Jetons.texte),
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            ),
            items: [
              for (final l in languesDisponibles)
                DropdownMenuItem(
                  value: l.code,
                  child: Text(l.nom),
                ),
            ],
            onChanged: _creation
                ? null
                : (c) {
                    if (c != null) surChoix(c);
                  },
          ),
        ),
      ],
    );
  }

  Widget _ligneSrt() {
    final ajoute = _srt != null;
    final String titre;
    final String indication;
    if (ajoute) {
      titre = '$_nomSrt ajouté (toucher pour retirer)';
      final s = _srt!;
      final extra = <String>[libelleSousTitres(s.sousTitres.length)];
      if (s.lignesIgnorees > 0) {
        extra.add(s.lignesIgnorees == 1
            ? '1 ligne ignorée'
            : '${s.lignesIgnorees} lignes ignorées');
      }
      if (s.corrections > 0) {
        extra.add(s.corrections == 1
            ? '1 temps corrigé'
            : '${s.corrections} temps corrigés');
      }
      indication = '${extra.join(' · ')} · les temps du fichier sont gardés';
    } else {
      titre = 'Ajouter un fichier SRT existant';
      indication = 'Facultatif · les temps du fichier sont gardés';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: '$titre. $indication',
          excludeSemantics: true,
          onTap: _basculerSrt,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Jetons.boutonPrincipal),
            child: OutlinedButton(
              key: const Key('bouton_srt'),
              onPressed: _basculerSrt,
              style: OutlinedButton.styleFrom(
                alignment: Alignment.centerLeft,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                minimumSize: const Size(double.infinity, Jetons.boutonPrincipal),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(titre,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 3),
                  Text(indication,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: Jetons.texteAttenue)),
                ],
              ),
            ),
          ),
        ),
        if (_erreurSrt != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Bandeau(
                key: const Key('erreur_srt'), texte: _erreurSrt!, erreur: true),
          ),
      ],
    );
  }
}
