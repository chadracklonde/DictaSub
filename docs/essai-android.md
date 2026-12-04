# DictaSub – Essai sur Android

Guide pour installer l'APK de test et relever ce qui marche ou non sur un vrai téléphone. Rien de l'application n'a encore tourné sur appareil : ce premier essai sert à trouver les problèmes.

## Obtenir l'APK

L'APK est construit par GitHub Actions (`.github/workflows/apk.yml`) à chaque envoi sur la branche.

1. Ouvrir le dépôt sur GitHub, onglet **Actions**, workflow **APK de test**.
2. Choisir l'exécution la plus récente, terminée en vert.
3. Dans **Artifacts**, télécharger `dictasub-debug-…` (un fichier zip d'environ 118 Mo).
4. Le décompresser : il contient `app-debug.apk`.
5. Envoyer le fichier sur le téléphone (câble, Drive, e-mail).

C'est un APK de débogage, signé avec une clé de débogage : il convient aux essais, pas à la diffusion.

## Installer

1. Sur le téléphone, ouvrir `app-debug.apk`.
2. Autoriser l'installation depuis cette source quand Android le demande.
3. Si Google Play Protect avertit, choisir « Installer quand même » : l'application n'est pas publiée sur le Play Store.

## Avant de tester : ce qui n'est pas encore là

- **Transcription automatique : pas branchée.** Une dictée enregistre l'audio et pose le sous-titre aux bons temps, mais le texte reste à écrire au clavier. Un message l'indique. Les moteurs (Scribe, Whisper local) arrivent au LOT 6.
- La clé ElevenLabs se saisira dans **Réglages**, mais elle ne sert pas encore.
- Forme d'onde : extraction réelle, jamais essayée sur un téléphone.
- Vidéos très longues (plus d'une heure) : jamais essayées sur un téléphone.

## Parcours à essayer

1. **Lancement** : l'écran « Mes projets » s'affiche, vide.
2. **Nouveau projet** : choisir une vidéo (courte d'abord), les langues, créer. Noter si la vidéo s'ouvre sans copie et sans erreur.
3. **Lecture** : lecture, pause, ±5 s et ±10 s, rejeu du dernier passage, vitesse, boucle.
4. **Dictée, mode « Maintenir »** : maintenir le bouton, parler, relâcher. Vérifier qu'un sous-titre apparaît avec les temps du passage écouté.
5. **Dictée, mode « Appuyer / réappuyer »** : même essai.
6. **Corriger** : toucher un sous-titre, modifier le texte, vérifier que les temps ne changent pas. Essayer « Redicter » et « Annuler ».
7. **Fermeture forcée** : pendant une dictée, fermer l'application depuis la liste des applications récentes, puis la rouvrir. Les sous-titres validés et l'audio doivent être retrouvés.
8. **Exporter** : exporter en SRT et en VTT, ouvrir le fichier dans un lecteur vidéo.
9. **Réglages** : ouvrir, changer un seuil, revenir.
10. **Appel entrant** pendant une dictée : l'audio déjà capté ne doit pas être perdu.

## Ce qu'il faut relever

Pour chaque problème : l'écran, ce que vous faisiez, ce qui s'est passé, et le modèle du téléphone avec sa version d'Android. Une capture d'écran aide.

Points qui comptent le plus :

- La vidéo s'ouvre-t-elle (sélecteur système, adresse `content://`) ? La lecture est-elle fluide ? L'image est-elle noire (problème connu de media_kit sur certains appareils) ?
- Le micro enregistre-t-il, et la fin de la dictée est-elle coupée ?
- Les temps du sous-titre correspondent-ils au passage écouté ?
- L'application perd-elle quelque chose après une fermeture forcée ?
- La forme d'onde apparaît-elle, et en combien de temps sur une vidéo longue ?
- Consommation de batterie et échauffement pendant la lecture et l'extraction.

## Si l'installation ou le lancement échoue

Noter le message exact. Un téléphone branché en USB avec le débogage activé permet de lire les journaux (`adb logcat`), utiles pour comprendre un plantage.
