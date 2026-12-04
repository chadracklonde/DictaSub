import 'package:android_file_picker/android_file_picker.dart';
import 'package:file_picker/file_picker.dart';

/// Vidéo choisie : [source] est un chemin ou une URI `content://`.
class VideoChoisie {
  const VideoChoisie({required this.source, required this.nom});
  final String source;
  final String nom;
}

/// Choix d'une vidéo sur l'appareil (abstrait pour les tests).
abstract class SelecteurVideo {
  /// Renvoie la vidéo choisie, ou `null` si l'utilisateur annule.
  Future<VideoChoisie?> choisir();
}

/// Sélecteur réel : file_picker, sans copie dans le cache (une vidéo de plus
/// d'une heure ferait des Go dupliqués). On reçoit le chemin d'origine, ou
/// l'URI `content://` sur Android, qu'on donne telle quelle au lecteur.
class SelecteurFilePicker implements SelecteurVideo {
  const SelecteurFilePicker();

  @override
  Future<VideoChoisie?> choisir() async {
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
    final source = f.path ?? f.uri.toString();
    return VideoChoisie(source: source, nom: f.name);
  }
}
