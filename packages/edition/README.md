# edition

Logique d'édition de la liste de sous-titres de DictaSub (LOT 8 : EF9, EF10, EF12, EF13, EF23). Dart pur, sans interface. Dépend seulement de `modele` (`SousTitre`, temps en millisecondes).

```dart
import 'package:edition/edition.dart';
```

## Principes

- **Document immuable** : `Document` est une liste de `SousTitre` toujours triée (début, fin, id), sans chevauchement, à identifiants uniques et sans temps négatif. Une opération ne le modifie jamais.
- **Chaque opération renvoie un `Resultat`** :
  - `Succes(document, entree)` : le nouveau document et l'`EntreeHistorique` ;
  - `Conflit` : l'opération créerait un chevauchement ; rien n'est appliqué ; l'appelant décide ;
  - `Invalide(motif, message)` : demande incorrecte (id inconnu, temps négatif, sans effet, etc.).
- **Jamais de chevauchement silencieux.** Deux sous-titres qui se touchent (fin = début) ne se chevauchent pas.
- **Règle d'horodatage** : `corrigerTexte` et `redicter` ne changent jamais les temps (garanti par des tests unitaires et de propriété) ; elles ne peuvent pas produire de conflit.

## Opérations (méthodes de `Document`)

| Méthode | Exigence | Rôle |
|---|---|---|
| `ajusterBornes(id, {debutMs, finMs})` | EF9 | Change début et/ou fin. |
| `decaler(deltaMs, {depuisIndex, jusquaIndex, borner})` | EF10 | Décale les sous-titres d'index `[depuisIndex, jusquaIndex[` (tous par défaut). |
| `decalerParTemps(deltaMs, {depuisMs, jusquaMs, borner})` | EF10 | Décale ceux dont le début est dans `[depuisMs, jusquaMs[`. |
| `corrigerTexte(id, texte)` | EF12 | Nouveau texte, temps et clip inchangés. |
| `redicter(id, {texte, clipAudio})` | EF13 | Nouveau texte et nouveau clip, temps inchangés. |
| `supprimer(id)` | EF23 | Retire le sous-titre. |
| `inserer(sousTitre)` | | Ajoute à sa place selon ses temps. |

Décalage négatif : jamais de temps négatif. Par défaut, un décalage qui en produirait un est refusé (`MotifInvalide.tempsNegatif`) ; avec `borner: true`, il est réduit pour que le premier sous-titre décalé arrive exactement à 0 (durées et écarts conservés).

## Conflits et résolutions

```dart
switch (document.ajusterBornes('b', finMs: 3500)) {
  case Succes(:final document, :final entree):
    // appliquer : voir Edition.appliquer
  case Conflit c:
    c.concernes;                // sous-titres chevauchés
    c.resolutionsPossibles;     // résolutions applicables
    final r = c.resoudre(Resolution.ajusterVoisins); // Succes, Conflit ou Invalide
  case Invalide(:final motif, :final message):
    // afficher le message
}
```

Résolutions (`Resolution`) :

- `remplacer` : supprime les sous-titres chevauchés et applique l'opération. Réussit toujours.
- `ajusterVoisins` : raccourcit les voisins (leur fin ou leur début). Impossible si un voisin serait recouvert en entier, coupé en deux ou vidé : on reçoit alors un `Conflit` (rien n'est appliqué) dont `irreductibles` liste ces voisins.
- `ajusterElement` : raccourcit le sous-titre modifié ou inséré pour qu'il tienne dans la place libre. Seulement pour une opération sur un seul sous-titre (`ajusterBornes`, `inserer`) ; sinon `Invalide(resolutionInapplicable)`. Même repli en `Conflit` s'il serait vidé ou devrait enjamber un voisin.
- **Annuler** : ignorer le `Conflit`. Le document de départ n'a pas changé.

Une résolution réussie produit un seul `Succes`, donc une seule entrée d'historique (annulable d'un coup, suppressions comprises).

## Historique : annuler et rétablir

`EntreeHistorique` est une différence : seuls les sous-titres touchés sont gardés (`avant` / `apres`, `null` = absent). La mémoire reste petite même pour un long document.

`Edition` (document + `Historique`) est la façade pour une session :

```dart
var e = Edition(Document.depuis(sousTitres));        // ou Edition.vide()
final r = e.document.supprimer('b');
if (r is Succes) e = e.appliquer(r);                  // empile l'entrée
e = e.annuler() ?? e;                                 // null s'il n'y a rien à annuler
e = e.retablir() ?? e;
e.peutAnnuler; e.peutRetablir;
```

- Pile bornée : `Historique(limite: 100)` par défaut ; au-delà, les plus anciennes entrées sont oubliées.
- Toute nouvelle opération appliquée vide la pile de rétablissement.
- `appliquer` lève `StateError` si le résultat ne part pas du document courant (résultat périmé).
- `Document.appliquerEntree` / `annulerEntree` sont disponibles pour une gestion de l'historique à la main.

## Tests

```
cd packages/edition
dart pub get
dart test
```

- `test/operations_test.dart` : cas par opération, conflits, résolutions, historique.
- `test/proprietes_test.dart` : suites aléatoires (graines fixes) : invariants (trié, sans chevauchement, sans temps négatif) après chaque opération ; annuler toute la suite restitue l'état initial et rétablir restitue l'état final ; texte/redictée ne changent aucun temps ; un conflit laisse le document intact ; historique borné ; l'entrée est réversible.

## Limites connues

- Un sous-titre de durée nulle est accepté (le modèle l'autorise) ; deux sous-titres de durée nulle au même instant se chevauchent.
- `Document` recopie la liste à chaque opération (O(n log n)) : sans souci pour quelques milliers de sous-titres, à mesurer au-delà.
- Rien n'est persisté ici : la sauvegarde automatique est l'affaire d'un autre lot.
