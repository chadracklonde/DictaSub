# DictaSub – Essai du lecteur media_kit (LOT 2)

Version du 4 décembre 2026. Code : `app/lib/essai_lecteur/`, scripts : `app/tools/`.

## Résumé

- Sur Linux (ordinateur, sans écran), media_kit 1.2.6 ouvre une vidéo de 75 min en 0,1 à 0,15 s, saute à des positions aléatoires sans échec, et la mémoire reste stable (environ 380 à 450 Mo) : la vidéo n'est pas chargée en mémoire.
- **Rien n'est vérifié sur Android** : pas de SDK ici et le téléchargement des bibliothèques libmpv Android (GitHub) est bloqué dans cet environnement. L'essai décisif reste à faire sur le téléphone (protocole plus bas).
- La licence de libmpv n'est pas tranchée : mpv est en GPL par défaut et en LGPL seulement si compilé ainsi ; la licence réelle des binaires fournis par media_kit n'est pas documentée. À vérifier avant toute diffusion hors du cercle de Chadrack Londe.
- Recommandation provisoire : garder media_kit pour le prototype Android, décision définitive après l'essai sur téléphone.

## Méthode

1. `app/tools/generer_video_essai.sh` génère avec ffmpeg, hors du dépôt, une vidéo synthétique de 4 500 s (1 h 15) : 640x360, 15 i/s, H.264 + AAC, image clé toutes les 2 s, compteur de temps incrusté, 502 Mo.
2. L'application (build release Linux) lit la variable `ESSAI_CHEMIN` et lance `BancEssai` (`banc_essai.dart`), qui écrit une ligne JSON `ESSAI ...` par étape :
   - ouverture jusqu'à la connaissance de la durée ;
   - lecture normale 15 s ;
   - 30 sauts à des positions pseudo-aléatoires (graine 42, donc reproductible) ; le délai est mesuré jusqu'à ce que 0,5 s de vidéo après la cible ait été lue : il inclut donc 500 ms de lecture, et le délai réel est d'environ 25 à 50 ms ;
- lecture accélérée 16x pendant 120 s (environ 32 min de vidéo) pour voir si la mémoire monte ;
   - saut près de la fin, retour au début.
3. `app/tools/essai_charge_linux.sh` enchaîne tout (génération, build, Xvfb, relevé de la mémoire du processus chaque seconde) : `app/tools/essai_charge_linux.sh [vidéo.mp4]`.

Première version de la mesure des sauts : elle donnait 7 ms parce que mpv annonce la position cible dès la commande. Elle a été corrigée (attente de 0,5 s de lecture réelle) ; seuls les résultats corrigés sont rapportés.

## Environnement des mesures

Conteneur Linux x64, 4 cœurs, 15 Go de mémoire, Flutter 3.50.1, media_kit 1.2.6 / media_kit_video 2.0.1, libmpv du système (Ubuntu 24.04 : mpv 0.37.0, FFmpeg 6.1.1), rendu logiciel Mesa sous Xvfb (pas de GPU). Build release.

## Résultats réels (Linux)

| Mesure | Série 2 | Série 3 |
| --- | --- | --- |
| Ouverture (durée connue) | 89 ms | 156 ms |
| Lecture 15 s | position 14 s | position 14 s |
| 30 sauts : échecs | 0 | 0 |
| Délai médian (inclut 500 ms de lecture) | 550 ms | 525 ms |
| Délai p95 / max | 592 / 633 ms | 563 / 564 ms |
| Lecture 16x, 120 s | position 1 920 s, mémoire 439-452 Mo | position 1 919 s, mémoire 367-381 Mo |
| Mémoire après ouverture | 309 Mo | 304 Mo |
| Pic de mémoire (relevé externe) | 455 Mo | 397 Mo |

La mémoire monte une fois à l'ouverture et à la mise en lecture (tampon de mpv, interface Flutter), puis reste plate sur 120 s à 16x et après 30 sauts : pas de fuite visible. Le fichier fait 502 Mo et la mémoire ne le suit pas. Un premier passage (série 1, avant la correction de la mesure des sauts) a donné un pic de 482 Mo.

## Ce qui n'est pas vérifié

- Android : aucune compilation ni exécution. Le SDK Android est absent ; `dl.google.com` est joignable mais les jars libmpv que Gradle télécharge depuis GitHub (`media-kit/libmpv-android-video-build`) sont refusés (403) dans cet environnement.
- Le workflow `.github/workflows/apk.yml` n'a jamais tourné : il n'a pas été testé sur GitHub Actions.
- Windows et macOS : non essayés.
- Ouverture d'une vidéo par URI `content://` sur Android (voir ci-dessous) : inconnu.
- Vidéo réelle (1080p, téléphone), décodage matériel, fluidité de l'image, forme d'onde, batterie, chaleur.
- Sous Linux, rendu logiciel et vidéo synthétique basse résolution : les chiffres de mémoire et de saut ne se transposent pas tels quels à un téléphone.

## Point d'attention : sélecteur de fichiers Android

Par défaut, `file_picker` copie le fichier choisi dans le cache de l'appli. Pour une vidéo de plus d'une heure, cela veut dire plusieurs Go dupliqués et une longue attente. La page d'essai utilise `copyToCache: false` (réglable par un interrupteur) : on reçoit alors une URI `content://`, qu'il faut donner telle quelle à libmpv. Si libmpv ne sait pas la lire sur Android, il faudra soit activer la copie, soit passer par un descripteur de fichier (code natif). C'est le premier point à vérifier sur le téléphone.

## Licence de libmpv (sources consultées le 4 décembre 2026)

- Fichier `Copyright` de mpv : mpv est sous GPL version 2 ou ultérieure par défaut ; il est sous LGPL 2.1 ou ultérieure s'il est compilé avec `-Dgpl=false`. Ce commutateur seul ne vaut pas concession de licence LGPL, et les bibliothèques liées (FFmpeg compilé en GPL, par exemple) peuvent imposer la GPL.
- Paquets Dart de media_kit : licence MIT, mais cela ne couvre que le code Dart et l'adaptation, pas les binaires libmpv qu'ils téléchargent.
- Android : les binaires viennent de `media-kit/libmpv-android-video-build` (dernière version publiée 1.1.11 en janvier 2026 ; le paquet Android utilise la 1.1.7). Son fichier LICENSE donne le texte MIT pour les variantes « default » et « full », et la GPL v3 pour la variante « encoders-gpl ». Ce texte porte sur les scripts de compilation : il ne dit pas sous quelle licence sont les binaires.
- Windows : les binaires viennent de `media-kit/libmpv-win32-video-build`, dépôt archivé depuis le 9 octobre 2024, dernière version du 24 septembre 2023 (donc ancienne). Licence des binaires non vérifiée.
- Linux (cet essai) : libmpv du système. La commande `ffmpeg` d'Ubuntu est configurée avec `--enable-gpl` ; la configuration de libmpv d'Ubuntu ne mentionne pas `-Dgpl=false`. Ce n'est pas ce que livrerait media_kit.
- Conséquence pratique, à confirmer par un juriste : si les binaires sont en GPL et que l'APK est donné à des tiers, l'application entière doit être proposée sous GPL avec ses sources. Pour quelques collègues de confiance, le risque est faible mais pas nul. Avant une diffusion plus large : vérifier la configuration réelle des binaires (la ligne `infos_libmpv` du banc d'essai affiche `mpv-configuration`, mais la licence de FFmpeg ne s'y lit pas toujours), ou compiler libmpv et FFmpeg en LGPL soi-même.

## État de maintenance de media_kit

- `media_kit` 1.2.6 publié le 13 décembre 2025, soit environ 12 mois avant cet essai ; `media_kit_video` 2.0.1 ; 48 versions au total.
- Dépôt `media-kit/media-kit` : non archivé, dernier push le 23 novembre 2026, 1 861 étoiles, 381 tickets et demandes ouverts. Projet vivant mais lent, avec un seul mainteneur historique. À noter : un ticket « vidéo noire sur appareil réel Android » (n° 837) est ouvert.
- Les binaires Windows sont figés depuis 2023 et leur dépôt est archivé : point de fragilité pour le portage Windows.
- Le bon fonctionnement du template (Flutter 3.50.1, `material_ui`) avec media_kit a été constaté sur Linux seulement.

## Recommandation

1. Garder media_kit pour le LOT 3 (prototype Android) : il couvre toutes les cibles et la lecture par chemin se comporte bien sur Linux.
2. Ne pas figer le choix avant l'essai sur téléphone ci-dessous. L'ouverture par `content://` et le décodage matériel sont les deux inconnues.
3. Alternative si l'essai échoue ou si la licence pose problème : `video_player` officiel (ExoPlayer sur Android, AVFoundation sur macOS, licences permissives, maintenu par l'équipe Flutter). Il couvre Android et macOS ; Windows et Linux passent par des implémentations de la communauté, plus limitées. Compromis possible : `video_player` sur Android, media_kit sur ordinateur. Ce choix est à reconsidérer pour la forme d'onde et la boucle de segment précise (EF18 à EF20), qui demandent un contrôle fin de la position.

## Protocole à rejouer sur le téléphone

Matériel : le téléphone Android milieu ou haut de gamme réellement utilisé. Noter le modèle, la version d'Android et le niveau de batterie.

1. Récupérer l'APK debug du dernier push (artefact `dictasub-debug-<commit>` de l'action « APK de test ») et l'installer.
2. Préparer deux vidéos : (a) une vraie vidéo filmée au téléphone de plus d'une heure (idéalement 1080p) ; (b) la vidéo synthétique de `generer_video_essai.sh`, copiée sur le téléphone, dont le compteur incrusté permet de vérifier la position.
3. Interrupteur « copier la vidéo dans le cache » éteint : choisir la vidéo (a). Noter : l'ouverture réussit-elle, en combien de secondes, la durée affichée est-elle juste ? Si l'ouverture échoue, noter le message de la liste en bas de l'écran, puis recommencer avec l'interrupteur allumé et noter le temps de copie et l'espace pris.
4. Lecture 5 minutes : fluide ? image et son synchronisés ? Appuyer sur pause, reculer de 10 s, avancer de 10 s, 10 fois chacun.
5. Déplacer le curseur à 10 positions différentes réparties sur la durée, dont la dernière minute. Noter pour chacune le temps avant que l'image bouge (au chronomètre ou en vidéo écran).
6. Avec la vidéo (b), vérifier que le compteur incrusté correspond à la position affichée (écart attendu inférieur à 0,3 s, critère du cahier des charges).
7. Mémoire : bouton « Mesurer la mémoire » après l'ouverture, après 5 minutes de lecture, après 20 sauts ; ou `adb shell dumpsys meminfo dev.dictasub.dictasub` pour comparer. Noter aussi la température et la baisse de batterie sur 15 minutes de lecture.
8. Laisser l'appli 30 min en pause puis reprendre ; la mettre en arrière-plan puis la rouvrir. Noter tout plantage.
9. Pour la licence : lancer une compilation locale avec `--dart-define=ESSAI_CHEMIN=<chemin lisible>` (banc d'essai automatique, qui journalise la ligne `infos_libmpv` : `adb logcat | grep ESSAI`).

Critères proposés pour valider media_kit : ouverture de la vidéo réelle de plus d'une heure sans copie (ou copie acceptable) ; saut en moins de 1 s ; mémoire stable sous environ 600 Mo ; aucun plantage sur 30 min ; écart de position inférieur à 0,3 s.

## Reproduire sur Linux

```
sudo apt-get install ffmpeg libgtk-3-dev libmpv-dev mpv xvfb libgl1-mesa-dri libegl1 clang cmake ninja-build
export PATH=/opt/flutter/bin:$PATH
app/tools/essai_charge_linux.sh
```

Note de build : `media_kit_libs_linux` télécharge mimalloc depuis GitHub à la compilation ; `app/linux/CMakeLists.txt` désactive ce téléchargement (option `MIMALLOC_USE_STATIC_LIBS` à OFF), ce qui évite l'échec derrière un pare-feu.
