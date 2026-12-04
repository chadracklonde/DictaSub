# DictaSub – Signature de l'application Android

Un APK doit être signé pour s'installer. L'APK de test (`apk.yml`) est signé avec une clé de débogage, ce qui ne convient pas à une diffusion. Ce guide met en place la **clé de production**.

## À savoir avant de commencer

- **Cette clé est définitive.** Android n'accepte une mise à jour que si elle est signée avec la même clé que la version installée. Si vous la perdez, vos collègues devront désinstaller l'application (et perdre ses données locales) pour installer une nouvelle version. Faites **deux sauvegardes** du fichier et de ses mots de passe, dans deux endroits sûrs distincts (gestionnaire de mots de passe, clé USB rangée).
- **Ne la partagez jamais dans une conversation, un e-mail ou le dépôt.** Ni le fichier `.jks`, ni les mots de passe. Elle se génère sur votre ordinateur et se range dans les secrets de GitHub, qui la chiffrent. Le dépôt ignore déjà `*.jks`, `*.keystore` et `key.properties`.
- Le certificat est public, pas la clé : l'empreinte SHA-256 affichée par le build peut être notée et partagée pour vérifier qu'un APK vient bien de vous.

## 1. Générer la clé (une seule fois, sur votre ordinateur)

Java doit être installé (`keytool` en fait partie). Dans un terminal :

```
keytool -genkeypair -v -keystore dictasub-release.jks -alias dictasub \
  -keyalg RSA -keysize 4096 -validity 10000
```

Il demande deux mots de passe (le fichier, puis la clé) et votre identité (nom, organisation). Choisissez des mots de passe longs et notez-les dans votre gestionnaire. L'alias est `dictasub` ; gardez-le tel quel ou notez le vôtre.

Vérifier le résultat :

```
keytool -list -v -keystore dictasub-release.jks
```

## 2. Ajouter les secrets sur GitHub

Sur le dépôt : **Settings > Secrets and variables > Actions > New repository secret**. Quatre secrets :

| Nom | Valeur |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | le fichier `.jks` encodé en base64 (voir ci-dessous) |
| `ANDROID_KEYSTORE_PASSWORD` | mot de passe du fichier |
| `ANDROID_KEY_ALIAS` | `dictasub` |
| `ANDROID_KEY_PASSWORD` | mot de passe de la clé |

Encoder le fichier :

- macOS : `base64 -i dictasub-release.jks | pbcopy`
- Linux : `base64 -w0 dictasub-release.jks`
- Windows (PowerShell) : `[Convert]::ToBase64String([IO.File]::ReadAllBytes("dictasub-release.jks")) | Set-Clipboard`

Collez le résultat directement dans le champ du secret.

## 3. Construire l'APK signé

Sur le dépôt : **Actions > APK signé (production) > Run workflow**, ou poussez une étiquette de version (`git tag v1.0.0 && git push origin v1.0.0`).

Le workflow :
1. refuse de démarrer si un secret manque ;
2. lance l'analyse et les tests ;
3. construit `app-release.apk` ;
4. vérifie la signature avec `apksigner` et échoue si l'APK porte la clé de débogage ;
5. affiche l'empreinte SHA-256 du certificat (à noter) ;
6. supprime le fichier de clé et publie l'APK dans **Artifacts** (`dictasub-signe-…`, conservé 30 jours).

## 4. Numéro de version

Chaque version installée doit avoir un numéro plus grand que la précédente, sinon Android refuse la mise à jour. Il se règle dans `app/pubspec.yaml`, ligne `version: 1.0.0+1` : la partie avant le `+` est le nom affiché, la partie après est le numéro interne (`+1`, `+2`, `+3`…). Augmentez le numéro interne à chaque version diffusée.

## Construire en local (facultatif)

Créer `app/android/key.properties` (ignoré par git) :

```
storeFile=/chemin/absolu/vers/dictasub-release.jks
storePassword=…
keyAlias=dictasub
keyPassword=…
```

puis `flutter build apk --release`. Sans ce fichier ni les variables d'environnement `ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` et `ANDROID_KEY_PASSWORD`, le build release reste possible mais est signé avec la clé de débogage, et Gradle l'indique par un avertissement.

## Réserves

- La réduction du code (R8) est désactivée pour la V1 : media_kit et le micro utilisent du code natif qui n'a pas été vérifié sur appareil. L'APK en est plus gros.
- L'APK release n'a jamais été essayé sur un téléphone. Le premier essai doit se faire avec lui, pas seulement avec l'APK de débogage : un build release peut se comporter autrement.
- Le nom d'application affiché est « DictaSub ». L'identifiant `dev.dictasub.dictasub` est définitif une fois l'application installée chez d'autres personnes : le changer l'empêcherait de se mettre à jour.
