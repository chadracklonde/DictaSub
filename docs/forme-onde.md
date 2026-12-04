# Forme d'onde réelle (EF20) : extraction des pics

État : cœur Dart et extracteur ffmpeg (ordinateur) **testés ici** ; extracteur Android **écrit mais NON VÉRIFIÉ SUR APPAREIL** (ni compilé ni exécuté : pas de SDK Android dans l'environnement de développement).

## 1. Comparaison des options (vérifiée sur pub.dev et dans les sources, 4 déc. 2026)

| Option | Version, maintenance | Licence | Vidéo | `content://` | Verdict |
|---|---|---|---|---|---|
| `just_waveform` 0.0.7 | publiée le 30 mars 2025 (R. Heise) ; Android, iOS, macOS | MIT | `MediaExtractor` + `MediaCodec` : lit la première piste audio, donc une vidéo en principe | **Non** : `setDataSource(chemin)` seulement | Écartée : chemin seul, une seule passe sans pics partiels ni reprise, résultat écrit à la fin, boucle de décodage qui abandonne après 100 tours sans sortie |
| `audio_waveforms` 2.0.2 | janv. 2026 (Simform) ; Android, iOS | MIT | Extracteur Android à base de `MediaExtractor` | Oui côté Android (`setDataSource(context, uri, null)`) | Écartée : bibliothèque d'enregistrement et de lecture, lourde pour ce seul besoin, API pensée pour des fichiers audio et des forme d'onde dessinées, pas de pics par blocs reprenables |
| `waveform_extractor` 1.2.8 (sur Amplituda) | févr. 2026 ; Android seulement | MIT (plugin) ; Amplituda Apache-2.0 | Amplituda embarque des binaires FFmpeg (configuration non vérifiée) | Chemin | Écartée : dépendance à un fork (`com.github.MSOB7YY:Amplituda`), binaires FFmpeg dont la licence réelle n'est pas vérifiée |
| `ffmpeg_kit_flutter` 6.0.3 | **abandonné** (discontinued) | LGPL-3.0 (variantes GPL) | oui | — | Écartée : abandonné, risque de licence |
| `ffmpeg_kit_flutter_new` 5.0.0 | nov. 2026 | LGPL-3.0, annonce « full GPL » dans sa description | oui | — | Écartée : licence copyleft à trancher, gros binaire ; à ne reconsidérer qu'après vérification |
| **MediaExtractor + MediaCodec (Kotlin, ce dépôt)** | API de la plateforme Android, aucune dépendance | aucune dépendance ajoutée | oui (piste audio d'une vidéo) | oui (`setDataSource(context, uri, null)`) | **Retenue** |

Aucune clause copyleft n'entre dans l'app : aucune dépendance ajoutée à `pubspec.yaml` ni à Gradle. FFmpeg n'est pas embarqué dans l'app Android. Sur ordinateur, `ffmpeg` n'est qu'un programme externe appelé pour la référence et les essais (il n'est pas distribué avec l'app ; à décider pour Windows/macOS).

Limites de l'option retenue : les codecs audio dépendent de l'appareil (AAC, MP3, Opus, Vorbis, FLAC sont sûrs sur Android 5+ ; AC-3/E-AC-3/DTS peuvent manquer, l'extraction échoue alors proprement et l'onde reste plate) ; un décodeur peut sortir du PCM flottant (géré) ; reprise par `seekTo(PREVIOUS_SYNC)` puis rejet des échantillons avant le point voulu (la précision de l'horodatage de sortie varie selon le codec).

## 2. Architecture

```
vidéo (chemin ou content://)
   └─ ExtracteurPics.extraire()         flux de crêtes linéaires (0..32768), 1 par fenêtre de 20 ms
        ├─ ExtracteurFfmpeg             Dart pur, ffmpeg -> PCM mono 8 kHz s16le en flux  (testé)
        └─ ExtracteurAndroid            EventChannel -> OndeAndroid.kt (MediaCodec)        (NON VÉRIFIÉ)
   └─ extraireVersFichier / ExtractionOnde.lancer     isolate, progression, annulation
        └─ EcrivainPics                 <cache>.pics.partiel -> renommage en <cache>.pics
   └─ SourceOndeFichier : SourceOnde    lit seulement la fenêtre demandée (accès aléatoire)
```

- Fichiers : `app/lib/onde/format_pics.dart`, `accumulateur_cretes.dart`, `ecrivain_pics.dart`, `source_onde_fichier.dart`, `extracteur_pics.dart`, `extracteur_ffmpeg.dart`, `extracteur_android.dart`, `extraction_onde.dart`. Natif : `app/android/app/src/main/kotlin/dev/dictasub/dictasub/onde/OndeAndroid.kt` (un seul fichier) ; `MainActivity.kt` n'y ajoute qu'un appel d'enregistrement.
- Format (en-tête de 40 octets versionné, puis 1 octet par fenêtre de 20 ms, soit 180 Ko par heure) : voir l'en-tête de `format_pics.dart`. Échelle en dB (plancher −50 dB = 0, pleine échelle = 1) : une voix donne 0,4 à 0,8 ; le seuil de silence 0,1 de `calage.dart` tombe vers −45 dB. **À régler sur le terrain** (bruit de fond réel).
- Mémoire constante : seul un bloc de PCM / une fenêtre en cours est en mémoire ; l'audio entier n'est jamais chargé.
- Atomicité et reprise : tout s'écrit dans `<cache>.pics.partiel` ; point de contrôle toutes les 5 s d'audio (données vidées sur disque, puis compteur d'en-tête) ; coupure brutale = reprise au dernier point, sans repartir de zéro ; fin = complétion, marquage « complet », renommage. Un fichier final est donc toujours entier.
- Invalidation : l'en-tête garde la taille et la durée de la vidéo, la fenêtre, le plancher et la version ; toute différence jette le cache.
- Cache à côté du projet : à l'appelant de choisir `cheminPics` (par ex. `<dossier du projet>/onde.pics`). La vidéo reste sur l'appareil ; rien n'est envoyé en ligne.
- Progression : `SourceOndeFichier.etat()` donne `pretJusqueMs` ; tant que l'extraction n'est pas finie, `pics()` renvoie des zéros (onde plate) au-delà.

## 3. Branchement dans l'app (pas encore fait : `app/lib/ecrans/` non modifié)

Remplacer `SourceOndeSimulee` par `SourceOndeFichier(cheminPics)` et lancer `ExtractionOnde.lancer(...)` à l'ouverture du projet (extracteur : `ExtracteurAndroid()` sur Android, `ExtracteurFfmpeg()` sur ordinateur si ffmpeg est présent, sinon onde plate). Taille : `File.length` ou la taille renvoyée par le sélecteur ; durée : celle du lecteur. Le contrôleur lit déjà la source par `pics(...)` : aucun changement d'interface.

## 4. Mesures réelles (conteneur Linux, 4 cœurs, ffmpeg 6.1)

Vidéo synthétique **hors du dépôt** : 75,0 min, 101 Mo, H.264 320x180 + AAC stéréo 44,1 kHz, parole simulée (3,5 s de son, 0,5 s de silence), générée par ffmpeg.

| Mesure | Résultat |
|---|---|
| Premiers pics prêts | 56–149 ms |
| Extraction complète (75 min) | **14,4 s** (≈ 310x temps réel) |
| Mémoire de pointe (somme du processus Dart AOT et de ffmpeg, échantillonnée toutes les 100 ms) | **68 Mo** (ffmpeg 56, Dart 12) |
| Fichier de pics | 225 040 octets (225 000 fenêtres) |
| Lecture d'une fenêtre de 14 s (50 intervalles), début / milieu / fin | 276 / 205 / 201 µs |
| Relance avec cache valide | 0 ms (aucun recalcul) |
| Reprise après `kill -9` à 6 s | partiel de 88 Ko conservé ; reprise terminée en 9,1 s au lieu de 14,4 s, fichier complet identique en taille ; part de fenêtres sonores 0,879 (attendu 0,875) |

Ces chiffres sont ceux d'un ordinateur ; **ils ne disent rien du temps ni de la batterie d'un téléphone**.

Tests (`app/test/onde/extraction_onde_test.dart`, 43 tests de `test/onde` au total) : format, quantification, découpage du PCM, atomicité, reprise après coupure, invalidation (taille, durée, fichier corrompu), lecture partielle (onde plate au-delà du prêt), isolate, progression, annulation puis reprise, erreur ffmpeg. **Justesse** : sur un WAV synthétique (tonalités 1,0–3,0 / 3,5–6,1 / 7,1–9,0 / 10,0–11,8 s), la chaîne réelle WAV → ffmpeg → isolate → fichier → `reperer` retrouve les trois silences (3,0–3,5 ; 6,1–7,1 ; 9,0–10,0 s) avec des bornes à ≤ 0,1 s, et `proposerCalage` pose la borne au centre à ≤ 0,1 s (les mêmes vérifications passent aussi sur la chaîne en mémoire).

## 5. Protocole d'essai sur téléphone (à faire : le code Android n'a jamais tourné)

1. Compiler : `flutter build apk --debug`. Toute erreur de compilation de `OndeAndroid.kt` est à corriger d'abord (le fichier n'a jamais été compilé).
2. Brancher temporairement `ExtracteurAndroid` (voir §3) avec une vidéo choisie par le sélecteur **sans copie** (URI `content://`), puis avec une copie locale. Noter : l'extraction démarre-t-elle ; durée pour une vidéo d'1 h ; l'onde se remplit-elle de gauche à droite ; temps CPU et batterie (Réglages > Batterie) ; chaleur.
3. Vérifier la justesse : une vidéo de test avec des silences aux instants connus (par ex. produite par `app/tools/generer_video_essai.sh` avec un son à trous) ; les bornes calées doivent tomber à 0,1 s près des silences.
4. Interrompre : fermer l'app de force pendant l'extraction, relancer : elle doit reprendre sans repartir de zéro (fichier `.pics.partiel`).
5. Codecs : essayer des vidéos AAC, MP3, Opus, AC-3 ; noter celles dont l'extraction échoue (l'onde reste plate, pas de plantage attendu).
6. Vidéo de plus d'1 h 30 : suivre la mémoire de l'app (`adb shell dumpsys meminfo dev.dictasub.dictasub`) ; elle doit rester stable.
7. Réglage du seuil : sur des vidéos réelles avec bruit de fond, vérifier que le seuil 0,1 trouve bien les pauses ; sinon l'ajuster ou normaliser.
