"""Calcul du taux d'erreur par mot (WER) avec deux niveaux de normalisation."""
import re
import unicodedata

_APOS = str.maketrans({"’": "'", "‘": "'", "`": "'"})


def _mots(texte: str) -> list[str]:
    return texte.split()


def normaliser_souple(texte: str) -> str:
    """Casse, ponctuation et accents ignorés : mesure la reconnaissance des mots."""
    t = unicodedata.normalize("NFKC", texte).translate(_APOS).casefold()
    t = unicodedata.normalize("NFD", t)
    t = "".join(c for c in t if unicodedata.category(c) != "Mn")
    t = re.sub(r"[^\w\s']", " ", t)
    t = t.replace("'", " ")
    return re.sub(r"\s+", " ", t).strip()


def normaliser_strict(texte: str) -> str:
    """Casse ignorée seulement : accents et ponctuation comptent (qualité d'écriture)."""
    t = unicodedata.normalize("NFKC", texte).translate(_APOS).casefold()
    return re.sub(r"\s+", " ", t).strip()


def distance(ref: list[str], hyp: list[str]) -> int:
    """Distance de Levenshtein sur les mots."""
    prev = list(range(len(hyp) + 1))
    for i, r in enumerate(ref, 1):
        cur = [i]
        for j, h in enumerate(hyp, 1):
            cur.append(min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (r != h)))
        prev = cur
    return prev[-1]


def erreurs(reference: str, hypothese: str, strict: bool = False) -> tuple[int, int]:
    """Renvoie (nombre d'erreurs, nombre de mots de référence)."""
    norm = normaliser_strict if strict else normaliser_souple
    ref, hyp = _mots(norm(reference)), _mots(norm(hypothese))
    return distance(ref, hyp), len(ref)


def wer(reference: str, hypothese: str, strict: bool = False) -> float:
    e, n = erreurs(reference, hypothese, strict)
    return e / n if n else (0.0 if not _mots(hypothese) else 1.0)
