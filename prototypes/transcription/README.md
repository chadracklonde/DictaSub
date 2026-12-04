# LOT 1 – Essais de transcription

Outil jetable qui compare Scribe, gpt-transcribe et Whisper local sur des clips réels. Voir `docs/plan-des-lots.md`.

## Installation

```
python3 -m venv .venv && . .venv/bin/activate
pip install -r requirements.txt   # ffmpeg doit être installé
pytest                            # 7 tests, aucun accès réseau
```

## Corpus

Mettez vos clips (5 à 30 s) dans `corpus/` et décrivez-les dans `corpus/manifeste.csv`
(modèle : `corpus/manifeste.exemple.csv`). Colonnes : `fichier`, `langue` (fr, en, sw), `categorie`, `reference`.
Les clips et les résultats ne sont pas versionnés.

## Clés (variables d'environnement, jamais dans le dépôt)

- `ELEVENLABS_API_KEY`, modèle via `ELEVENLABS_STT_MODEL` (défaut `scribe_v1`, à remplacer par l'identifiant de Scribe v3)
- `OPENAI_API_KEY`, modèle via `OPENAI_STT_MODEL` (défaut `gpt-4o-transcribe`, à confirmer)

## Utilisation

```
python -m essais.campagne --moteurs whisper-base whisper-small      # local
python -m essais.campagne --moteurs scribe openai --max-clips 5     # affiche le volume d'audio, demande --yes
python -m essais.campagne --moteurs scribe openai --yes
python -m essais.campagne --moteurs whisper-small --langue-auto     # kingwana : détection automatique
python -m essais.coupure --clip corpus/fr_01.wav --en-ligne scribe --local whisper-base --yes --repetitions 20
python -m essais.rapport                                            # resultats/rapport.md
```

## Limites connues

- Whisper tourne via faster-whisper (mêmes modèles que whisper.cpp, vitesses différentes) : les durées et la mémoire sont à refaire avec whisper.cpp sur l'Android visé.
- Le pic de mémoire est celui du processus entier, pas du seul moteur.
- La coupure réseau est simulée (trafic dirigé vers un port fermé) : elle valide la bascule, pas un réseau instable réel.
- Le moteur `factice` ne sert qu'à valider la chaîne.
