# DictaSub – Plan des lots

Version du 3 décembre 2026. Le découpage suit l'ordre de travail de `CLAUDE.md` : essais de transcription, prototype Android, V1, puis terrain. Chaque lot se termine par un livrable vérifiable et par une validation avant le lot suivant. Les numéros EF renvoient à `docs/cahier-des-charges.md`.

## Phase A : Essais (prototype jetable)

### LOT 1 : Essais de transcription
- Outil en ligne de commande qui compare Scribe v3, gpt-transcribe et Whisper (base, small, large-v3-turbo) sur 30 clips réels.
- Mesure du taux d'erreur par mot, de la vitesse et de la mémoire, plus un test de coupure réseau.
- Livrable : `rapport.md` et mise à jour de `docs/choix-techniques.md`.
- Décisions attendues : moteurs retenus, seuil de précision en swahili et kingwana.

### LOT 2 : Socle Flutter et essai du lecteur
- Projet Flutter, structure du dépôt, intégration continue qui produit un APK.
- Essai de media_kit sur Android avec une vidéo de plus d'une heure : fluidité, mémoire, saut de position.
- Livrable : APK de test et note sur media_kit. Si le lecteur ne convient pas, choix d'une alternative.

## Phase B : Prototype Android (importer, écouter, pause, dicter, insérer)

### LOT 3 : Importer et lire (EF1, EF2)
- Choix d'une vidéo sur l'appareil, lue sans la charger en mémoire, avec pause, avance, recul et rejeu du dernier passage.

### LOT 4 : Dictée et clips audio (EF4)
- Bouton Dicter à deux modes (maintenir, ou appuyer puis réappuyer), un clip audio par sous-titre, silences coupés.
- Écriture immédiate du clip sur le disque, pour qu'aucune dictée ne se perde.

### LOT 5 : Règle d'horodatage (EF3, EF6)
- Calcul des bornes selon la règle du cahier des charges : début, fin, retour en arrière, saut en avant, chevauchement.
- Tests unitaires sur tous les cas de la règle.
- Affichage des bornes du segment écouté.

### LOT 6 : Transcription intégrée (EF5, EF7, EF8)
- Moteur en ligne et moteur local Whisper, bascule automatique, indicateur d'état.
- Livrable : prototype Android complet, de l'import à l'insertion d'un sous-titre, à essayer sur le terrain.

## Phase C : V1 complète

### LOT 7 : Stockage et sauvegarde (EF15)
- Base SQLite (drift), sauvegarde automatique, reprise après fermeture forcée.
- Test : après fermeture forcée, tous les sous-titres validés sont retrouvés.

### LOT 8 : Édition des sous-titres (EF9, EF10, EF12, EF13, EF23)
- Ajustement des bornes, décalage en bloc, correction au clavier, redictée avec horodatage conservé.
- Suppression et annulation de la dernière action.

### LOT 9 : Confort d'écoute (EF18, EF19, EF20)
- Boucle de segment avec pause automatique, vitesse réglable.
- Forme d'onde avec calage sur les silences, sans charger l'audio entier en mémoire.

### LOT 10 : Lisibilité et prévisualisation (EF11, EF22, EF25)
- Aperçu des sous-titres sur la vidéo, alertes de lisibilité (2 lignes, 42 caractères par ligne, 17 caractères par seconde, réglables).
- Découpage proposé pour une dictée trop longue, à valider.

### LOT 11 : Import et export (EF16, EF24, EF26)
- Export SRT et VTT, import d'un SRT en gardant ses temps, fichier projet avec les audios dictés et sans la vidéo.
- Test : fichiers lisibles dans deux lecteurs, avec accents et temps corrects.

### LOT 12 : Interface et ordinateur (EF21)
- Gros boutons tactiles, raccourcis clavier, interface en français.
- Portage Windows (8 Go ou plus) et macOS (Apple Silicon).
- Saisie de la clé dans l'app, stockage sécurisé, plafond de dépense.

### LOT 13 : Réseau, robustesse et recette
- 20 coupures réseau : aucune dictée perdue, bascule locale en moins de 10 s.
- 50 segments de test : bornes à 0,3 s près.
- Dictée de 10 s : texte en moins de 10 s en ligne, 30 s en local.
- Précision mesurée sur 10 min par langue et par mode.
- Livrable : V1 candidate et rapport de recette contre les critères validés.

## Phase D : Terrain et suite

### LOT 14 : Essais sur le terrain
- Distribution de l'APK à quelques collègues, vraies vidéos de plus d'une heure.
- Relevé des problèmes et correctifs.

### LOT 15 : Livraison V1
- APK signé, installateurs Windows et macOS, guide d'utilisation en français.
- Décision sur la version iPhone, d'après les essais.

## Après la V1 (non planifié)

Couper et fusionner les sous-titres (EF14), incrustation dans la vidéo avec FFmpeg (EF17), glossaire, modèles hors ligne légers, retranscription au retour du réseau, styles et formats.

**Idée à décider : transcription automatique de l'audio d'origine (français et anglais).** Générer des sous-titres à partir de la bande-son de la vidéo pour les contenus en français et en anglais, puis les corriger comme les autres. Réserve : cela enverrait l'audio de la vidéo en ligne, ce qui contredit la règle de `CLAUDE.md` « seul l'audio dicté peut être envoyé en ligne ». Une décision explicite est donc requise avant toute implémentation (variante locale seule possible avec Whisper). Le point d'extension est décrit dans `docs/integration.md` ; rien n'est codé.

## Dépendances

- Le LOT 1 conditionne les lots 4 et 6 (choix des moteurs).
- Le LOT 2 conditionne le LOT 3 (choix du lecteur).
- Le LOT 5 doit être validé par des tests avant les lots 8 et 10.
- Les lots 7 à 11 sont en grande partie indépendants : leur ordre peut s'adapter après le prototype.
