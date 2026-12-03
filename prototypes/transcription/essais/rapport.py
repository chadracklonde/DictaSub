"""Produit rapport.md à partir de resultats.csv : python -m essais.rapport"""
import argparse
import csv
import statistics
from collections import defaultdict
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent


def tableau(lignes, cle, titre):
    groupes = defaultdict(list)
    for l in lignes:
        groupes[(l["moteur"], l[cle])].append(l)
    out = [f"### {titre}", "", "| Moteur | Groupe | Clips | WER souple | WER strict | Durée médiane (s) | Pic mémoire (Mo) | Erreurs |",
           "| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |"]
    for (moteur, groupe), g in sorted(groupes.items()):
        ok = [l for l in g if not l["erreur"]]
        mots = sum(int(l["mots"]) for l in ok) or 1
        souple = sum(int(l["erreurs_souple"]) for l in ok) / mots
        stricte = sum(int(l["erreurs_stricte"]) for l in ok) / mots
        med = statistics.median(float(l["duree_s"]) for l in ok) if ok else float("nan")
        mem = max((float(l["memoire_mo"]) for l in ok), default=0)
        out.append(f"| {moteur} | {groupe} | {len(g)} | {souple:.1%} | {stricte:.1%} | {med:.1f} | {mem:.0f} | {len(g) - len(ok)} |")
    return "\n".join(out)


def main(argv=None) -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--entree", type=Path, default=RACINE / "resultats" / "resultats.csv")
    p.add_argument("--sortie", type=Path, default=RACINE / "resultats" / "rapport.md")
    a = p.parse_args(argv)
    with open(a.entree, encoding="utf-8", newline="") as f:
        lignes = list(csv.DictReader(f))
    texte = "\n\n".join([
        "# Rapport des essais de transcription",
        "WER = erreurs de mots / mots de référence, calculé sur l'ensemble des clips du groupe. "
        "Souple : casse, accents et ponctuation ignorés. Strict : accents et ponctuation comptent. "
        "Les moteurs en erreur sont exclus des moyennes et comptés dans la dernière colonne.",
        tableau(lignes, "langue_demandee", "Par langue demandée"),
        tableau(lignes, "categorie", "Par catégorie"),
    ]) + "\n"
    a.sortie.write_text(texte, encoding="utf-8")
    print(f"Rapport : {a.sortie}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
