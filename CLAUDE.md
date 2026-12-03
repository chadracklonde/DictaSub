# DictaSub – consignes pour Claude Code

Application de sous-titrage par dictée vocale. Lire `docs/cahier-des-charges.md` avant de coder.

## Commits (obligatoire)

- Auteur et committer : `Chadrack Londe <chadracktambwe@gmail.com>`.
- Aucune mention de Claude : ni `Co-Authored-By`, ni ligne de session.

## Langue

Échanges, documentation et interface en français.

## Cible

- Android d'abord (milieu ou haut de gamme). Ensuite Windows et macOS. iPhone à décider après les essais.
- Base proposée : Flutter, à confirmer par les essais (`docs/choix-techniques.md`).

## Règles à ne pas casser

- Le sous-titre prend les temps du passage écouté, jamais ceux de la dictée.
- Corriger ou redicter un texte ne change pas son horodatage.
- Aucune dictée ne doit être perdue (coupure réseau, fermeture forcée). Sauvegarde automatique.
- Les vidéos dépassent souvent une heure : ne pas les charger entièrement en mémoire.
- La vidéo reste sur l'appareil ; seul l'audio dicté peut être envoyé en ligne.
- Aucune clé d'API dans le code ni dans le dépôt.

## Ordre de travail

1. Prototype des essais de transcription.
2. Prototype Android : importer, écouter, pause, dicter, insérer.
3. V1 complète, puis tests sur le terrain.
