import 'dart:io';
import 'dart:typed_data';

/// Format audio des clips : PCM 16 bits, mono, 16 kHz (adapté à la
/// transcription et léger : environ 1,9 Mo par minute).
const int frequenceClip = 16000;
const int canauxClip = 1;
const int octetsParEchantillon = 2;
const int tailleEnTeteWav = 44;

/// Construit l'en-tête WAV canonique de 44 octets.
Uint8List enTeteWav({
  required int octetsDonnees,
  int frequence = frequenceClip,
  int canaux = canauxClip,
}) {
  final enTete = ByteData(tailleEnTeteWav);
  void texte(int decalage, String s) {
    for (var i = 0; i < s.length; i++) {
      enTete.setUint8(decalage + i, s.codeUnitAt(i));
    }
  }

  final octetsParSeconde = frequence * canaux * octetsParEchantillon;
  texte(0, 'RIFF');
  enTete.setUint32(4, 36 + octetsDonnees, Endian.little);
  texte(8, 'WAVE');
  texte(12, 'fmt ');
  enTete.setUint32(16, 16, Endian.little);
  enTete.setUint16(20, 1, Endian.little); // PCM
  enTete.setUint16(22, canaux, Endian.little);
  enTete.setUint32(24, frequence, Endian.little);
  enTete.setUint32(28, octetsParSeconde, Endian.little);
  enTete.setUint16(32, canaux * octetsParEchantillon, Endian.little);
  enTete.setUint16(34, 16, Endian.little);
  texte(36, 'data');
  enTete.setUint32(40, octetsDonnees, Endian.little);
  return enTete.buffer.asUint8List();
}

/// Contenu d'un WAV lu en mémoire (clips courts : quelques secondes à
/// quelques minutes ; jamais la vidéo).
class AudioWav {
  const AudioWav({required this.echantillons, required this.frequence});

  final Int16List echantillons;
  final int frequence;

  Duration get duree => dureeDepuisEchantillons(echantillons.length, frequence);
}

Duration dureeDepuisEchantillons(int nombre, [int frequence = frequenceClip]) =>
    Duration(microseconds: nombre * 1000000 ~/ frequence);

/// Lit un WAV PCM 16 bits mono. Lève [FormatException] si le fichier n'est
/// pas dans ce format. Tolère un en-tête dont la taille est fausse (fichier
/// interrompu) : la taille réelle du fichier fait foi.
AudioWav decoderWav(Uint8List octets) {
  if (octets.length < tailleEnTeteWav) {
    throw const FormatException('Fichier WAV trop court.');
  }
  final vue = ByteData.sublistView(octets);
  String texte(int d) => String.fromCharCodes(octets.sublist(d, d + 4));
  if (texte(0) != 'RIFF' || texte(8) != 'WAVE') {
    throw const FormatException("Ce fichier n'est pas un WAV.");
  }
  var position = 12;
  int? frequence;
  while (position + 8 <= octets.length) {
    final id = texte(position);
    final taille = vue.getUint32(position + 4, Endian.little);
    final corps = position + 8;
    if (id == 'fmt ') {
      final format = vue.getUint16(corps, Endian.little);
      final canaux = vue.getUint16(corps + 2, Endian.little);
      frequence = vue.getUint32(corps + 4, Endian.little);
      final bits = vue.getUint16(corps + 14, Endian.little);
      if (format != 1 || canaux != 1 || bits != 16) {
        throw const FormatException('WAV attendu : PCM 16 bits mono.');
      }
    } else if (id == 'data') {
      if (frequence == null) {
        throw const FormatException('Bloc fmt absent.');
      }
      var fin = corps + taille;
      if (fin > octets.length || taille == 0) fin = octets.length;
      var longueur = fin - corps;
      longueur -= longueur % 2;
      final copie = Uint8List.fromList(octets.sublist(corps, corps + longueur));
      return AudioWav(
        echantillons: copie.buffer.asInt16List(),
        frequence: frequence,
      );
    }
    position = corps + taille + (taille % 2);
  }
  throw const FormatException('Bloc data absent.');
}

Future<AudioWav> lireWav(File fichier) async =>
    decoderWav(await fichier.readAsBytes());

/// Encode des échantillons en fichier WAV complet.
Uint8List encoderWav(Int16List echantillons, {int frequence = frequenceClip}) {
  final donnees = echantillons.buffer.asUint8List(
    echantillons.offsetInBytes,
    echantillons.length * octetsParEchantillon,
  );
  final sortie = BytesBuilder(copy: false)
    ..add(enTeteWav(octetsDonnees: donnees.length, frequence: frequence))
    ..add(donnees);
  return sortie.toBytes();
}

/// Écrit un WAV au fil de l'eau : l'audio arrive sur le disque bloc par bloc
/// et l'en-tête est remis à jour régulièrement, de sorte qu'un fichier
/// interrompu reste lisible jusqu'à la dernière mise à jour (et réparable
/// grâce à [reparerWav] jusqu'au dernier octet écrit).
class EcrivainWav {
  EcrivainWav._(this._fichier, this._intervalleEnTete);

  final RandomAccessFile _fichier;
  final int _intervalleEnTete;
  int _octetsDonnees = 0;
  int _depuisEnTete = 0;
  int? _octetEnAttente;
  bool _ferme = false;

  /// Nombre d'octets audio écrits.
  int get octetsEcrits => _octetsDonnees;

  /// Durée audio déjà écrite sur le disque.
  Duration get duree =>
      dureeDepuisEchantillons(_octetsDonnees ~/ octetsParEchantillon);

  static Future<EcrivainWav> ouvrir(
    File fichier, {
    int intervalleEnTete = frequenceClip * octetsParEchantillon,
  }) async {
    final f = await fichier.open(mode: FileMode.write);
    await f.writeFrom(enTeteWav(octetsDonnees: 0));
    await f.flush();
    return EcrivainWav._(f, intervalleEnTete);
  }

  /// Ajoute des octets PCM. Un octet isolé en fin de bloc est gardé pour le
  /// bloc suivant, afin de ne jamais couper un échantillon en deux.
  Future<void> ecrire(Uint8List bloc) async {
    if (_ferme || bloc.isEmpty) return;
    var donnees = bloc;
    if (_octetEnAttente != null) {
      donnees = Uint8List(bloc.length + 1)
        ..[0] = _octetEnAttente!
        ..setRange(1, bloc.length + 1, bloc);
      _octetEnAttente = null;
    }
    if (donnees.length.isOdd) {
      _octetEnAttente = donnees.last;
      donnees = Uint8List.sublistView(donnees, 0, donnees.length - 1);
    }
    if (donnees.isEmpty) return;
    await _fichier.writeFrom(donnees);
    _octetsDonnees += donnees.length;
    _depuisEnTete += donnees.length;
    if (_depuisEnTete >= _intervalleEnTete) {
      await _majEnTete();
    }
  }

  Future<void> _majEnTete() async {
    final fin = await _fichier.position();
    await _fichier.setPosition(0);
    await _fichier.writeFrom(enTeteWav(octetsDonnees: _octetsDonnees));
    await _fichier.setPosition(fin);
    await _fichier.flush();
    _depuisEnTete = 0;
  }

  /// Écrit l'en-tête définitif, force l'écriture sur disque et ferme.
  Future<void> terminer() async {
    if (_ferme) return;
    _ferme = true;
    await _majEnTete();
    await _fichier.close();
  }

  /// Ferme sans toucher à l'en-tête (le fichier reste récupérable).
  Future<void> abandonner() async {
    if (_ferme) return;
    _ferme = true;
    await _fichier.close();
  }
}

/// Répare l'en-tête d'un WAV interrompu en se fiant à la taille du fichier.
/// Retourne la durée récupérée, ou null si le fichier ne contient aucun audio.
Future<Duration?> reparerWav(File fichier) async {
  final longueur = await fichier.length();
  if (longueur <= tailleEnTeteWav) return null;
  var octets = longueur - tailleEnTeteWav;
  octets -= octets % octetsParEchantillon;
  if (octets <= 0) return null;
  final f = await fichier.open(mode: FileMode.append);
  try {
    await f.truncate(tailleEnTeteWav + octets);
    await f.setPosition(0);
    await f.writeFrom(enTeteWav(octetsDonnees: octets));
    await f.flush();
  } finally {
    await f.close();
  }
  return dureeDepuisEchantillons(octets ~/ octetsParEchantillon);
}
