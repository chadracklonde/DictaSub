import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../reglages/service_reglages.dart';
import 'fournisseur_moteur.dart';

/// Moteur en ligne : ElevenLabs Scribe (`POST /v1/speech-to-text`).
///
/// * La clé vient des Réglages au moment de l'envoi ; elle n'est ni gardée
///   dans l'objet, ni journalisée, ni reprise dans un message d'erreur.
/// * Seul l'audio dicté (le clip WAV) est envoyé, jamais la vidéo.
/// * Une panne réseau lève [ErreurReseauTranscription] (bascule locale
///   possible en mode automatique).
class MoteurScribe implements FournisseurMoteur {
  MoteurScribe({
    required this.reglages,
    http.Client? client,
    this.modele = 'scribe_v3',
    this.delai = const Duration(seconds: 60),
    Uri? adresse,
  }) : _client = client ?? http.Client(),
       _adresse =
           adresse ?? Uri.https('api.elevenlabs.io', '/v1/speech-to-text');

  final ServiceReglages reglages;
  final String modele;
  final Duration delai;
  final http.Client _client;
  final Uri _adresse;

  @override
  ModeTranscription get mode => ModeTranscription.enLigne;

  @override
  Future<bool> disponible() async => true; // le réseau se constate à l'envoi

  /// Codes de langue de l'application -> ISO 639-3 attendus par Scribe.
  /// Une langue inconnue n'est pas forcée : Scribe la détecte.
  static String? codeScribe(String? langue) => switch (langue) {
    'fr' => 'fra',
    'en' => 'eng',
    'sw' => 'swa',
    _ => null,
  };

  @override
  Future<ResultatTranscription> transcrire({
    required String cheminAudio,
    required Duration duree,
    String? langue,
  }) async {
    final cle = await reglages.cleAcces();
    if (cle == null) {
      throw const ErreurTranscription(
        'Aucune clé n\'est enregistrée dans les Réglages.',
      );
    }
    final fichier = File(cheminAudio);
    if (!await fichier.exists()) {
      throw const ErreurTranscription('Le clip audio est introuvable.');
    }

    final requete = http.MultipartRequest('POST', _adresse)
      ..headers['xi-api-key'] = cle
      ..fields['model_id'] = modele
      ..fields['tag_audio_events'] = 'false'
      ..files.add(await http.MultipartFile.fromPath('file', cheminAudio));
    final code = codeScribe(langue);
    if (code != null) requete.fields['language_code'] = code;

    final int statut;
    final String corps;
    try {
      final flux = await _client.send(requete).timeout(delai);
      statut = flux.statusCode;
      // Décodage UTF-8 explicite : sans « charset » dans l'en-tête, la
      // bibliothèque HTTP lirait du Latin-1 et corromprait les accents.
      corps = utf8.decode(
        await flux.stream.toBytes().timeout(delai),
        allowMalformed: true,
      );
    } on TimeoutException {
      throw const ErreurReseauTranscription(
        'Le service de transcription ne répond pas (délai dépassé).',
      );
    } on SocketException {
      throw const ErreurReseauTranscription(
        'Pas de connexion à Internet : transcription en ligne impossible.',
      );
    } on http.ClientException {
      throw const ErreurReseauTranscription(
        'Connexion interrompue pendant l\'envoi de l\'audio.',
      );
    }

    if (statut == 200) {
      return ResultatTranscription(_texte(corps), mode: ModeTranscription.enLigne);
    }
    throw ErreurTranscription(_messageHttp(statut));
  }

  static String _texte(String corps) {
    // Extraction minimale sans dépendance : le champ « text » du JSON.
    final decode = _decoderJson(corps);
    final t = decode is Map ? decode['text'] : null;
    return t is String ? t.trim() : '';
  }

  static Object? _decoderJson(String s) {
    try {
      return jsonDecode(s);
    } catch (_) {
      return null;
    }
  }

  /// Message lisible selon le code HTTP ; jamais le contenu de la réponse ni
  /// la clé.
  static String _messageHttp(int code) => switch (code) {
    401 || 403 =>
      'ElevenLabs a refusé la clé. Vérifiez-la dans les Réglages.',
    402 => 'Le crédit ou l\'abonnement ElevenLabs est épuisé.',
    422 => 'ElevenLabs n\'a pas pu lire ce clip audio.',
    429 => 'Trop de demandes envoyées à ElevenLabs. Réessayez dans un moment.',
    >= 500 => 'Le service ElevenLabs a un problème (code $code). Réessayez.',
    _ => 'La transcription a échoué (code $code).',
  };
}
