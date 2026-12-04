"""Lance la campagne d'essais : python -m essais.campagne --help"""
import argparse
import csv
import sys
from pathlib import Path

from . import metriques, moteurs

RACINE = Path(__file__).resolve().parent.parent
CHAMPS = ["moteur", "clip", "langue_demandee", "categorie", "reference", "texte",
          "erreurs_souple", "mots", "erreurs_stricte", "duree_s", "memoire_mo", "erreur"]


def lire_manifeste(chemin: Path) -> list[dict]:
    with open(chemin, encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


def audio_minutes(clips: list[Path]) -> float:
    import subprocess
    total = 0.0
    for c in clips:
        out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration",
                              "-of", "csv=p=0", str(c)], capture_output=True, text=True)
        total += float(out.stdout.strip() or 0)
    return total / 60


def main(argv=None) -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--manifeste", type=Path, default=RACINE / "corpus" / "manifeste.csv")
    p.add_argument("--moteurs", nargs="+", required=True,
                   help="scribe openai whisper-base whisper-small whisper-large-v3-turbo factice")
    p.add_argument("--sortie", type=Path, default=RACINE / "resultats" / "resultats.csv")
    p.add_argument("--max-clips", type=int, default=None, help="plafond de clips (limite le coût en ligne)")
    p.add_argument("--langue-auto", action="store_true",
                   help="ignore la langue du manifeste (détection automatique), utile pour le kingwana")
    p.add_argument("--yes", action="store_true", help="confirme l'envoi des clips à un service en ligne")
    a = p.parse_args(argv)

    lignes = lire_manifeste(a.manifeste)[: a.max_clips]
    dossier = a.manifeste.parent
    refs = {l["fichier"]: l["reference"] for l in lignes}
    en_ligne = [m for m in a.moteurs if m in ("scribe", "openai")]
    if en_ligne and not a.yes:
        minutes = audio_minutes([dossier / l["fichier"] for l in lignes])
        print(f"{len(lignes)} clips, {minutes:.1f} min d'audio seraient envoyés à : {', '.join(en_ligne)}.\n"
              "Vérifiez les tarifs, puis relancez avec --yes.", file=sys.stderr)
        return 2

    a.sortie.parent.mkdir(parents=True, exist_ok=True)
    with open(a.sortie, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, CHAMPS)
        w.writeheader()
        for nom in a.moteurs:
            moteur = moteurs.creer(nom, refs)
            for l in lignes:
                langue = None if a.langue_auto else (l["langue"] or None)
                r = moteur.transcrire(dossier / l["fichier"], langue)
                es, n = metriques.erreurs(l["reference"], r.texte)
                est, _ = metriques.erreurs(l["reference"], r.texte, strict=True)
                w.writerow(dict(moteur=moteur.nom, clip=l["fichier"], langue_demandee=langue or "auto",
                                categorie=l["categorie"], reference=l["reference"], texte=r.texte,
                                erreurs_souple=es, mots=n, erreurs_stricte=est,
                                duree_s=f"{r.duree_s:.2f}", memoire_mo=f"{r.memoire_mo:.0f}", erreur=r.erreur))
                f.flush()
                print(f"{moteur.nom:24} {l['fichier']:24} WER={es / n if n else 0:5.0%} {r.duree_s:6.1f}s {r.erreur}")
    print(f"Résultats : {a.sortie}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
