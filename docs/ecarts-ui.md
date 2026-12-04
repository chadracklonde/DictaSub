# Écarts entre les maquettes et l'interface

Règle : la maquette est la référence. Quand le skill UI/UX Pro Max et la maquette divergent, on garde la maquette et on note l'écart ici. Les ajouts sans équivalent dans la maquette sont aussi listés, pour validation.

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
