# Intégration : navigation, sauvegarde, transcription

## Parcours

Mes projets (`EcranProjets`) → toucher un projet → `PageProjet` (`app/lib/navigation/page_projet.dart`) qui montre l'écran principal. Réglages s'ouvre depuis Mes projets. Un contrôleur de lecture et un `SuiviSegment` neufs sont créés à chaque ouverture de projet.

- **Exporter** : menu « Exporter » de l'écran principal (SRT ou VTT, le format choisi est présélectionné). Tout est d'abord enregistré, puis l'export lit ce qui est stocké ; l'écriture réussie marque le projet « exporté ».
- **Corriger** : toucher un sous-titre ouvre le panneau de correction en ligne. Son bouton « Régler en détail : découper, bornes, conflits » ouvre l'écran Corriger complet pour ce sous-titre. Cet écran a son propre contrôleur de dictée (celui de l'écran principal poserait un nouveau sous-titre) et n'affiche pas la vidéo (un seul lecteur à l'écran à la fois).
- **Retour** (flèche ou retour système) : ferme d'abord le panneau de correction ; sinon enregistre tout (texte en cours compris), puis revient à la liste. Pendant une dictée, le retour est refusé avec un message. Si la sauvegarde échoue, une question propose de rester.
- **Vidéo introuvable ou illisible** : message et bouton « Retrouver la vidéo » (écran de rattachement existant).
- **Transitions** : fondu de 180 ms, supprimé si l'appareil réduit les animations.

## Sauvegarde automatique

`ControleurPrincipal.surDocument` → `SauvegardeProjet` → `DepotProjets.enregistrerSousTitres` (moteur `MoteurSauvegarde`, comparaison avec le dernier état : ajout, texte, bornes, redictée, suppression ; une transaction par changement, en file). La position de reprise est écrite au plus toutes les 5 s, à la mise en arrière-plan et à la sortie.

Dictée : le clip est écrit au fil de l'eau dans `projets/<id>/dictees/` (`DepotProjets.dossierClips`), puis, dès qu'il est complet et AVANT la transcription, copié dans le stockage comme brouillon (`mettreDicteeAbri`). La pose du sous-titre valide le brouillon ; une redictée remplace le clip du sous-titre (temps conservés). Un sous-titre supprimé garde son clip jusqu'à la fin de la session pour que « annuler » le restitue. Une dictée dont la transcription échoue garde le sous-titre (texte vide) et son clip.

Limite connue : annuler une redictée dont l'ancien clip a été supprimé par le stockage rend l'ancien texte mais garde le nouveau clip.

## Transcription

`app/lib/transcription/fournisseur_moteur.dart`. Production actuelle : `TranscripteurSelonReglages` sans moteur, qui lève `MoteurNonConfigure` : le sous-titre est posé avec son audio et un message explique que le texte s'écrit au clavier (pas d'erreur bloquante).

Le LOT 6 implémente `FournisseurMoteur` (en ligne, local) et le passe à `TranscripteurSelonReglages(reglages:, enLigne:, local:)` dans `main.dart`. Sélection : `automatique` (en ligne si `peutEnvoyerEnLigne`, bascule locale sur `ErreurReseauTranscription`), `enLigne`, `localImpose`. Un moteur en ligne demande la clé par `ServiceReglages.cleAcces()` au moment de l'envoi ; elle n'est jamais stockée, journalisée ni écrite dans un projet. Aucun appel réseau n'est codé ici.

## Extension future : transcription automatique de l'audio d'origine (non codée)

Interface à prévoir plus tard, par exemple `GenerateurSousTitres` (entrée : source de la vidéo, langue ; sortie : liste de sous-titres horodatés) appelée depuis la page projet, qui poserait les sous-titres dans le `Document` (donc sauvegardés par le même chemin). Elle suppose d'extraire l'audio de la vidéo par morceaux, sans charger la vidéo en mémoire. Décision requise avant toute implémentation : envoyer l'audio de la vidéo en ligne contredit la règle « seul l'audio dicté peut être envoyé » ; une variante locale seule (Whisper) n'a pas ce problème. Voir `docs/plan-des-lots.md`, « Après la V1 ».

## Permissions Android

- Micro (`RECORD_AUDIO`) : demandé à la première dictée, après une explication (usage, audio local, envoi en ligne seulement si autorisé, vidéo jamais envoyée).
- Lecture des vidéos : aucune permission de stockage ; le sélecteur système (accès par documents, autorisation conservée) donne l'accès. À vérifier sur appareil.
- `INTERNET` : ajoutée pour l'envoi en ligne de l'audio dicté (LOT 6) ; sans elle, un APK de production n'a pas de réseau.

## Forme d'onde

La source réelle n'est pas branchée (travail en cours sur `app/lib/onde/`) : `SourceOndeNonBranchee` annonce que la forme d'onde est indisponible. À remplacer dans `main.dart` (`creerOnde`).
