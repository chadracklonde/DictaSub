# DictaSub – Cahier des charges

Version du 3 décembre 2026.

L'application permet de sous-titrer une vidéo à la voix : l'utilisateur écoute un passage, dicte sa traduction, et le texte se place sur ce passage. La machine transcrit, elle ne traduit pas.

## Décisions validées

| Sujet | Décision |
| --- | --- |
| Public | Chadrack Londe et quelques collègues |
| Plateformes | Windows, MacBook et téléphone ; Android d'abord, iPhone à décider après essais |
| Appareil Android | Milieu ou haut de gamme |
| Bouton Dicter | Deux modes : maintenir pour parler, ou appuyer puis réappuyer |
| Horodatage | Automatique selon le passage écouté, ajustable |
| Écoute (V1) | Boucle de segment, vitesse réglable, forme d'onde |
| Confort (V1) | Gros boutons, raccourcis clavier, alertes de lisibilité |
| Langues | Sens de traduction choisi par projet ; swahili standard à l'écrit en V1 |
| Transcription | Automatique : en ligne si Internet, sinon locale |
| Vidéos | Souvent plus d'une heure ; filmées au téléphone ou issues d'une caméra ou d'un montage |
| Sauvegarde et export | Sauvegarde automatique ; SRT et VTT |
| Audio dicté | Gardé avec le projet |
| Ordinateurs | Windows avec 8 Go de mémoire ou plus ; MacBook Apple (M1 ou plus) |
| Transcription en ligne | Clé d'accès de Chadrack Londe, partagée avec quelques collègues de confiance, avec plafond de dépense |
| Transfert entre appareils | Fichier projet à exporter et importer (V1) |
| Dictée trop longue | Découpage proposé en plusieurs sous-titres, à valider |
| Lisibilité | 2 lignes, 42 caractères par ligne, 17 caractères par seconde ; modifiable |
| Installation Android | Fichier APK envoyé directement |
| Import SRT | Dès la V1 |
| Après la V1 | Incrustation dans la vidéo ; couper et fusionner manuellement les sous-titres |

## Contexte

Langues envisagées : français, anglais, swahili/kingwana. La connexion Internet peut manquer : l'application doit fonctionner hors ligne.

## Parcours

1. Créer un projet, importer la vidéo, choisir les langues.
2. Écouter un passage, mettre en pause, réécouter au besoin.
3. Dicter la traduction.
4. Vérifier le texte, ajuster le calage, passer au passage suivant.
5. Exporter.

## Exigences fonctionnelles

| N° | Exigence | Priorité |
| --- | --- | --- |
| EF1 | Importer une vidéo de l'appareil | V1 |
| EF2 | Lire, mettre en pause, avancer, reculer, rejouer le dernier passage | V1 |
| EF3 | Afficher les bornes du segment écouté | V1 |
| EF4 | Dicter avec la vidéo en pause, par un bouton à deux modes | V1 |
| EF5 | Transcrire la voix sans la traduire | V1 |
| EF6 | Insérer le texte avec l'horodatage du passage | V1 |
| EF7 | Basculer automatiquement entre en ligne et local | V1 |
| EF8 | Indiquer le mode actif et l'état de la transcription | V1 |
| EF9 | Ajuster le début et la fin d'un sous-titre | V1 |
| EF10 | Décaler en bloc tout ou partie des sous-titres | V1 |
| EF11 | Prévisualiser les sous-titres sur la vidéo | V1 |
| EF12 | Corriger le texte au clavier en touchant un sous-titre, sans changer l'horodatage | V1 |
| EF13 | Redicter en gardant l'horodatage | V1 |
| EF14 | Couper et fusionner manuellement des sous-titres | Plus tard |
| EF15 | Sauvegarder et reprendre un projet, avec sauvegarde automatique | V1 |
| EF16 | Exporter en SRT et VTT | V1 |
| EF17 | Incruster les sous-titres dans la vidéo | Plus tard |
| EF18 | Boucle de segment avec pause automatique | V1 |
| EF19 | Vitesse de lecture réglable | V1 |
| EF20 | Forme d'onde avec calage sur les silences | V1 |
| EF21 | Raccourcis clavier et gros boutons tactiles | V1 |
| EF22 | Alertes de lisibilité (vitesse de lecture, longueur des lignes), aux limites réglables | V1 |
| EF23 | Supprimer un sous-titre et annuler la dernière action | V1 |
| EF24 | Exporter et importer un fichier projet (textes, temps, audios dictés), sans la vidéo, qui est rattachée à nouveau sur l'autre appareil | V1 |
| EF25 | Proposer le découpage d'une dictée trop longue en plusieurs sous-titres, à l'intérieur du passage écouté, et attendre la validation | V1 |
| EF26 | Importer un fichier SRT existant pour le corriger ou le redicter, en gardant ses temps | V1 |

### Idées pour la suite

| Fonction | Priorité proposée |
| --- | --- |
| Glossaire personnel (noms, lieux, sigles) | V2 |
| Modèles hors ligne légers, téléchargement reprenable | V2 |
| Retranscription en ligne au retour du réseau | V2 |
| Styles et formats vertical, carré, horizontal | V2 |
| Vue bilingue avec la langue d'origine | Plus tard |
| Paquet de relecture sans la vidéo | Plus tard |

## Règle d'horodatage

Le sous-titre prend les temps du passage écouté ; le moment et la durée de la dictée ne comptent pas.

- **Début :** là où commence l'écoute du nouveau segment, en principe la fin du précédent.
- **Fin :** position la plus avancée atteinte avant la dictée.
- **Pause puis reprise :** même segment.
- **Retour en arrière :** les bornes couvrent le passage ; étendre le début demande confirmation.
- **Saut en avant :** nouveau segment ; l'application signale un passage resté sans sous-titre.
- **Bornes manuelles :** elles priment toujours.
- **Chevauchement :** jamais en silence ; remplacer, ajuster ou annuler.
- **Redictée :** le texte change, les bornes restent.
- **Dictée sans nouvelle écoute :** l'application demande quel passage viser.

## Exigences non fonctionnelles

- Hors ligne : import, lecture, dictée, transcription, édition et sauvegarde, après installation des modèles.
- Une coupure réseau ne fait perdre ni l'audio dicté ni le segment.
- La vidéo reste sur l'appareil ; seul l'audio dicté peut être envoyé, et le mode local peut être imposé.
- Interface en français, raccourcis clavier et commandes tactiles.
- La clé d'accès est saisie dans l'application et gardée dans le stockage sécurisé de l'appareil ; elle ne figure ni dans le code, ni dans le dépôt, ni dans un fichier projet.
- Android : installation et mises à jour par fichier APK.

## Critères d'acceptation (validés)

- 50 segments de test : toutes les bornes conformes à 0,3 s près.
- 20 coupures réseau : aucune dictée perdue, bascule locale en moins de 10 s.
- Dictée de 10 s : texte en moins de 10 s en ligne, 30 s en local.
- Après fermeture forcée : tous les sous-titres validés retrouvés.
- Précision mesurée sur 10 min par langue et par mode ; cible indicative de 90 % de mots corrects en français et anglais, en ligne, au calme.
- Fichiers SRT/VTT lisibles dans deux lecteurs, avec accents et temps corrects.

## Points à fixer après les essais

- Seuil de précision en swahili et kingwana.
- Montant du plafond de dépense, après vérification des tarifs.
- Répartition des temps lors du découpage d'une longue dictée (pauses de la voix ou longueur du texte).
- Version iPhone : à décider.
