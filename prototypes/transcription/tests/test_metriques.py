from essais import metriques as m


def test_identique():
    assert m.wer("Bonjour le monde", "bonjour le monde") == 0


def test_souple_ignore_accents_et_ponctuation():
    assert m.wer("Il était là, hier.", "il etait la hier") == 0
    assert m.wer("Il était là, hier.", "il etait la hier", strict=True) > 0


def test_substitution_insertion_suppression():
    assert m.erreurs("a b c d", "a x c d") == (1, 4)
    assert m.erreurs("a b c d", "a b c d e") == (1, 4)
    assert m.erreurs("a b c d", "a b d") == (1, 4)


def test_apostrophes():
    assert m.wer("l’enfant", "l'enfant") == 0


def test_reference_vide():
    assert m.wer("", "") == 0
    assert m.wer("", "bruit") == 1
