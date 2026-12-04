import 'dart:async';
import 'dart:io';

import 'extracteur_android.dart';
import 'extracteur_ffmpeg.dart';
import 'extracteur_pics.dart';
import 'extraction_onde.dart';
import 'source_onde.dart';
import 'source_onde_fichier.dart';

/// Forme d'onde réelle d'un projet : lance l'extraction des pics en tâche de
/// fond (une seule fois, le cache est réutilisé) et sert les pics prêts.
/// Tant que l'extraction n'est pas finie, l'onde est plate au-delà du prêt.
///
/// Sur Android l'extraction passe par `ExtracteurAndroid` (non vérifié sur
/// appareil) ; sur ordinateur par ffmpeg s'il est présent. Si l'extraction
/// échoue ou si aucun extracteur n'est disponible, l'onde reste plate : rien
/// d'autre dans l'application n'en dépend.
class OndeDuProjet implements SourceOnde {
  OndeDuProjet({required this.source, this._extracteur});

  final String source;
  final ExtracteurPics? _extracteur;

  SourceOndeFichier? _fichier;
  ExtractionOnde? _extraction;

  /// Erreur éventuelle de l'extraction (pour information, jamais bloquante).
  Object? erreur;

  ExtracteurPics? _choisirExtracteur() {
    if (_extracteur != null) return _extracteur;
    if (Platform.isAndroid) return const ExtracteurAndroid();
    return const ExtracteurFfmpeg();
  }

  /// À appeler une fois la vidéo ouverte. [cheminPics] : fichier de cache.
  Future<void> demarrer({
    required String cheminPics,
    required int tailleOctets,
    required int dureeMs,
  }) async {
    _fichier = SourceOndeFichier(cheminPics);
    final extracteur = _choisirExtracteur();
    if (extracteur == null || dureeMs <= 0 || tailleOctets <= 0) return;
    try {
      _extraction = ExtractionOnde.lancer(
        source: source,
        cheminPics: cheminPics,
        tailleOctets: tailleOctets,
        dureeMs: dureeMs,
        extracteur: extracteur,
      );
      unawaited(
        _extraction!.terminee.then<void>((_) {}, onError: (Object e) {
          erreur = e;
        }),
      );
    } catch (e) {
      erreur = e;
    }
  }

  /// Arrête l'extraction (le partiel est gardé pour une reprise).
  void arreter() => _extraction?.annuler();

  @override
  Future<List<double>> pics({
    required int debutMs,
    required int finMs,
    required int nombre,
  }) async {
    final f = _fichier;
    if (f == null) return List<double>.filled(nombre, 0);
    return f.pics(debutMs: debutMs, finMs: finMs, nombre: nombre);
  }
}
