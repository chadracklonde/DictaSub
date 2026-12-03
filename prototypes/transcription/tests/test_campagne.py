import csv
import subprocess

from essais import campagne, rapport


def test_chaine_complete_avec_moteur_factice(tmp_path):
    clip = tmp_path / "a.wav"
    subprocess.run(["ffmpeg", "-loglevel", "error", "-f", "lavfi", "-i", "sine=d=1", str(clip)], check=True)
    man = tmp_path / "manifeste.csv"
    man.write_text("fichier,langue,categorie,reference\na.wav,fr,test,un deux trois quatre\n", encoding="utf-8")
    sortie = tmp_path / "res.csv"
    assert campagne.main(["--manifeste", str(man), "--moteurs", "factice", "--sortie", str(sortie)]) == 0
    ligne = list(csv.DictReader(open(sortie, encoding="utf-8")))[0]
    assert (ligne["erreurs_souple"], ligne["mots"]) == ("1", "4")
    assert rapport.main(["--entree", str(sortie), "--sortie", str(tmp_path / "r.md")]) == 0
    assert "factice" in (tmp_path / "r.md").read_text(encoding="utf-8")


def test_envoi_en_ligne_demande_confirmation(tmp_path):
    clip = tmp_path / "a.wav"
    subprocess.run(["ffmpeg", "-loglevel", "error", "-f", "lavfi", "-i", "sine=d=1", str(clip)], check=True)
    man = tmp_path / "manifeste.csv"
    man.write_text("fichier,langue,categorie,reference\na.wav,fr,test,un\n", encoding="utf-8")
    assert campagne.main(["--manifeste", str(man), "--moteurs", "scribe", "--sortie", str(tmp_path / "x.csv")]) == 2
