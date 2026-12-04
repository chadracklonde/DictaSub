# Écarts d'interface

Ce fichier note, écran par écran, ce qui diffère de la maquette ou de la check-list du skill UI/UX Pro Max, et pourquoi. Règle suivie : la maquette reste la référence ; un écart n'est pris que s'il apporte une exigence d'accessibilité ou une fonction du cahier des charges absente de la maquette.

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
