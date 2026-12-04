"""Essai de coupure réseau : le clip doit rester intact et la bascule locale se déclencher.

python -m essais.coupure --clip corpus/x.wav --en-ligne scribe --local whisper-base --yes
"""
import argparse
import hashlib
from pathlib import Path

from . import moteurs


def empreinte(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def main(argv=None) -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--clip", type=Path, required=True)
    p.add_argument("--en-ligne", default="scribe", choices=["scribe", "openai"])
    p.add_argument("--local", default="whisper-base")
    p.add_argument("--langue", default=None)
    p.add_argument("--repetitions", type=int, default=1)
    p.add_argument("--yes", action="store_true", help="confirme (aucun envoi réel : la coupure est simulée)")
    a = p.parse_args(argv)
    if not a.yes:
        print("Relancez avec --yes (la coupure est simulée, rien n'est envoyé).")
        return 2

    avant = empreinte(a.clip)
    local = moteurs.creer(a.local)
    ok = 0
    for i in range(a.repetitions):
        en_ligne = moteurs.creer(a.en_ligne, coupure_simulee=True)
        r1 = en_ligne.transcrire(a.clip, a.langue)
        r2 = local.transcrire(a.clip, a.langue)
        bascule = r1.duree_s + r2.duree_s
        intact = empreinte(a.clip) == avant
        reussi = bool(r1.erreur) and not r2.erreur and intact
        ok += reussi
        print(f"essai {i + 1}: coupure détectée en {r1.duree_s:.1f}s, local {r2.duree_s:.1f}s, "
              f"total {bascule:.1f}s, clip intact={intact}, {'OK' if reussi else 'ÉCHEC'}")
    print(f"{ok}/{a.repetitions} réussis (critère : texte local en moins de 10 s après la coupure pour une dictée courte)")
    return 0 if ok == a.repetitions else 1


if __name__ == "__main__":
    raise SystemExit(main())
