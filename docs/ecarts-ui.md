# Écarts d'interface

Écarts entre les maquettes (`maquettes/project/`), les recommandations du skill UI/UX Pro Max et l'application. En cas de désaccord entre le skill et la maquette, la maquette est gardée et l'écart est noté ici.

## Corriger un sous-titre (`app/lib/ecrans/corriger/`)

### Écarts skill / maquette (la maquette est gardée)

| Écart | Raison |
| --- | --- |
| Pas de fenêtre « Êtes-vous sûr ? » avant « Supprimer » (le skill demande une confirmation avant une suppression). | La maquette prévoit l'annulation par « Annuler l'action », jamais perdue : la suppression est réversible, et un message l'explique. Une confirmation de plus ralentirait la correction en série. |
| Pas d'animation. | Rien à animer dans la maquette. Si on en ajoute, durée `Jetons.dureeCourte` et zéro quand « réduire les animations » est actif. |
| Zone vidéo sans les rayures de la maquette. | Simple substitut ; la vraie zone vidéo est injectée (`zoneVideo`). |

### Écarts maquette / application (ajouts, à valider)

| Ajout | Raison |
| --- | --- |
| Bouton « Rétablir » (icône, en-tête), visible seulement après une annulation. | Le paquet `edition` fournit annuler et rétablir. |
| Bouton « Annuler la suppression » / « Annuler le découpage » dans le message d'état. | Le message dit de toucher « Annuler l'action » en haut ; le bouton est au même endroit que le texte. |
| Les statistiques dépassées et les alertes portent une icône et le mot « dépassé » ou le texte de l'alerte. | Une alerte ne doit pas reposer sur la couleur seule. |
| Panneau de conflit de chevauchement (Remplacer, Ajuster les voisins, Ajuster ce sous-titre, Annuler). | Le conflit ne doit jamais être résolu en silence ; la maquette ne le montre pas. |
| Messages de refus : « Durée minimale : 0,5 s », « Le début ne peut pas passer avant 00:00,0 ». | La maquette ignore le geste sans le dire. |
| Redictée : panneau avec le bouton Dicter, la transcription en cours, l'échec avec « Réessayer » et « Annuler la redictée ». | La maquette passe à l'écran de dictée (simulé). |
| Texte d'aide du découpage : « Rien n'est changé tant que vous n'acceptez pas ». | EF25 : attendre la validation. |

### Ce que la maquette semble manquer (propositions, non décidées)

- Aucun moyen de réécouter le passage sur cet écran (lecture en boucle des bornes), alors qu'on règle le début et la fin à 0,1 s près. À étudier avec le lot 9.
- Les pas de 0,1 s sont lents pour un écart important : appui long avec répétition, ou pas de 1 s.
- Pas d'indication de la position du sous-titre dans la liste (précédent, suivant) pour corriger en série.
- Le découpage proposé ne montre pas les pauses de la voix ; les coupes sont proportionnelles au texte.
- Le texte redicté remplace l'ancien sans aperçu ; on pourrait montrer l'ancien et le nouveau avant de valider (aujourd'hui, l'annulation le permet).
- Après le découpage, l'écran affiche seulement un message : proposer d'ouvrir le premier ou le dernier sous-titre créé.

## Écran Exporter (`app/lib/ecrans/exporter/`)

| Écart | Raison |
| --- | --- |
| Bouton « Exporter » : après un succès, bouton secondaire « Partager » ; en échec, le bouton devient « Réessayer l'export ». La maquette n'a qu'un message « prêt à enregistrer ou partager (simulation) ». | Retour immédiat et action possible en cas d'échec (skill : retour d'état, récupération d'erreur). |
| Le retour d'état (progression, succès, échec) est fixé au-dessus du bouton, hors de la liste. La maquette l'affiche en bas de la liste. | Avec des avertissements, la liste dépasse l'écran et le message serait hors de vue. |
| Le choix actif affiche une coche en plus de la bordure accent. | Ne pas porter l'information par la seule couleur. |
| Carte d'avertissements : elle compte les sous-titres en alerte (« 3 sous-titres en alerte de lisibilité ») et ajoute les sous-titres vides et les passages sans sous-titre. La maquette ne montre que « 3 alertes de lisibilité ». | EF22 et consigne du lot ; le comptage par sous-titre évite d'additionner plusieurs alertes d'un même sous-titre. |
| Le décalage est inactif pour le fichier projet, avec une phrase d'explication. La maquette l'offre pour les trois choix. | Règle du projet : les temps d'un sous-titre ne sont jamais modifiés en silence ; le décalage ne vaut que pour SRT et VTT, sur le fichier exporté seulement. |
| Titre en 22 dp (thème) au lieu de 18 dp. | Le thème commun fixe le style `titleLarge`. |

## Écran Réglages (`app/lib/ecrans/reglages/`)

| Écart | Raison |
| --- | --- |
| Moteur de transcription à trois choix (Automatique, En ligne, Local seul) au lieu de deux. | Le cahier des charges demande un mode local imposable ; « En ligne » seul permet l'inverse et rend le plafond lisible. À valider. |
| Clé : bouton « Afficher/Masquer » (œil) ajouté, bouton « Effacer la clé » avec confirmation, indicateur « clé enregistrée » avec icône et texte. | Skill : option « afficher » accessible pour un champ secret ; exigence de pouvoir effacer la clé. La clé n'est jamais réaffichée après enregistrement. |
| Les espaces sont retirés dès la saisie de la clé. | Un collage accompagné d'un espace ou d'un retour à la ligne est l'erreur la plus fréquente. |
| Champ de plafond de dépense, dépense actuelle et bandeau « plafond atteint ». | Exigence du cahier des charges, absente de la maquette. |
| Sections ajoutées : bouton Dicter par défaut, pas de lecture et rejeu. | Réglages demandés pour le lot ; absents de la maquette. |
| Carte « Modèle hors ligne » : masquée si aucune gestion n'est injectée ; texte « Installé » sans mention « simulation ». | Le téléchargement réel dépend du lot de transcription locale. |
| Le message de retour d'une action (clé enregistrée, plafond enregistré, erreur) reste affiché avec une icône. La maquette remplace le texte d'aide. | Retour immédiat sans perdre le texte d'aide. |
| Les boutons − et + des seuils n'ont pas de répétition à l'appui long. | Hors maquette ; à voir sur le terrain. |

## Ce que le skill demande et que le code applique sans écart

Contraste 4,5:1 (jetons testés dans `app/test/theme/jetons_test.dart`), cibles d'au moins 44 dp, `Semantics` ou info-bulle sur chaque bouton-icône, étiquette visible au-dessus de chaque champ, aucune information portée par la seule couleur, animations de 150 ms remplacées par 0 quand le système demande de réduire les animations, clé jamais dans un message ni une étiquette d'accessibilité.

## Manques constatés dans les maquettes « À valider » (propositions, non décidées)

À trancher par Chadrack Londe :

1. **Exporter : destination.** La maquette ne dit pas si l'on choisit un dossier ou si l'on passe par la feuille de partage. Proposition : « Enregistrer » (sélecteur du système) puis « Partager ».
2. **Exporter : plage.** Pas de choix « tout » ou « une partie » (par exemple à partir d'un temps, pour livrer par morceaux). Proposition : à garder pour plus tard.
3. **Exporter : nom du fichier et langue.** Le nom est déduit du projet ; pas de suffixe de langue (`.fr.srt`). Proposition : suffixe avec la langue de la dictée.
4. **Exporter : fichier projet lourd.** Les audios dictés d'une vidéo d'une heure peuvent peser plusieurs centaines de Mo ; la maquette n'affiche ni taille estimée ni progression chiffrée. Proposition : afficher la taille estimée avant l'export.
5. **Exporter : relecture des alertes.** La carte renvoie vers « corriger » ; l'écran cible (liste filtrée sur les sous-titres en alerte) n'existe dans aucune maquette.
6. **Réglages : plafond.** Le montant, la période (jour, mois) et l'unité ne sont pas fixés (cahier des charges : à fixer après vérification des tarifs). Proposition : exiger un plafond avant d'autoriser le mode « En ligne ».
7. **Réglages : mesure de la dépense.** Aucun compteur réel n'existe ; sans lui, l'envoi en ligne est refusé dès qu'un plafond est fixé. À décider : lire l'usage du compte du service, ou cumuler localement (moins fiable, hors appareil non compté).
8. **Réglages : test de la clé.** Pas de bouton « Tester la clé » ni d'indication de clé invalide ou expirée.
9. **Réglages : langues et thème.** Pas de réglage de langue d'interface ni de thème clair ; la maquette n'existe qu'en sombre.
10. **Réglages : à propos et données.** Aucune entrée pour la version, les licences (libmpv, FFmpeg) ni l'effacement des données locales.

## Mes projets et Nouveau projet (`Projets.dc.html`, statut « À valider »)

### Écarts maquette / skill (maquette gardée)

| Écran | Écart | Raison |
| --- | --- | --- |
| Mes projets | Une carte de projet est une grande zone tactile unique, sans bouton visible « Ouvrir ». | Maquette gardée : toute la carte est le bouton, avec un nom accessible complet (nom, langues, état). |
| Mes projets | Libellés de 12 dp (langues, durée, état). | Maquette gardée ; ce sont des informations secondaires, la taille de texte du système les agrandit. |
| Nouveau projet | Le bouton « Créer le projet » reste grisé tant qu'il n'y a pas de vidéo, mais il est touchable. | Un bouton désactivé sans explication nuit au skill ; on garde l'aspect grisé de la maquette et on explique par un message au toucher (« Choisissez d'abord la vidéo à sous-titrer »). |
| Nouveau projet | Pas de champ « Nom du projet » : le nom est celui du fichier vidéo sans extension. | Maquette gardée ; voir la proposition de renommage ci-dessous. |

### Ajouts non prévus par la maquette (à valider)

| Écran | Ajout | Raison |
| --- | --- | --- |
| Mes projets | Menu « ⋮ » sur chaque carte (44 dp) avec « Supprimer le projet… », puis confirmation qui précise que la vidéo n'est pas touchée. | Suppression exigée par le cahier des charges (EF15, vidéo jamais supprimée) ; le skill demande une confirmation avant toute action destructive et refuse une action portée par un seul geste caché. |
| Mes projets | Le pourcentage est écrit (« 35 % · 128 sous-titres · reprendre à 00:29:30 »). | Le skill interdit de porter une information par la seule couleur ou la seule barre. |
| Mes projets | État de chargement (squelette), état d'erreur avec « Réessayer », état vide avec explication. | Absents de la maquette ; exigés par la check-list (états vide, chargement, erreur). |
| Mes projets | Projet dont la vidéo est introuvable : bordure et texte d'alerte, avec icône, et ouverture de l'écran de rattachement au toucher. | Cas non dessiné ; sans lui, l'ouverture échouerait sans explication. |
| Mes projets | Message au lancement si des dictées ont été retrouvées après une fermeture brutale. | Règle « aucune dictée ne doit être perdue » : l'utilisateur doit le savoir. |
| Rattachement de la vidéo | Écran entier : vidéo attendue (nom, durée, taille), choix, verdict, message de différence (taille, durée). | Maquette « Importer un fichier projet » : « choisissez à nouveau sa vidéo (simulation) » ; l'écran réel est à valider. |
| Nouveau projet | Pendant la lecture de la vidéo : indicateur et texte « Lecture de la vidéo… ». Si illisible : message et nouvel essai. | États de chargement et d'erreur absents de la maquette. |
| Nouveau projet | Le SRT affiche le nombre de sous-titres lus, les lignes ignorées et les temps corrigés ; erreur claire s'il est vide ou n'est pas en UTF-8. | Rien n'est ignoré en silence (EF26). |

### Manques de la maquette (propositions, rien de décidé)

- Renommer un projet (aujourd'hui le nom vient du fichier vidéo) : champ « Nom du projet » à la création, et « Renommer » dans le menu « ⋮ ».
- Tri et recherche de la liste (utile au-delà d'une dizaine de projets).
- Annuler la suppression pendant quelques secondes plutôt que (ou en plus de) la confirmation.
- Durée « Lecture de la vidéo… » : annulation possible si la lecture de la durée traîne.
- Vidéo introuvable : proposer aussi « Retirer la vidéo » ou « Rattacher quand même » (non fait : le rattachement refuse toute vidéo de taille ou de durée différentes).
- Même langue en entrée et en sortie (ex. français vers français) : autorisée aujourd'hui ; à confirmer.
- Indiquer dans la liste qu'un projet a des dictées en attente de transcription.
- État « exporté » : il ne se réinitialise pas si l'on modifie des sous-titres ensuite.

## Écran principal « Écouter et dicter » (`Main.dc.html`)

### Recommandations du skill non appliquées (la maquette est gardée)

| Écart | Raison |
| --- | --- |
| Cibles tactiles de 44 dp (maquette et jetons), alors que le skill recommande 48 dp sur Android | La maquette et `Jetons.cibleMin` fixent 44 dp ; la consigne du projet demande « au moins 44 dp ». À rediscuter si les essais sur téléphone montrent des erreurs de toucher. |
| Espace de 6 dp entre les boutons de la ligne de lecture, alors que le skill recommande 8 dp | Garde la maquette ; la ligne est déjà pleine à 390 dp de large. |
| Libellé du bouton Dicter en 16 dp gras (maquette : 18 dp) | Aucune taille de texte en dur : l'écran passe par `textTheme.titleMedium` du thème. |
| Texte des sous-titres affichés sur la vidéo en 14 dp (maquette : 13 dp), heure et alertes de la liste en 12 dp (maquette : 11 dp) | Mêmes raisons ; 12 dp est aussi le minimum conseillé par le skill. |
| Fond des sous-titres sur la vidéo : `Jetons.fond` (maquette : noir pur) | Aucune couleur en dur ; le jeton est presque noir. |

### Écarts pris en plus de la maquette

| Écart | Raison |
| --- | --- |
| « Redicter » et « Terminé » font 56 dp de haut (maquette : 44) | Actions principales : 56 dp minimum selon la consigne. |
| Pastille d'enregistrement : icône d'arrêt et libellé « Relâcher pour terminer » ou « Arrêter » dans le bouton, durée de dictée dans la ligne d'aide | L'état d'enregistrement ne doit pas passer par la seule couleur rouge. |
| Mode de dictée choisi : coche devant le libellé | Même raison (l'état « actif » ne repose pas que sur la couleur). |
| Boucle active : fond teinté, trait de 2 dp et icône pleine | Même raison. |
| Alerte de lisibilité : icône d'avertissement en plus du texte jaune | Même raison. |
| Indicateur en ligne / hors ligne : pastille pleine ou vide, avec le texte | Même raison. |
| Cadre de focus clavier blanc de 2 à 3 dp sur tous les boutons | Focus visible, absent de la maquette. |
| Bouton « Annuler la dernière action » (icône) dans la barre du haut | EF23 : annuler est demandé par le cahier des charges, la maquette n'a pas de bouton pour cela. |
| Toucher la valeur d'une borne (Début, Fin) cale la borne sur le silence le plus proche | EF20 : le calage sur les silences n'a pas de commande dans la maquette. Cette commande est peu visible ; à valider avec le concepteur (un bouton dédié demanderait de la place dans la zone de 96 dp). |
| Toucher la forme d'onde déplace la lecture | La maquette n'a aucun moyen de se déplacer dans la vidéo. Les flèches du clavier (±5 s, Maj : ±10 s) sont aussi branchées. Il manque encore un curseur sur toute la durée pour les vidéos longues : à décider avec le concepteur. |
| Carte de question (début étendu, chevauchement, passage à viser) dans la zone de liste, avec des boutons de 56 dp | La règle d'horodatage demande une confirmation de l'utilisateur ; la maquette ne montre pas ce cas. |
| Sous-titre sans texte : « Transcription en cours… » ou « Texte vide » | Le sous-titre est posé tout de suite, le texte arrive après la transcription. |
| Raccourcis clavier : espace, flèches, E, L, V, D | EF21. |
| L'écran défile (sans changer la maquette) quand la hauteur est inférieure à 700 dp, ou quand le clavier est ouvert | Évite le débordement sur petit écran. |

### Non reproduit

- Le texte « Zone vidéo (substitut) » : la vraie vidéo prend la place. Le substitut hachuré n'est affiché que si aucune vidéo n'est ouverte (fond uni, sans hachures).
- La police Inter n'est pas embarquée : le thème retombe sur la police du système. Les captures de comparaison (`app/test/ecrans/principal/goldens/`) utilisent Roboto à la place, qui n'a pas le caractère « → » (affiché comme un carré dans ces images seulement).
