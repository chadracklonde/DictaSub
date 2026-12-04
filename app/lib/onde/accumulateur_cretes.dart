/// Réduction d'un flux PCM en crêtes par fenêtre. Dart pur.
library;

import 'dart:typed_data';

/// Transforme du PCM 16 bits signé petit-boutiste, mono, reçu par morceaux de
/// taille quelconque, en crêtes linéaires (0 à 32768) : une par fenêtre de
/// [fenetreMs] ms. Garde seulement la fenêtre en cours : la mémoire ne
/// dépend pas de la durée.
class AccumulateurCretes {
  AccumulateurCretes({required this.frequence, required this.fenetreMs})
      : echantillonsParFenetre = frequence * fenetreMs ~/ 1000 {
    if ((frequence * fenetreMs) % 1000 != 0 || echantillonsParFenetre <= 0) {
      throw ArgumentError(
        'La fenêtre de $fenetreMs ms ne tombe pas juste à $frequence Hz.',
      );
    }
  }

  final int frequence;
  final int fenetreMs;
  final int echantillonsParFenetre;

  int _dansFenetre = 0;
  int _crete = 0;
  int? _octetEnAttente;

  /// Nombre d'échantillons déjà reçus.
  int get echantillonsRecus => _total;
  int _total = 0;

  /// Ajoute des octets PCM ; rend les crêtes des fenêtres qui viennent de
  /// se terminer (souvent aucune ou quelques-unes).
  Uint16List ajouter(Uint8List octets) {
    var debut = 0;
    var longueur = octets.length;
    final sortie = <int>[];

    // Un échantillon coupé en deux entre deux morceaux.
    if (_octetEnAttente != null && longueur > 0) {
      final v = _versSigne(_octetEnAttente! | (octets[0] << 8));
      _octetEnAttente = null;
      _prendre(v, sortie);
      debut = 1;
    }
    final restant = longueur - debut;
    final paires = restant ~/ 2;
    for (var i = 0; i < paires; i++) {
      final p = debut + 2 * i;
      _prendre(_versSigne(octets[p] | (octets[p + 1] << 8)), sortie);
    }
    if (restant.isOdd) _octetEnAttente = octets[longueur - 1];
    return Uint16List.fromList(sortie);
  }

  /// Termine : rend la crête de la dernière fenêtre incomplète, s'il y en a
  /// une.
  Uint16List terminer() {
    if (_dansFenetre == 0) return Uint16List(0);
    final c = _crete;
    _dansFenetre = 0;
    _crete = 0;
    return Uint16List.fromList([c]);
  }

  static int _versSigne(int v) => v >= 0x8000 ? v - 0x10000 : v;

  void _prendre(int s, List<int> sortie) {
    final a = s < 0 ? -s : s;
    if (a > _crete) _crete = a;
    _total++;
    if (++_dansFenetre == echantillonsParFenetre) {
      sortie.add(_crete);
      _crete = 0;
      _dansFenetre = 0;
    }
  }
}
