import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

/// Suffixe des fichiers en cours d'écriture ; ils sont supprimés au démarrage.
const String suffixeTemporaire = '.tmp';

/// Écrit [octets] dans [destination] de façon atomique : fichier temporaire
/// dans le même dossier, synchronisation sur le disque, puis renommage.
/// Après un arrêt brutal, [destination] est soit absent, soit complet.
Future<void> ecrireAtomique(File destination, Uint8List octets) async {
  await destination.parent.create(recursive: true);
  final temp = File('${destination.path}$suffixeTemporaire');
  final f = await temp.open(mode: FileMode.write);
  try {
    await f.writeFrom(octets);
    await f.flush(); // fsync
  } finally {
    await f.close();
  }
  await temp.rename(destination.path);
}

/// Copie [source] vers [destination] de façon atomique, sans tout charger en
/// mémoire.
Future<void> copierAtomique(File source, File destination) async {
  await destination.parent.create(recursive: true);
  final temp = File('${destination.path}$suffixeTemporaire');
  final entree = await source.open();
  final sortie = await temp.open(mode: FileMode.write);
  try {
    final tampon = Uint8List(64 * 1024);
    while (true) {
      final n = await entree.readInto(tampon);
      if (n == 0) break;
      await sortie.writeFrom(tampon, 0, n);
    }
    await sortie.flush();
  } finally {
    await entree.close();
    await sortie.close();
  }
  await temp.rename(destination.path);
}

/// Chemin relatif (séparateur `/`) d'un clip dans le dossier du projet.
String cheminRelatifClip(String nomFichier) => 'clips/$nomFichier';

/// Refuse tout chemin relatif qui sortirait du dossier du projet.
String verifierCheminRelatif(String relatif) {
  final norme = p.posix.normalize(relatif);
  if (p.posix.isAbsolute(norme) || norme == '..' || norme.startsWith('../')) {
    throw ArgumentError('Chemin de clip invalide : $relatif');
  }
  return norme;
}
