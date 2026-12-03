# DictaSub – Choix techniques recommandés

Propositions du 3 décembre 2026, à confirmer par des essais. Les prix et les capacités des moteurs sont à revérifier avant de décider.

| Décision | Choix | Raison ou réserve |
| --- | --- | --- |
| Framework | Flutter : Android d'abord, puis Windows et macOS, iPhone à décider | Code commun |
| Lecteur vidéo | [media_kit](https://pub.dev/packages/media_kit) | Couvre les cibles ; licence de libmpv à vérifier |
| Transcription en ligne | [ElevenLabs Scribe v3](https://elevenlabs.io/docs/overview/capabilities/speech-to-text) | Swahili et lingala listés ; qualité à tester |
| Secours en ligne | [OpenAI gpt-transcribe](https://developers.openai.com/api/docs/guides/speech-to-text) | Swahili non confirmé |
| Transcription locale | [whisper.cpp](https://github.com/ggml-org/whisper.cpp) | Fonctionne sur toutes les plateformes |
| Modèles locaux | PC modeste : small ; PC puissant ou Apple Silicon : large-v3-turbo ; Android : base ou small | Seuils à mesurer |
| Dictée | Un clip audio par sous-titre, silences coupés | Calage indépendant du moteur ; casque conseillé |
| Export | SRT et VTT ; incrustation avec FFmpeg après la V1, sur ordinateur d'abord | [Licences FFmpeg](https://ffmpeg.org/legal.html) à respecter |
| Clés d'accès | Clé partagée saisie dans l'app, stockage sécurisé, plafond de dépense ; serveur intermédiaire avec quotas si diffusion élargie | Aucune clé intégrée à l'application |
| Stockage | Base SQLite locale (drift), clips audio en fichiers, vidéo référencée | Aucun cloud obligatoire |

## Risques

- Le kingwana et le mélange avec le français risquent d'être mal transcrits.
- La qualité du swahili avec un petit modèle local n'est pas vérifiée.
- La dernière version de media_kit datait d'environ 11 mois.
- L'incrustation vidéo sur mobile et les licences associées restent à étudier.

## Tests à faire d'abord

- [ ] 30 clips réels (français, anglais, swahili, kingwana, noms propres, bruit) sur Scribe, gpt-transcribe et Whisper.
- [ ] Vitesse et mémoire sur les appareils réellement utilisés.
- [ ] Prototype lecture, pause, dictée : précision du calage.
- [ ] Vidéo de plus d'une heure : fluidité, forme d'onde, sauvegarde.
- [ ] Coupure réseau pendant un envoi.

## Références

- [Subtitle Edit, forme d'onde](https://niksedk.github.io/subtitleedit-avalonia/features/audio-visualizer.html)
- [Aegisub](https://aegisub.org/docs/latest/highlights/)
- [Happy Scribe](https://www.happyscribe.com/features/subtitle-editor)
