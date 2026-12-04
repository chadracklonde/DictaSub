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
