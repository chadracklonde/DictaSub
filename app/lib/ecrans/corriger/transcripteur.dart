import 'package:dictasub/dictee/clips.dart';

/// Transforme un clip dicté en texte.
///
/// La transcription réelle (moteur en ligne ou local) n'existe pas encore :
/// l'écran Corriger ne connaît que cette interface, un faux sert aux tests.
/// L'implémentation peut échouer (réseau coupé) en levant une exception ; le
/// clip reste alors sur le disque et la redictée peut être relancée.
abstract interface class Transcripteur {
  Future<String> transcrire(ClipDictee clip);
}
