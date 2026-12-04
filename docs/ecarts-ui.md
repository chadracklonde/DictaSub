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
