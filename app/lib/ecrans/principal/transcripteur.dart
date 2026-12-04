import 'dart:async';

import 'package:flutter/foundation.dart';

/// Moteur utilisé pour une transcription.
enum ModeTranscription { enLigne, local }

/// Texte reconnu dans un clip dicté. La machine transcrit, elle ne traduit
/// pas (EF5).
class ResultatTranscription {
  const ResultatTranscription(this.texte, {this.mode = ModeTranscription.local});

  final String texte;
  final ModeTranscription mode;
}

/// La transcription a échoué. [message] est lisible par l'utilisateur ; le
/// clip audio reste sur le disque.
class ErreurTranscription implements Exception {
  const ErreurTranscription(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Aucun moteur de transcription n'est configuré (cas de la production tant
/// que le LOT 6 n'est pas livré, ou réglages qui n'en autorisent aucun).
/// Ce n'est pas une panne : le sous-titre est posé avec son audio et le texte
/// s'écrit au clavier.
class MoteurNonConfigure extends ErreurTranscription {
  const MoteurNonConfigure([
    super.message = 'Aucun moteur de transcription n\'est configuré pour '
        'l\'instant.',
  ]);
}

/// Transcription d'un clip audio déjà écrit sur le disque (LOT 6 : moteur en
/// ligne ou local, bascule automatique). L'écran ne connaît que cette
/// interface.
abstract class Transcripteur {
  /// Transcrit le fichier WAV [cheminAudio]. Lève [ErreurTranscription] en
  /// cas d'échec ; un texte vide veut dire qu'aucune parole n'a été reconnue.
  Future<ResultatTranscription> transcrire({
    required String cheminAudio,
    required Duration duree,
    String? langue,
  });
}

/// Faux transcripteur pour les tests et les essais : renvoie des textes
/// choisis d'avance, après un délai, ou échoue sur demande.
class TranscripteurFactice implements Transcripteur {
  TranscripteurFactice({
    Iterable<String> textes = const ['Ceci est la traduction dictée du passage.'],
    this.delai = Duration.zero,
    this.mode = ModeTranscription.enLigne,
  }) : _textes = List.of(textes);

  final List<String> _textes;
  final Duration delai;
  final ModeTranscription mode;

  /// Si non nul, la transcription suivante échoue avec ce message.
  String? echec;

  /// Chemins transcrits, dans l'ordre.
  final List<String> appels = [];

  @override
  Future<ResultatTranscription> transcrire({
    required String cheminAudio,
    required Duration duree,
    String? langue,
  }) async {
    appels.add(cheminAudio);
    if (delai > Duration.zero) await Future<void>.delayed(delai);
    final e = echec;
    if (e != null) throw ErreurTranscription(e);
    final texte = _textes.length > 1 ? _textes.removeAt(0) : _textes.first;
    return ResultatTranscription(texte, mode: mode);
  }
}

/// État de la connexion, pour l'indicateur « En ligne / Hors ligne » (EF8).
/// La transcription choisit seule son moteur ; ceci ne sert qu'à informer.
abstract interface class EtatConnexion implements ValueListenable<bool> {}

/// Connexion pilotée à la main (maquette : un toucher simule le changement).
class ConnexionSimulee extends ValueNotifier<bool> implements EtatConnexion {
  ConnexionSimulee({bool enLigne = true}) : super(enLigne);

  void basculer() => value = !value;
}
