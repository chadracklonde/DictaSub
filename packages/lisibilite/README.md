# lisibilite

Paquet Dart pur de DictaSub (lot 10) : alertes de lisibilité (EF22) et proposition de découpage d'une dictée trop longue (EF25). Aucune dépendance autre que `characters` (graphèmes). Les temps sont en millisecondes, comme dans `packages/modele` ; le paquet ne dépend pas de `modele` et prend des entiers et des chaînes, l'appelant fait la conversion avec `SousTitre`.

```dart
import 'package:lisibilite/lisibilite.dart';
```

## Configuration

```dart
const config = ConfigurationLisibilite(); // 2 lignes, 42 car./ligne, 17 car./s
const stricte = ConfigurationLisibilite(maxLignes: 1, maxCaracteresParLigne: 32);
```

Les trois limites sont réglables (`copieAvec` pour en changer une seule).

## Alertes de lisibilité (EF22)

```dart
final alertes = analyserLisibilite(
  texte: 'Nous sommes arrivés hier soir\nà Kinshasa après une longue route',
  dureeMs: 3000,
  config: config, // facultatif
);
for (final a in alertes) {
  print('${a.type} mesuré=${a.valeur} limite=${a.limite} : ${a.message}');
}
```

Chaque `AlerteLisibilite` donne :

| Champ | Contenu |
| --- | --- |
| `type` | `nombreDeLignes`, `longueurDeLigne` ou `vitesseDeLecture` |
| `valeur` | valeur mesurée (`double.infinity` pour une vitesse sur une durée nulle) |
| `limite` | limite de la configuration qui est dépassée |
| `ligne` | numéro de la ligne (à partir de 1), pour `longueurDeLigne` seulement |
| `message` | phrase française prête à afficher |

Règles de mesure :

- Les caractères sont des graphèmes : « é » précomposé ou décomposé, un drapeau, un emoji composé comptent pour un.
- Les lignes sont celles du texte (`\n`) ; les retours à la ligne en début et fin sont ignorés. Un texte vide n'a jamais d'alerte.
- Vitesse : graphèmes de toutes les lignes, espaces compris, retours à la ligne exclus, divisés par la durée en secondes.
- Une limite n'est dépassée que strictement : 42 caractères ou 17 car./s sont acceptés.

## Découpage d'une dictée trop longue (EF25)

```dart
final proposition = proposerDecoupage(
  texte: dictee,
  debutMs: 120000, // bornes du passage écouté, pas de la dictée
  finMs: 135000,
  strategie: StrategieRepartition.pauses, // ou proportionnelle (défaut)
  pauses: const [IntervalleSilence(126000, 127200)], // temps de la vidéo
);

if (proposition.decoupageNecessaire) {
  // Montrer proposition.segments à l'utilisateur ; ne créer les
  // sous-titres qu'après sa validation.
}
```

`proposerDecoupage` est une fonction pure : elle renvoie une `PropositionDecoupage` et ne modifie rien. L'application décide de l'appliquer ou non.

Garanties, vérifiées par des tests de propriété (milliers de cas aléatoires : français accentué, swahili, accents combinants, emoji, textes sans ponctuation, mots plus longs qu'une ligne, passages de 0 ms à 1 h) :

- Les segments sont jointifs : le premier commence à `debutMs`, le dernier finit à `finMs`, chacun commence où le précédent finit. Aucun temps hors bornes, aucun chevauchement, la somme des durées vaut la durée du passage, chaque segment dure au moins 1 ms.
- Le texte n'est ni perdu ni modifié (seuls les blancs sont normalisés et les lignes recoupées), dans l'ordre.
- Chaque segment respecte le nombre et la longueur de lignes de la configuration, avec des lignes équilibrées. Un segment n'est jamais coupé au milieu d'un graphème.
- Priorité des coupures : fin de phrase (`. ! ? …`), puis ponctuation (`, ; : — –`), puis entre deux mots, enfin entre deux graphèmes pour un mot plus long qu'une ligne. Les initiales et abréviations courantes (« M. », « Dr. », « Mme. »…) ne comptent pas comme fins de phrase. Les espaces insécables (avant `? ! : ;`) ne sont jamais coupées.
- À nombre de segments égal, la coupe aux phrases l'emporte ; le nombre de segments est réduit au minimum compatible avec des coupures propres. Un texte qui tient en un sous-titre n'est pas coupé.
- Les temps de la dictée n'interviennent jamais : seuls comptent les bornes du passage écouté et les pauses fournies.

Autres éléments de l'API :

- `SegmentPropose` : `texte` (lignes séparées par `\n`), `debutMs`, `finMs`, `dureeMs`, `alertes`.
- `PropositionDecoupage` : `segments`, `decoupageNecessaire`, `alertes` (toutes), `respecteLesLimites`, `strategie` (stratégie réellement utilisée).
- Un texte vide donne aucun segment. Des bornes invalides (`debutMs < 0` ou `finMs < debutMs`) lèvent `ArgumentError`.

Limites connues :

- Le découpage règle les lignes, pas la vitesse : sur un passage trop court, chaque segment garde une vitesse proche de la moyenne. Les alertes de vitesse restantes sont renvoyées dans `segment.alertes`, jamais masquées.
- Si le passage dure moins de 1 ms par segment, le texte reste en un seul segment (avec ses alertes de lignes).
- La détection d'abréviations est une liste courte ; une abréviation hors liste peut être prise pour une fin de phrase.
- Un mot plus long qu'une ligne est coupé sans trait d'union.
- Pas de gestion de l'écriture sans espaces (chinois, japonais) : hors cible.

## Les deux répartitions des temps

Le texte est d'abord découpé ; il reste à donner un début et une fin à chaque morceau.

- **`StrategieRepartition.proportionnelle`** : chaque morceau reçoit une durée proportionnelle au nombre de graphèmes de son texte.
- **`StrategieRepartition.pauses`** : l'appelant fournit les silences de la voix du passage (`IntervalleSilence`, en ms de la vidéo ; le paquet n'analyse aucun audio). La coupe idéale est calculée comme ci-dessus, mais sur le seul temps de parole (silences retirés) ; elle est ramenée au milieu de la pause la plus proche si celle-ci est à moins d'une demi-longueur moyenne de segment, sinon elle reste sur la position calculée. Les pauses hors bornes, vides ou qui se chevauchent sont recadrées ou fusionnées. Sans pause utilisable, ou passage entièrement silencieux, repli sur la proportionnelle (`proposition.strategie` l'indique).

Exemple (test du paquet) : trois phrases de 41 graphèmes sur 0-30 000 ms. La proportionnelle coupe à 10 000 et 20 000 ms. Avec des pauses à 11 000-12 000 et 21 000-23 000 ms, la répartition par pauses coupe à 11 500 et 22 000 ms, dans les silences.

| | Proportionnelle | Selon les pauses |
| --- | --- | --- |
| Donnée nécessaire | aucune | silences de la voix (détection à fournir) |
| Résultat | toujours le même, sans surprise | dépend de la qualité de la détection |
| Calage sur la voix | coupes possibles en pleine parole | coupes dans les silences quand il y en a |
| Hypothèse | débit constant ; vrai si le texte dicté suit le rythme de l'original | idem entre deux pauses, plus une pause qui correspond à une coupure du sens |
| Risque | un sous-titre change au mauvais moment | une pause de respiration ou d'hésitation n'est pas une frontière de phrase : coupe à un endroit voulu par le rythme de la voix mais pas par le sens |
| Cas dégradé | aucun | aucune pause : repli sur la proportionnelle |

Pour fixer le point ouvert du cahier des charges (« pauses de la voix ou longueur du texte ») : ces éléments sont des raisonnements et des essais sur textes inventés, pas encore une mesure sur vidéos réelles. Proposition à vérifier aux essais : proportionnelle par défaut, car elle ne dépend de rien ; selon les pauses dès que la forme d'onde du lot 9 fournit des silences fiables, avec le repli déjà prévu. À mesurer sur quelques passages réels dictés en swahili et en français : combien de coupes tombent à moins de 300 ms d'un changement de phrase de la voix, et si l'utilisateur corrige moins les temps avec les pauses qu'avec la proportion. Le texte dicté étant une traduction, sa longueur relative peut différer de celle de l'original d'un passage à l'autre, ce qui pénalise surtout la proportionnelle.

## Tests

```
dart pub get
dart analyze
dart test
GRAINE=5 ESSAIS=5000 dart test test/proprietes_test.dart   # campagne plus large
```
