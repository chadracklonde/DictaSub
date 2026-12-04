# Données des projets (app/lib/donnees)

`DepotProjets` (`depot_projets.dart`) est la seule porte d'entrée des écrans vers les données. Trois implémentations ou briques :

- `DepotProjetsStockage` : branché sur `packages/stockage` (drift + SQLite). Les informations que la base ne porte pas (durée et taille de la vidéo, état « exporté ») sont dans `meta.json`, dans le dossier du projet, écrit de façon atomique et supprimé avec le projet.
- `DepotProjetsMemoire` : faux pour les tests et les essais d'interface.
- `ouvrirDepotParDefaut()` (`selecteurs_reels.dart`) : ouvre le stockage dans `getApplicationSupportDirectory()/dictasub`. À appeler une fois au lancement ; `Stockage.ouvrir` reprend déjà les écritures interrompues, et `DepotProjets.recuperer()` en rend le rapport (`EcranProjets` l'appelle au démarrage).

Règles tenues : la vidéo est référencée (chemin ou URI), jamais copiée ni supprimée ; l'import d'un fichier projet crée de nouveaux identifiants de sous-titres et garde les temps ; une création qui échoue en cours de route retire le projet à moitié écrit ; aucun champ de clé d'API.

## Sauvegarde automatique

`enregistrerSousTitres`, `mettreDicteeAbri`, `enregistrerPosition`, `chargerClips`, `dossierClips`, `terminerSession` : voir `docs/integration.md`. Le moteur commun est `sauvegarde_sous_titres.dart` ; les deux dépôts (stockage, mémoire) passent les mêmes tests (`test/donnees/sauvegarde_projets_test.dart`, y compris la relance sur le même dossier).

## À confirmer sur Android (rien n'a été essayé sur un appareil)

- `sqlite3_flutter_libs` fournit bien la bibliothèque SQLite native à drift, et `Stockage.ouvrir` fonctionne dans le dossier privé de l'application.
- Le sélecteur de vidéo renvoie la taille (`PlatformFile.lengthSync()` ou `length()`) pour une URI `content://` sans copie dans le cache, et media_kit lit la durée de cette URI (`SondeDureeMediaKit`).
- Une URI `content://` n'est pas testable par le système de fichiers : `existeVideoParDefaut` la suppose présente. Une vidéo supprimée ou dont l'autorisation d'accès a expiré ne sera détectée qu'à l'ouverture du lecteur.
- Le temps de création d'un projet avec un gros SRT (plusieurs milliers de sous-titres) : chaque sous-titre est une transaction avec `synchronous = FULL`. Une insertion groupée dans `packages/stockage` accélérerait ce cas.
- Un fichier projet est lu entièrement en mémoire (`importerProjet` prend des octets) : à surveiller avec beaucoup d'audios dictés.
