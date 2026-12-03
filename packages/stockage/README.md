# stockage

Stockage local de DictaSub (LOT 7, EF15) : projets, sous-titres, clips audio
dictés et sauvegarde automatique. Dart pur (drift + sqlite3), testable sur
Linux sans Flutter. Dépend de `packages/modele` (`SousTitre`, temps en ms).

## Principes

- **Une base SQLite par application**, en mode WAL (`synchronous = FULL`,
  clés étrangères actives) : `<racine>/dictasub.db`.
- **Clips audio en fichiers** : `<racine>/projets/<idProjet>/clips/<nom>`.
  `SousTitre.clipAudio` contient le chemin relatif au projet (`clips/…`).
- **Vidéo référencée, jamais copiée** : seul son chemin est gardé
  (`Projet.cheminVideo`). La suppression d'un projet ne touche pas la vidéo.
- **Sauvegarde automatique** : chaque méthode d'écriture valide sa
  transaction immédiatement ; quand le `Future` se termine, c'est sur le
  disque. Il n'y a pas de « enregistrer ».
- **Ordre d'écriture** : le clip est écrit (fichier `.tmp`, `fsync`,
  renommage atomique) AVANT la ligne de base qui le référence. Un clip
  référencé est donc toujours complet ; un arrêt brutal ne laisse au pire
  qu'un clip orphelin ou un `.tmp`.
- **Temps** : corriger le texte ou redicter ne modifie jamais `debutMs` /
  `finMs`. Seul `modifierTemps` (réglage manuel explicite) les change.
- **Aucune clé d'API** n'est stockée : aucune colonne n'existe pour cela (un
  test le vérifie). La clé reste dans le stockage sécurisé de l'appareil.

## API (`package:stockage/stockage.dart`)

```dart
final s = await Stockage.ouvrir(Directory(racine)); // ouvre, migre, reprend
final r = s.rapportReprise;                          // voir « Reprise »

final p = await s.creerProjet(
    nom: 'Film', langueSource: 'fr', langueCible: 'en',
    cheminVideo: '/storage/.../film.mp4');
await s.enregistrerPosition(p.id, 3723000);          // reprise de lecture
await s.modifierProjet(p.id, nom: 'Film 2');         // '' efface langueCible/cheminVideo
await s.projets(); await s.projet(id); await s.supprimerProjet(id);

// Sous-titres
await s.ajouterSousTitre(p.id, SousTitre(id: nouvelId(), debutMs: 1000,
    finMs: 4200, texte: 'Bonjour'), clip: octets /* ou clipSource: File */);
await s.sousTitres(p.id);                            // triés par début
await s.modifierTexte(id, 'Bonsoir');                // temps inchangés
await s.modifierTemps(id, debutMs: 900);
await s.redicter(id, clip: octets, texte: 'v2');     // temps inchangés
await s.supprimerSousTitre(id);                      // garderClip: true pour conserver l'audio

// Dictée en deux temps (aucune dictée perdue)
final b = await s.creerBrouillon(p.id, clip: octets, debutMs: 1000, finMs: 4200);
await s.mettreAJourBrouillon(b.id, texte: 'texte partiel');
final st = await s.validerBrouillon(b.id, texte: 'Texte final'); // 1 transaction
await s.abandonnerBrouillon(b.id);

s.fichierClip(p.id, st.clipAudio!);                  // File du clip
await s.verifierCoherence();                         // integrity_check + clés étrangères
await s.fermer();
```

Flux conseillé pour une dictée : dès la fin de l'enregistrement,
`creerBrouillon` (le clip est sur le disque) ; après la transcription (ou
au retour du réseau), `validerBrouillon`. Une coupure réseau ou une
fermeture forcée laisse un brouillon, jamais une dictée perdue.

Les identifiants (projet, sous-titre, brouillon) doivent correspondre à
`[A-Za-z0-9_-]{1,64}` (ils servent de noms de fichiers) ; `nouvelId()` en
fournit. Les chemins de clip qui sortent du dossier du projet sont refusés.

## Reprise après arrêt brutal

`Stockage.ouvrir` appelle `reprendre()` et garde le résultat dans
`rapportReprise` :

| Constat | Traitement |
|---|---|
| Fichiers `*.tmp` (écriture de clip interrompue) | supprimés, listés |
| Clip présent mais référencé par rien (arrêt entre clip et base, ancien clip d'une redictée) | **jamais effacé** ; listé dans `clipsOrphelins` ; `adopterOrphelins()` en fait des brouillons (bornes inconnues) à réécouter |
| Brouillons | listés dans `brouillons`, à retranscrire / valider |
| Sous-titre dont le clip manque | listé dans `clipsManquants` |
| Dossier de projet sans projet en base | listé dans `dossiersSansProjet` |
| Intégrité SQLite | `integriteOk` |

## Migrations

`versionSchema` (actuellement 1) est écrite dans `PRAGMA user_version`. Pour
changer le schéma : incrémenter `versionSchema`, ajouter une étape à
`etapesMigration` (`etapesMigration[n]` passe de la version n+1 à n+2), puis
régénérer le code drift. Une base plus récente que l'application, ou une
étape manquante, lève une `StateError` et laisse la base intacte.

## Développement

```
dart pub get
dart run build_runner build      # régénère lib/src/base.g.dart (déjà versionné)
dart analyze
dart test                        # ~2 min : inclut 25 fermetures forcées
```

### Test de fermeture forcée

`test/fermeture_forcee_test.dart` lance 25 fois `test/outils/ecrivain.dart`
dans un processus enfant (ajouts avec clips, corrections, redictées,
brouillons validés, suppressions, en boucle), le tue par `SIGKILL` 5 ms à
~1,2 s après l'ouverture, puis rouvre la base (la même à chaque fois). Le
journal de l'enfant distingue l'intention (avant l'écriture) de la
confirmation (après). Pour chaque identifiant, l'état trouvé doit appartenir à
l'ensemble des états possibles : tout ce qui est confirmé est présent, avec
texte et clip identiques octet pour octet ; ce qui était en cours est soit
appliqué, soit absent, jamais à moitié. Le test vérifie aussi
`integrity_check`, `foreign_key_check` et l'absence de sous-titre dont le clip
manque.

## Limites connues

- `SIGKILL` simule la fermeture forcée de l'application (le noyau reste
  vivant). Une coupure de courant ou un plantage du noyau n'est pas simulé ;
  `synchronous = FULL` et le `fsync` des clips sont là pour cela, mais l'`fsync`
  du dossier parent après renommage n'est pas disponible en Dart pur.
- Testé avec sqlite3 système sur Linux ; l'intégration Android (bibliothèque
  SQLite embarquée, chemins de l'application) reste à faire dans le projet
  Flutter.
- Pas d'annulation (EF23) ici : elle relève du LOT 8 ; `garderClip` permet
  de conserver l'audio d'un sous-titre supprimé.
