import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'preparation_export.dart';

/// Issue d'une écriture ou d'un partage.
sealed class ResultatEcriture {
  const ResultatEcriture();
}

/// Fichier écrit (ou partagé). [emplacement] est indicatif et peut être nul.
class Ecrit extends ResultatEcriture {
  const Ecrit([this.emplacement]);
  final String? emplacement;
}

/// L'utilisateur a fermé le sélecteur ou la feuille de partage.
class Annule extends ResultatEcriture {
  const Annule();
}

/// Échec d'écriture ou de partage, avec un message lisible en français.
class ErreurEcritureExport implements Exception {
  const ErreurEcritureExport(this.message);
  final String message;

  @override
  String toString() => 'ErreurEcritureExport($message)';
}

/// Écriture du fichier exporté et partage, via le mécanisme de l'appareil.
/// Interface injectable : les tests utilisent une fausse implémentation.
abstract interface class EcritureExport {
  /// Demande où enregistrer le fichier puis l'écrit.
  Future<ResultatEcriture> enregistrer(FichierExport fichier);

  /// Ouvre la feuille de partage du système avec le fichier.
  Future<ResultatEcriture> partager(FichierExport fichier);
}

/// Implémentation réelle : `file_picker` (enregistrer sous) et `share_plus`.
class EcritureExportAppareil implements EcritureExport {
  const EcritureExportAppareil();

  @override
  Future<ResultatEcriture> enregistrer(FichierExport fichier) async {
    try {
      final uri = await FilePicker.saveFile(
        fileName: fichier.nom,
        bytes: fichier.octets,
        mimeType: fichier.typeMime,
        dialogTitle: 'Enregistrer le fichier',
      );
      return uri == null ? const Annule() : Ecrit(uri.toString());
    } on Object {
      throw const ErreurEcritureExport(
        "L'appareil n'a pas pu enregistrer le fichier.",
      );
    }
  }

  @override
  Future<ResultatEcriture> partager(FichierExport fichier) async {
    try {
      // Dossier dédié, vidé avant chaque partage : l'application cible peut
      // lire le fichier après la fermeture de la feuille, on ne le supprime
      // donc pas tout de suite, mais il ne s'accumule pas non plus.
      final racine = await getTemporaryDirectory();
      final dossier = Directory(
        '${racine.path}${Platform.pathSeparator}partage_export',
      );
      if (await dossier.exists()) await dossier.delete(recursive: true);
      await dossier.create(recursive: true);
      final fic = File(
        '${dossier.path}${Platform.pathSeparator}${fichier.nom}',
      );
      await fic.writeAsBytes(fichier.octets, flush: true);
      final r = await SharePlus.instance.share(
        ShareParams(
          files: [XFile(fic.path, mimeType: fichier.typeMime)],
          title: fichier.nom,
        ),
      );
      return r.status == ShareResultStatus.dismissed
          ? const Annule()
          : const Ecrit();
    } on Object {
      throw const ErreurEcritureExport(
        "Le partage n'a pas pu s'ouvrir sur cet appareil.",
      );
    }
  }
}
