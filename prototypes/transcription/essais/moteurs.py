"""Moteurs de transcription : une interface commune, aucune clé dans le code.

Les clés viennent des variables d'environnement ELEVENLABS_API_KEY et OPENAI_API_KEY.
"""
import os
import resource
import time
from dataclasses import dataclass
from pathlib import Path


@dataclass
class Resultat:
    texte: str
    duree_s: float          # temps de traitement
    erreur: str = ""
    memoire_mo: float = 0.0  # pic de mémoire du processus (Whisper local)


# Langue du manifeste -> code attendu par chaque moteur (None = détection automatique)
_ISO3 = {"fr": "fra", "en": "eng", "sw": "swa"}


class Moteur:
    nom = "?"
    en_ligne = False

    def transcrire(self, clip: Path, langue: str | None) -> Resultat:
        t0 = time.perf_counter()
        try:
            texte = self._appel(clip, langue)
            return Resultat(texte, time.perf_counter() - t0, memoire_mo=_pic_memoire_mo())
        except Exception as exc:  # une erreur de moteur ne doit jamais arrêter la campagne
            return Resultat("", time.perf_counter() - t0, erreur=f"{type(exc).__name__}: {exc}")

    def _appel(self, clip: Path, langue: str | None) -> str:
        raise NotImplementedError


def _pic_memoire_mo() -> float:
    # ru_maxrss est en Ko sous Linux (pic du processus entier, pas du seul moteur)
    return resource.getrusage(resource.RUSAGE_SELF).ru_maxrss / 1024


class Whisper(Moteur):
    """Whisper local via faster-whisper (mêmes modèles que whisper.cpp)."""

    def __init__(self, taille: str):
        from faster_whisper import WhisperModel
        self.nom = f"whisper-{taille}"
        self._modele = WhisperModel(taille, device="cpu", compute_type="int8")

    def _appel(self, clip, langue):
        segments, _ = self._modele.transcribe(str(clip), language=langue, beam_size=5)
        return " ".join(s.text.strip() for s in segments).strip()


class _EnLigne(Moteur):
    en_ligne = True

    def __init__(self, coupure_simulee: bool = False):
        # Coupure simulée : tout le trafic est dirigé vers un port fermé.
        self._proxies = (
            {"http": "http://127.0.0.1:9", "https": "http://127.0.0.1:9"} if coupure_simulee else None
        )

    @staticmethod
    def _cle(nom_var: str) -> str:
        cle = os.environ.get(nom_var)
        if not cle:
            raise RuntimeError(f"variable d'environnement {nom_var} absente")
        return cle


class Scribe(_EnLigne):
    nom = "scribe"

    def _appel(self, clip, langue):
        import requests
        modele = os.environ.get("ELEVENLABS_STT_MODEL", "scribe_v3")  # identifiant confirmé dans la documentation ElevenLabs
        data = {"model_id": modele}
        if langue:
            data["language_code"] = _ISO3[langue]
        with open(clip, "rb") as f:
            r = requests.post(
                "https://api.elevenlabs.io/v1/speech-to-text",
                headers={"xi-api-key": self._cle("ELEVENLABS_API_KEY")},
                data=data, files={"file": f}, timeout=60, proxies=self._proxies,
            )
        r.raise_for_status()
        return r.json().get("text", "")


class OpenAI(_EnLigne):
    nom = "openai"

    def _appel(self, clip, langue):
        import requests
        modele = os.environ.get("OPENAI_STT_MODEL", "gpt-4o-transcribe")  # à confirmer
        data = {"model": modele}
        if langue:
            data["language"] = langue  # ISO 639-1 : fr, en, sw
        with open(clip, "rb") as f:
            r = requests.post(
                "https://api.openai.com/v1/audio/transcriptions",
                headers={"Authorization": f"Bearer {self._cle('OPENAI_API_KEY')}"},
                data=data, files={"file": f}, timeout=60, proxies=self._proxies,
            )
        r.raise_for_status()
        return r.json().get("text", "")


class Factice(Moteur):
    """Moteur de répétition : renvoie la référence avec un mot supprimé. Valide la chaîne, ne mesure rien."""
    nom = "factice"

    def __init__(self, references: dict[str, str]):
        self._refs = references

    def _appel(self, clip, langue):
        mots = self._refs.get(clip.name, "").split()
        return " ".join(mots[:-1])


def creer(nom: str, references: dict[str, str] | None = None, coupure_simulee: bool = False) -> Moteur:
    if nom == "scribe":
        return Scribe(coupure_simulee)
    if nom == "openai":
        return OpenAI(coupure_simulee)
    if nom == "factice":
        return Factice(references or {})
    if nom.startswith("whisper-"):
        return Whisper(nom.split("-", 1)[1])
    raise ValueError(f"moteur inconnu : {nom}")
