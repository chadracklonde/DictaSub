import 'dart:async';

import 'package:flutter/widgets.dart';

import '../dictee/enregistreur.dart';
import '../donnees/depot_projets.dart';
import '../donnees/selecteurs_reels.dart';
import '../ecrans/exporter/ecriture_export.dart';
import '../lecture/controleur_lecture.dart';
import '../onde/source_onde.dart';
import '../reglages/service_reglages.dart';
import '../transcription/fournisseur_moteur.dart';

/// Tout ce que l'application assemble : en production, les vraies
/// implémentations (voir `main.dart`) ; dans les tests, des faux.
class DependancesApp {
  const DependancesApp({
    required this.depot,
    required this.analyseur,
    required this.selecteurDocument,
    required this.reglages,
    required this.ecriture,
    required this.transcripteur,
    required this.creerLecture,
    required this.creerEnregistreur,
    required this.creerOnde,
    this.expliquerMicro,
  });

  final DepotProjets depot;
  final AnalyseurVideo analyseur;
  final SelecteurDocument selecteurDocument;
  final ServiceReglages reglages;
  final EcritureExport ecriture;

  /// Moteur de transcription. En production tant que le LOT 6 n'est pas
  /// livré : `TranscripteurSelonReglages` sans moteur, qui se comporte comme
  /// `TranscripteurNonConfigure`.
  final Transcripteur transcripteur;

  /// Un contrôleur de lecture neuf à chaque ouverture de vidéo.
  final ControleurLecture Function() creerLecture;
  final Enregistreur Function() creerEnregistreur;

  /// Source de la forme d'onde d'une vidéo (chemin ou URI).
  final SourceOnde Function(String source) creerOnde;

  /// Explication affichée avant la première demande d'autorisation du micro ;
  /// vrai si l'utilisateur veut continuer.
  final Future<bool> Function(BuildContext contexte)? expliquerMicro;
}
