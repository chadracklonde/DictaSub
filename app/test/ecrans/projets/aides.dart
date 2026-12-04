import 'dart:convert';
import 'dart:typed_data';

import 'package:dictasub/donnees/depot_projets.dart';
import 'package:dictasub/donnees/selecteurs_reels.dart';
import 'package:dictasub/theme/theme_dictasub.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formats/formats.dart';
import 'package:material_ui/material_ui.dart';

/// Analyseur de vidéo scripté : chaque appel prend le résultat suivant
/// (`InfosVideo`, `null` pour une annulation, ou une exception à lever).
class FauxAnalyseur implements AnalyseurVideo {
  FauxAnalyseur([List<Object?> resultats = const []])
      : _resultats = List.of(resultats);
  final List<Object?> _resultats;
  int appels = 0;

  void prevoir(Object? r) => _resultats.add(r);

  @override
  Future<InfosVideo?> choisirEtAnalyser() async {
    appels++;
    if (_resultats.isEmpty) return null;
    final r = _resultats.removeAt(0);
    if (r is Exception) throw r;
    return r as InfosVideo?;
  }
}

/// Sélecteur de documents scripté.
class FauxSelecteurDocument implements SelecteurDocument {
  FauxSelecteurDocument([List<DocumentChoisi?> resultats = const []])
      : _resultats = List.of(resultats);
  final List<DocumentChoisi?> _resultats;
  final List<List<String>> extensionsDemandees = [];

  void prevoir(DocumentChoisi? d) => _resultats.add(d);

  @override
  Future<DocumentChoisi?> choisir({required List<String> extensions}) async {
    extensionsDemandees.add(extensions);
    if (_resultats.isEmpty) return null;
    return _resultats.removeAt(0);
  }
}

DocumentChoisi documentTexte(String nom, String contenu) => DocumentChoisi(
    nom: nom, lire: () async => Uint8List.fromList(utf8.encode(contenu)));

DocumentChoisi documentOctets(String nom, Uint8List octets) =>
    DocumentChoisi(nom: nom, lire: () async => octets);

const videoExemple = InfosVideo(
    source: '/films/nouvelle-video.mp4',
    nom: 'nouvelle-video.mp4',
    tailleOctets: 1200000000,
    dureeMs: 3920000);

const videoVeille = InfosVideo(
    source: '/films/vidéo exemple.mp4',
    nom: 'vidéo exemple.mp4',
    tailleOctets: 2500000000,
    dureeMs: 5050000);

/// Fichier projet (zip) avec une référence de vidéo.
Uint8List fichierProjet({ReferenceVideo? video}) => exporterProjet(
      ProjetDictaSub(
        nom: 'Reçu de Chadrack',
        langues: const ['fr', 'sw'],
        video: video,
        sousTitres: const [
          SousTitre(id: 'a', debutMs: 1000, finMs: 4000, texte: 'Bonjour'),
          SousTitre(id: 'b', debutMs: 5000, finMs: 8000, texte: 'Merci'),
        ],
      ),
      const {},
    );

/// Monte [ecran] dans le thème DictaSub, à la taille des maquettes (390x844).
Future<void> monter(WidgetTester t, Widget ecran,
    {bool reduireAnimations = false}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    theme: themeDictaSub(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(disableAnimations: reduireAnimations),
      child: child!,
    ),
    home: ecran,
  ));
}
