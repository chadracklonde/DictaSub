import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:android_file_picker/android_file_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:stockage/stockage.dart';

import 'depot_projets.dart';
import 'depot_projets_stockage.dart';

/// Ouvre le stockage de l'application (base SQLite et clips dans le dossier
/// privé de l'application) et en fait un [DepotProjets]. Le stockage reprend
/// les écritures interrompues à l'ouverture ; `DepotProjets.recuperer()` en
/// rend le rapport.
///
/// Non vérifié sur Android à ce jour : `sqlite3_flutter_libs` doit fournir la
/// bibliothèque SQLite native et `path_provider` le dossier de l'application.
Future<DepotProjets> ouvrirDepotParDefaut({Directory? racine}) async {
  final dossier = racine ??
      Directory(p.join((await getApplicationSupportDirectory()).path,
          'dictasub'));
  final stockage = await Stockage.ouvrir(dossier);
  return DepotProjetsStockage(stockage);
}

/// Choix d'une vidéo par file_picker, sans copie dans le cache (une vidéo de
/// plus d'une heure ferait des Go dupliqués). La taille vient du sélecteur.
class SelecteurVideoFilePicker implements SelecteurVideoProjet {
  const SelecteurVideoFilePicker();

  @override
  Future<VideoDesignee?> choisir() async {
    final res = await FilePicker.pickFiles(
      type: FileType.video,
      androidOptions: FilePickerAndroidOptions(
        safOptions: AndroidSAFOptions(
          copyToCache: false,
          grant: AndroidSAFGrant.lifetime,
        ),
      ),
    );
    if (res.isEmpty) return null;
    final f = res.first;
    final taille = f.lengthSync() ?? await f.length();
    if (taille == null) {
      throw const ErreurVideo(
          'La taille de cette vidéo est illisible. Choisissez-en une autre.');
    }
    return VideoDesignee(
      source: f.path ?? f.uri.toString(),
      nom: f.name,
      tailleOctets: taille,
    );
  }
}

/// Durée d'une vidéo lue par media_kit (libmpv) : la vidéo est ouverte par
/// chemin, jamais chargée en mémoire.
class SondeDureeMediaKit implements SondeDuree {
  const SondeDureeMediaKit({this.delai = const Duration(seconds: 15)});
  final Duration delai;

  @override
  Future<int?> dureeMs(String source) async {
    final lecteur = Player();
    try {
      final fin = Completer<int?>();
      final abo = lecteur.stream.duration.listen((d) {
        if (d > Duration.zero && !fin.isCompleted) {
          fin.complete(d.inMilliseconds);
        }
      });
      final err = lecteur.stream.error.listen((_) {
        if (!fin.isCompleted) fin.complete(null);
      });
      await lecteur.open(Media(source), play: false);
      try {
        return await fin.future.timeout(delai, onTimeout: () => null);
      } finally {
        await abo.cancel();
        await err.cancel();
      }
    } catch (_) {
      return null;
    } finally {
      await lecteur.dispose();
    }
  }
}

/// Fichier choisi (SRT, fichier projet), lu à la demande.
class DocumentChoisi {
  const DocumentChoisi({required this.nom, required this.lire});
  final String nom;
  final Future<Uint8List> Function() lire;
}

/// Choix d'un fichier document (abstrait pour les tests).
abstract class SelecteurDocument {
  /// `null` si l'utilisateur annule. [extensions] sans point : `['srt']`.
  Future<DocumentChoisi?> choisir({required List<String> extensions});
}

class SelecteurDocumentFilePicker implements SelecteurDocument {
  const SelecteurDocumentFilePicker();

  @override
  Future<DocumentChoisi?> choisir({required List<String> extensions}) async {
    final res = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: extensions,
    );
    if (res.isEmpty) return null;
    final f = res.first;
    return DocumentChoisi(nom: f.name, lire: f.readAsBytes);
  }
}
