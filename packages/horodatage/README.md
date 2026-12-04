# horodatage

Règle d'horodatage de DictaSub (LOT 5, EF3 et EF6). Dart pur, sans Flutter, sans horloge.

Le sous-titre prend les temps du **passage écouté**. Le moment et la durée de la dictée n'entrent nulle part dans l'API : ils ne peuvent donc pas influencer les temps. Corriger ou redicter un texte ne change pas ses bornes.

Toutes les positions sont en millisecondes de la vidéo. Le paquet ne dépend pas de `packages/modele` : il manipule `Bornes` et `SegmentExistant(id, bornes)`, que l'appelant construit à partir de son `SousTitre` (`debutMs`, `finMs`).

## Principe

`SuiviSegment` reçoit des événements de lecture et de dictée. Il ne modifie jamais les sous-titres lui-même. Il renvoie des **décisions explicites** (`DecisionDictee`) ; l'appelant choisit, insère le sous-titre dans son modèle, puis appelle `valider`.

```dart
final suivi = SuiviSegment(existants: [...], positionInitialeMs: 0);

// Pendant la lecture
suivi.lecture(positionMs);   // avance continue (un retour en arrière est traité comme un saut)
suivi.pause();               // aucun effet sur les bornes
suivi.reprise();             // idem : pause puis reprise = même segment
final r = suivi.saut(positionMs); // r.nouveauSegment, r.passageSansSousTitre

// Dictée
suivi.debutDictee();         // le segment d'écoute est figé
final decision = suivi.finDictee(bornesManuelles: null);

switch (decision) {
  case BornesProposees(:final bornes, :final idsARemplacer):
    // insérer le sous-titre, supprimer idsARemplacer, puis :
    suivi.valider(decision, id: 'nouvel-id');
  case ConfirmationRequise():     // demander : étendre le début ?
    final suite = oui ? decision.etendre() : decision.garder(); // nouvelle décision
  case ChevauchementDetecte():    // demander : remplacer, ajuster ou annuler
    final suite = decision.remplacer(); // ou decision.ajuster() ou decision.annuler()
  case ChoixPassageRequis():      // demander quel passage viser
    final suite = decision.choisir(Bornes(debut, fin));
  case BornesRedictee():          // redictée : bornes inchangées
  case Annulation():              // rien à poser
}
```

## Événements

| Méthode | Effet |
| --- | --- |
| `lecture(p)` | Avance continue jusqu'à `p`. La fin du segment devient la position la plus avancée atteinte. Si `p` est en arrière de la position actuelle, c'est un `saut`. Ignoré pendant une dictée. |
| `pause()` / `reprise()` | Aucun effet sur les bornes (même segment). |
| `saut(p)` | `p` jusqu'à la position la plus avancée du segment : même segment (retour en arrière ou saut dans le passage écouté). `p` au-delà : nouveau segment qui commence en `p`, et le passage sauté est renvoyé (`ResultatDeplacement.passageSansSousTitre`) et mémorisé (`passagesSansSousTitre`). Lève `StateError` pendant une dictée. |
| `debutDictee()` | Fige le segment d'écoute. |
| `finDictee({bornesManuelles})` | Renvoie la décision. Lève `StateError` si aucune dictée n'est en cours. |
| `annulerDictee()` | Abandon (échec de la dictée) : rien n'est posé, l'écoute est conservée. |
| `apercu({bornesManuelles})` | Même calcul que `finDictee`, sans rien changer : pour afficher les bornes du segment écouté (EF3). |
| `redicter(id)` | Renvoie `BornesRedictee` avec les bornes de l'existant. Ne touche pas à l'écoute en cours. |
| `valider(BornesProposees, id:)` | À appeler une fois le sous-titre posé. Retire les sous-titres remplacés, ajoute le nouveau, et ouvre le segment suivant à la fin des bornes posées. |
| `synchroniserExistants(liste)` | À appeler après toute modification faite ailleurs (ajustement, suppression, décalage en bloc, annulation, import). |

## Décisions

`DecisionDictee` est une classe scellée : le compilateur impose de traiter chaque cas.

| Décision | Quand | Ce que l'appelant fait |
| --- | --- | --- |
| `BornesProposees` | Cas normal | Poser les bornes ; supprimer `idsARemplacer` (non vide seulement après `remplacer()`) ; `valider`. `passagesSansSousTitre` informe des passages restés sans sous-titre. |
| `ConfirmationRequise` | Retour en arrière réécouté avant le début du segment | `etendre()` (début étendu, `bornesEtendues`), `garder()` (`bornesSansExtension`, `StateError` si nulles) ou `annuler()`. |
| `ChevauchementDetecte` | Les bornes recouvrent un sous-titre existant | `remplacer()` (supprime les conflits), `ajuster()` (réduit à la partie libre ; vérifier `ajustementPossible`) ou `annuler()`. |
| `ChoixPassageRequis` | Dictée sans nouvelle écoute depuis le dernier sous-titre | Demander le passage (`dernierSousTitre` est un candidat, ou `redicter`), puis `choisir(Bornes)`. |
| `BornesRedictee` | `redicter(id)` | Changer le texte seulement. |
| `Annulation` | `annuler()` | Rien. |

## La règle, cas par cas

- **Début** : début de l'écoute du nouveau segment, en principe la fin du précédent (`valider` fixe le début suivant à la fin des bornes posées).
- **Fin** : position la plus avancée atteinte avant la dictée, même si la lecture est revenue en arrière ensuite.
- **Pause puis reprise** : même segment.
- **Retour en arrière** : dans le segment, les bornes couvrent le passage. Avant le début du segment, le début est étendu seulement si le passage est réellement relu, et `ConfirmationRequise` est renvoyé. Relire un sous-titre déjà posé n'étend rien : seule la partie non sous-titrée compte.
- **Saut en avant** : nouveau segment ; le passage sauté (du début de l'ancien segment à la cible) est signalé et reste dans `passagesSansSousTitre` tant qu'un sous-titre ne le couvre pas.
- **Bornes manuelles** : `finDictee(bornesManuelles:)` les fait primer sur le calcul (pas de confirmation ni de choix du passage). Le chevauchement reste vérifié.
- **Chevauchement** : toujours un résultat explicite. Deux bornes qui se touchent (fin = début) ne se chevauchent pas.
- **Redictée** : `redicter(id)`, les bornes restent.
- **Dictée sans nouvelle écoute** : `ChoixPassageRequis`.

## Points à connaître

- Pendant une dictée, les ticks `lecture` tardifs sont ignorés et `saut` lève une erreur : le segment est figé, donc la durée de la dictée n'a aucun effet.
- Si des bornes manuelles ou ajustées se terminent avant la position de lecture, le segment suivant commence à leur fin (« fin du précédent ») et couvre donc le passage déjà écouté entre les deux.
- `ajuster()` n'est possible que si la partie libre est d'un seul tenant ; si un sous-titre existant est au milieu des bornes, il faut `remplacer()` ou `annuler()`.
- Un saut en avant, même de quelques millisecondes au-delà de la position la plus avancée, ouvre un nouveau segment. L'interface doit utiliser `lecture` pour la lecture normale et `saut` pour les déplacements voulus.

## Tests

```
dart pub get
dart analyze
dart test
```

- `test/regle_test.dart` : un groupe par cas de la règle (début et fin, pause, retour en arrière, saut en avant, bornes manuelles, chevauchement, redictée, dictée sans écoute, erreurs d'état).
- `test/propriete_test.dart` : 100 scénarios générés (graine fixe, 10 segments chacun) avec gigue de ±80 ms sur les positions de lecture, pauses, retours internes, relectures, sauts en avant, retours dans un passage sans sous-titre, bornes manuelles et redictées. Chaque borne est comparée à la vérité terrain du générateur à 0,3 s près (critère des 50 segments).
