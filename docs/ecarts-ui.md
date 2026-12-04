# DictaSub – Écarts d'interface

Ce fichier note les écarts entre les maquettes (`maquettes/project/`), la check-list du skill UI/UX Pro Max et le code. Règle : la maquette fait référence ; quand le skill la contredit, on garde la maquette et on l'écrit ici (écran, écart, raison).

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
