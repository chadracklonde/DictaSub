# formats

Paquet Dart pur (sans Flutter) des formats d'échange de DictaSub : export SRT et VTT (EF16), import SRT (EF26), fichier projet (EF24). Dépend de `packages/modele` (`SousTitre`, temps en ms) par chemin, de `archive` (zip) et de `crypto` (SHA-256).

```dart
import 'package:formats/formats.dart';
```

Les fonctions travaillent sur des `String` et des `Uint8List` : la lecture et l'écriture des fichiers restent à l'appelant. Écrire les textes en UTF-8, sans BOM.

## SRT et VTT

```dart
String exporterSrt(List<SousTitre> sousTitres, {String finDeLigne = '\n'});
String exporterVtt(List<SousTitre> sousTitres, {String finDeLigne = '\n'});
```

- Sous-titres triés par début (ordre stable), numérotés à partir de 1.
- SRT : `HH:MM:SS,mmm`. VTT : en-tête `WEBVTT`, `HH:MM:SS.mmm`, et `&`, `<`, `>` échappés (`&amp;`, `&lt;`, `&gt;`). Les heures peuvent dépasser deux chiffres.
- `finDeLigne` (`\n` ou `\r\n`) s'applique partout, y compris dans les textes multi-lignes et en fin de fichier.
- Un sous-titre au texte vide est omis, et les lignes vides à l'intérieur d'un texte sont supprimées (elles terminent un bloc dans les deux formats).

## Import SRT

```dart
ResultatImportSrt importerSrt(String contenu, {String Function(int)? genererId});
```

Garde les temps du fichier. Tolère : BOM, CRLF / LF / CR, virgule ou point, millisecondes sur 1 à 3 chiffres (`1.5` = 1500 ms), heures absentes, lignes vides multiples, blocs non séparés par une ligne vide, numéros absents ou faux (ignorés, seuls les temps comptent). Les balises simples (`<i>`, `<b>`, `<u>`, `<font ...>`, `{\an8}`...) sont retirées et le texte gardé. Un sous-titre au texte vide est conservé (à redicter).

`ResultatImportSrt` :

| Champ | Sens |
| --- | --- |
| `sousTitres` | sous-titres lus, ids `srt-1`, `srt-2`... (ou `genererId`) |
| `ignorees` | `LigneIgnoree(numeroLigne, contenu, raison)` : tout texte ou numéro qui n'a pu être rattaché. Le contenu est gardé : rien n'est perdu en silence |
| `avertissements` | corrections (fin avant début ramenée au début) |
| `balisesRetirees` | nombre de balises de style retirées |
| `propre` | `true` si rien n'est ignoré ni corrigé |

Cas ambigu : un texte laissé seul sur une ligne numérique juste avant un horodatage, sans ligne vide, est pris pour un numéro ; il est alors listé dans `ignorees`.

## Fichier projet (EF24)

Archive zip :

```
projet.json          manifeste versionné
clips/<chemin>       clips audio dictés (chemin = SousTitre.clipAudio)
```

Pas de vidéo, pas de clé d'API : seuls les champs ci-dessous sont écrits.

```dart
Uint8List exporterProjet(ProjetDictaSub projet, Map<String, Uint8List> clips);
ProjetImporte importerProjet(Uint8List octets,
    {int tailleMaxOctets = 2 GiB, int nombreMaxEntrees = 100000});
bool cheminRelatifSur(String chemin);
```

`ProjetDictaSub` : `nom`, `langues` (codes, ex. `['sw','fr']`), `sousTitres`, `video` (`ReferenceVideo?`). `ProjetImporte` : `projet`, `clips` (chemin vers octets), `versionFichier`.

`projet.json` (version 1) :

```json
{
  "format": "dictasub-projet", "version": 1,
  "nom": "...", "langues": ["sw", "fr"],
  "video": {"nom": "IMG_0042.mp4", "tailleOctets": 3221225472, "dureeMs": 4000123},
  "sousTitres": [{"id": "a", "debutMs": 0, "finMs": 2000, "texte": "...", "clip": "a.m4a"}],
  "clips": [{"chemin": "a.m4a", "tailleOctets": 1000, "sha256": "..."}]
}
```

### Ré-association de la vidéo

`ReferenceVideo(nom, tailleOctets, dureeMs)` décrit la vidéo d'origine. Sur l'autre appareil, construire la référence de la vidéo choisie et comparer :

```dart
final ecarts = importe.projet.video!.differences(choisie); // [] si identique
final memeVideo = importe.projet.video!.estLaMemeVideo(choisie, toleranceDureeMs: 500);
```

La taille doit être identique et la durée proche (tolérance par défaut 500 ms). Le nom est indicatif et n'entre pas dans la comparaison. L'empreinte est légère : deux vidéos distinctes de même taille et de même durée seraient confondues (cas improbable) ; une empreinte du début du fichier pourra s'ajouter dans une version 2 si besoin.

### Vérifications à l'import

`importerProjet` lève `ErreurProjet(code, message)` (rien n'est renvoyé à moitié) :

| Code | Cas |
| --- | --- |
| `archiveIllisible` | pas un zip, vide, tronqué, taille réelle différente de la taille déclarée |
| `projetAbsent`, `jsonInvalide`, `formatInconnu` | manifeste absent, illisible, ou autre type de fichier |
| `versionNonSupportee` | version du fichier supérieure à `versionFormatProjet` (1) : message invitant à mettre l'application à jour |
| `champInvalide` | champ manquant ou mal typé, temps incohérents |
| `cheminDangereux` | zip slip : chemin absolu, `..`, `.`, `\`, lettre de lecteur, segment vide, caractère de contrôle, lien symbolique, doublon ; vaut aussi pour les chemins du manifeste et des sous-titres |
| `entreeInattendue` | entrée hors `projet.json` et `clips/`, ou clip non déclaré |
| `tropVolumineux` | taille décompressée déclarée au-delà de `tailleMaxOctets` (contrôlée avant décompression), trop d'entrées |
| `clipManquant`, `integriteClip` | clip référencé ou déclaré mais absent ; taille ou SHA-256 différents |

Aucun fichier n'est écrit par ce paquet : les clips sont rendus en mémoire sous des chemins déjà vérifiés. Les clips sont de l'audio court ; ne pas y mettre de vidéo. `exporterProjet` lève `ArgumentError` pour un chemin de clip dangereux ou un clip référencé mais absent.

## Tests

```
dart pub get && dart analyze && dart test
```

`test/lecteurs_test.dart` relit les SRT et VTT produits avec `ffprobe` et `ffmpeg` (ignoré s'ils sont absents). `DICTASUB_SORTIE=<dossier>` garde les fichiers produits pour les essayer dans d'autres lecteurs.
