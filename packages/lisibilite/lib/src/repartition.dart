/// Comment répartir les temps du passage écouté entre les sous-titres.
enum StrategieRepartition {
  /// Chaque sous-titre reçoit une durée proportionnelle à la longueur de son
  /// texte (en graphèmes). Ne demande aucune donnée audio.
  proportionnelle,

  /// Les coupes sont placées au milieu des pauses de la voix fournies, au
  /// plus près de la position que donnerait la proportion de texte.
  /// Se replie sur la répartition proportionnelle quand les pauses ne
  /// permettent rien (aucune pause, ou passage entièrement silencieux).
  pauses,
}

/// Intervalle de silence de la voix, en millisecondes, dans la même échelle de
/// temps que les bornes du passage (temps de la vidéo). Fourni par l'appelant :
/// ce paquet n'analyse aucun audio.
class IntervalleSilence {
  const IntervalleSilence(this.debutMs, this.finMs);

  final int debutMs;
  final int finMs;

  @override
  String toString() => 'IntervalleSilence($debutMs-$finMs)';
}

/// Résultat de la répartition : `coupes` a (nombre de segments + 1) valeurs
/// strictement croissantes, de `debutMs` à `finMs` ; le segment i va de
/// `coupes[i]` à `coupes[i + 1]`.
class ResultatRepartition {
  const ResultatRepartition(this.coupes, this.strategie);

  final List<int> coupes;
  final StrategieRepartition strategie;
}

/// Calcule les coupes pour des segments dont les textes ont les [longueurs]
/// données. Exige `finMs - debutMs >= longueurs.length` (1 ms par segment).
ResultatRepartition repartirTemps({
  required List<int> longueurs,
  required int debutMs,
  required int finMs,
  required StrategieRepartition strategie,
  List<IntervalleSilence> pauses = const [],
}) {
  final n = longueurs.length;
  final duree = finMs - debutMs;
  assert(n >= 1 && (n == 1 || duree >= n));
  final total = longueurs.fold<int>(0, (a, b) => a + b);
  final cumul = <int>[];
  var c = 0;
  for (final l in longueurs) {
    c += l;
    cumul.add(c);
  }

  List<int> proportionnelle() => [
        debutMs,
        for (var k = 0; k < n - 1; k++)
          debutMs + (duree * cumul[k] + total ~/ 2) ~/ total,
        finMs,
      ];

  if (n == 1) {
    // Un seul segment : rien à répartir.
    return ResultatRepartition([debutMs, finMs], strategie);
  }

  if (strategie == StrategieRepartition.proportionnelle) {
    return ResultatRepartition(
        _rendreStrict(proportionnelle(), debutMs, finMs),
        StrategieRepartition.proportionnelle);
  }

  final silences = _normaliser(pauses, debutMs, finMs);
  // Parole = complément des silences dans le passage.
  final parole = <List<int>>[];
  var curseur = debutMs;
  for (final s in silences) {
    if (s.debutMs > curseur) parole.add([curseur, s.debutMs]);
    curseur = s.finMs;
  }
  if (curseur < finMs) parole.add([curseur, finMs]);
  final dureeParole = parole.fold<int>(0, (a, p) => a + p[1] - p[0]);
  if (silences.isEmpty || dureeParole == 0) {
    return ResultatRepartition(
        _rendreStrict(proportionnelle(), debutMs, finMs),
        StrategieRepartition.proportionnelle);
  }

  // Silences intérieurs (candidats à une coupe) et temps de parole écoulé
  // avant chacun.
  final candidats = <IntervalleSilence>[];
  final positions = <int>[];
  var ecoule = 0;
  var iParole = 0;
  for (final s in silences) {
    while (iParole < parole.length && parole[iParole][1] <= s.debutMs) {
      ecoule += parole[iParole][1] - parole[iParole][0];
      iParole++;
    }
    if (s.debutMs > debutMs && s.finMs < finMs) {
      candidats.add(s);
      positions.add(ecoule);
    }
  }

  // Temps réel où l'horloge de parole atteint [s] (parcours monotone).
  var ip = 0;
  var avant = 0; // parole écoulée avant parole[ip]
  int tempsReel(int s) {
    while (ip < parole.length - 1 && avant + parole[ip][1] - parole[ip][0] < s) {
      avant += parole[ip][1] - parole[ip][0];
      ip++;
    }
    final reste = (s - avant).clamp(0, parole[ip][1] - parole[ip][0]);
    return parole[ip][0] + reste;
  }

  final tolerance = dureeParole / n / 2;
  final coupes = <int>[debutMs];
  var p = 0; // premier candidat encore utilisable
  for (var k = 0; k < n - 1; k++) {
    final s = (dureeParole * cumul[k] + total ~/ 2) ~/ total;
    while (p + 1 < candidats.length &&
        (positions[p + 1] - s).abs() <= (positions[p] - s).abs()) {
      p++;
    }
    if (p < candidats.length && (positions[p] - s).abs() <= tolerance) {
      final sil = candidats[p];
      coupes.add(sil.debutMs + (sil.finMs - sil.debutMs) ~/ 2);
      p++;
    } else {
      coupes.add(tempsReel(s));
    }
  }
  coupes.add(finMs);
  return ResultatRepartition(
      _rendreStrict(coupes, debutMs, finMs), StrategieRepartition.pauses);
}

/// Silences ramenés aux bornes, triés, sans chevauchement ni intervalle vide.
List<IntervalleSilence> _normaliser(
    List<IntervalleSilence> pauses, int debutMs, int finMs) {
  final clipees = <IntervalleSilence>[];
  for (final p in pauses) {
    final d = p.debutMs < debutMs ? debutMs : p.debutMs;
    final f = p.finMs > finMs ? finMs : p.finMs;
    if (f > d) clipees.add(IntervalleSilence(d, f));
  }
  clipees.sort((a, b) => a.debutMs.compareTo(b.debutMs));
  final fusion = <IntervalleSilence>[];
  for (final s in clipees) {
    if (fusion.isNotEmpty && s.debutMs <= fusion.last.finMs) {
      final d = fusion.removeLast();
      fusion.add(IntervalleSilence(
          d.debutMs, s.finMs > d.finMs ? s.finMs : d.finMs));
    } else {
      fusion.add(s);
    }
  }
  return fusion;
}

/// Force des coupes strictement croissantes entre les bornes fixes
/// (au moins 1 ms par segment). Suppose `fin - debut >= segments`.
List<int> _rendreStrict(List<int> coupes, int debutMs, int finMs) {
  final n = coupes.length - 1;
  final r = List<int>.of(coupes);
  r[0] = debutMs;
  r[n] = finMs;
  for (var k = 1; k < n; k++) {
    if (r[k] < r[k - 1] + 1) r[k] = r[k - 1] + 1;
  }
  for (var k = n - 1; k >= 1; k--) {
    if (r[k] > r[k + 1] - 1) r[k] = r[k + 1] - 1;
  }
  return r;
}
