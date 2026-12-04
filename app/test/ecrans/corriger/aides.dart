import 'package:dictasub/dictee/clips.dart';
import 'package:dictasub/ecrans/corriger/controleur_corriger.dart';
import 'package:dictasub/ecrans/corriger/transcripteur.dart';
import 'package:edition/edition.dart';
import 'package:modele/modele.dart';

const texteLong =
    'Voici une phrase fictive assez longue pour dépasser deux lignes, afin de '
    'montrer comment l’application propose de la découper.';

/// Document de test : « b » est le sous-titre corrigé (30 s à 40 s).
Document documentDeTest() => Document.depuis(const [
  SousTitre(id: 'a', debutMs: 10000, finMs: 20000, texte: 'Bonjour à tous.'),
  SousTitre(
    id: 'b',
    debutMs: 30000,
    finMs: 40000,
    texte: 'Texte normal.',
    clipAudio: 'clips/b.wav',
  ),
  SousTitre(id: 'c', debutMs: 40000, finMs: 45000, texte: 'Voisin de droite.'),
  SousTitre(
    id: 'v',
    debutMs: 50000,
    finMs: 52000,
    texte: 'Un texte de soixante caractères environ, trop dense ici.',
  ),
]);

/// Transcripteur factice : renvoie un texte fixe ou échoue.
class TranscripteurFactice implements Transcripteur {
  TranscripteurFactice([this.texte = 'Texte redicté.']);
  String texte;
  Object? echec;
  final List<ClipDictee> appels = [];

  @override
  Future<String> transcrire(ClipDictee clip) async {
    appels.add(clip);
    if (echec != null) throw echec!;
    return texte;
  }
}

ClipDictee clipDeTest({String id = 'clip1', bool voix = true}) => ClipDictee(
  id: id,
  cheminOriginal: 'clips/$id.wav',
  dureeOriginale: const Duration(seconds: 3),
  cheminNettoye: 'clips/$id.net.wav',
  voixDetectee: voix,
);

ControleurCorriger controleurDeTest({
  String id = 'b',
  Document? document,
  TranscripteurFactice? transcripteur,
  List<Edition>? sauvegardes,
}) {
  var n = 0;
  return ControleurCorriger(
    edition: Edition(document ?? documentDeTest()),
    idSousTitre: id,
    transcripteur: transcripteur ?? TranscripteurFactice(),
    genererId: () => 'neuf${++n}',
    surChangement: sauvegardes?.add,
  );
}
