import '../dictee/clips.dart';
import '../ecrans/corriger/transcripteur.dart' as corriger;
import '../ecrans/principal/transcripteur.dart';
import '../reglages/preferences.dart';
import '../reglages/service_reglages.dart';

export '../ecrans/principal/transcripteur.dart'
    show
        ErreurTranscription,
        ModeTranscription,
        MoteurNonConfigure,
        ResultatTranscription,
        Transcripteur;

/// Un moteur de transcription concret (LOT 6) : Scribe, gpt-transcribe, ou
/// Whisper local. Le LOT 6 n'a qu'à implémenter cette interface ; le choix
/// entre moteurs se fait dans [TranscripteurSelonReglages], d'après les
/// Réglages.
///
/// Règles pour un moteur en ligne : la clé s'obtient par
/// `ServiceReglages.cleAcces()` au moment de l'envoi (jamais stockée dans le
/// moteur, jamais journalisée) ; seul l'audio dicté est envoyé, jamais la
/// vidéo ; une panne réseau lève [ErreurTranscription] avec [reseau] vrai
/// pour permettre la bascule locale.
abstract interface class FournisseurMoteur {
  ModeTranscription get mode;

  /// Vrai si le moteur peut travailler maintenant (modèle local installé,
  /// par exemple). Un moteur en ligne rend vrai : le réseau se constate à
  /// l'envoi.
  Future<bool> disponible();

  Future<ResultatTranscription> transcrire({
    required String cheminAudio,
    required Duration duree,
    String? langue,
  });
}

/// Panne réseau d'un moteur en ligne : autorise la bascule vers le local.
class ErreurReseauTranscription extends ErreurTranscription {
  const ErreurReseauTranscription(super.message);
}

/// Production actuelle : aucun moteur. Le sous-titre est posé avec son clip
/// audio, le texte est à saisir au clavier.
class TranscripteurNonConfigure implements Transcripteur {
  const TranscripteurNonConfigure();

  @override
  Future<ResultatTranscription> transcrire({
    required String cheminAudio,
    required Duration duree,
    String? langue,
  }) async => throw const MoteurNonConfigure();
}

/// Choisit le moteur selon les Réglages :
///
/// * `localImpose` : moteur local seul, aucun envoi ;
/// * `enLigne` : moteur en ligne seul, si le garde-fou
///   (`peutEnvoyerEnLigne` : clé, plafond) l'autorise ;
/// * `automatique` : en ligne si autorisé, sinon (ou en cas de panne réseau)
///   local.
///
/// Sans moteur correspondant, lève [MoteurNonConfigure] (sans bloquer).
class TranscripteurSelonReglages implements Transcripteur {
  TranscripteurSelonReglages({
    required this.reglages,
    this.enLigne,
    this.local,
  });

  final ServiceReglages reglages;
  final FournisseurMoteur? enLigne;
  final FournisseurMoteur? local;

  @override
  Future<ResultatTranscription> transcrire({
    required String cheminAudio,
    required Duration duree,
    String? langue,
  }) async {
    Future<ResultatTranscription> avec(FournisseurMoteur m) => m.transcrire(
      cheminAudio: cheminAudio,
      duree: duree,
      langue: langue,
    );

    final choix = reglages.preferences.moteur;
    final l = local;
    final e = enLigne;

    if (choix == MoteurTranscription.localImpose) {
      if (l == null || !await l.disponible()) {
        throw const MoteurNonConfigure(
          'Le mode « local imposé » est choisi mais aucun moteur local n\'est '
          'installé.',
        );
      }
      return avec(l);
    }

    final decision = e == null
        ? const DecisionEnLigne.refusee(MotifRefusEnLigne.pasDeCle)
        : await reglages.peutEnvoyerEnLigne();

    if (choix == MoteurTranscription.enLigne) {
      if (e == null) throw const MoteurNonConfigure();
      if (!decision.autorise) {
        throw ErreurTranscription(_messageRefus(decision.motif!));
      }
      return avec(e);
    }

    // Automatique.
    if (e != null && decision.autorise) {
      try {
        return await avec(e);
      } on ErreurReseauTranscription {
        if (l == null || !await l.disponible()) rethrow;
      }
    }
    if (l != null && await l.disponible()) return avec(l);
    if (e == null && l == null) throw const MoteurNonConfigure();
    if (!decision.autorise && decision.motif != null) {
      throw ErreurTranscription(_messageRefus(decision.motif!));
    }
    throw const MoteurNonConfigure();
  }

  static String _messageRefus(MotifRefusEnLigne m) => switch (m) {
    MotifRefusEnLigne.localImpose =>
      'Le mode « local imposé » interdit l\'envoi en ligne.',
    MotifRefusEnLigne.pasDeCle =>
      'Aucune clé n\'est enregistrée dans les Réglages.',
    MotifRefusEnLigne.plafondAtteint =>
      'Le plafond de dépense en ligne est atteint.',
    MotifRefusEnLigne.depenseIllisible =>
      'La dépense en ligne est illisible : envoi bloqué par prudence.',
  };
}

/// Adaptation pour l'écran Corriger, dont l'interface prend un clip et rend
/// du texte.
class TranscripteurPourCorriger implements corriger.Transcripteur {
  TranscripteurPourCorriger(this._t, {this.langue});

  final Transcripteur _t;
  final String? langue;

  @override
  Future<String> transcrire(ClipDictee clip) async => (await _t.transcrire(
    cheminAudio: clip.cheminUtile,
    duree: clip.dureeUtile,
    langue: langue,
  )).texte;
}
