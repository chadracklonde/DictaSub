import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Stockage de la clé d'accès en ligne. Seule implémentation de production :
/// le stockage sécurisé de l'appareil (Keystore Android, Trousseau macOS,
/// Windows Credential Locker). Jamais de fichier, jamais de préférence.
abstract interface class CoffreCle {
  Future<String?> lire();
  Future<void> ecrire(String cle);
  Future<void> effacer();
}

/// Coffre adossé à `flutter_secure_storage`.
class CoffreCleSecurise implements CoffreCle {
  const CoffreCleSecurise([this._stockage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _stockage;
  static const _nom = 'dictasub.cle_acces_en_ligne';

  @override
  Future<String?> lire() => _stockage.read(key: _nom);

  @override
  Future<void> ecrire(String cle) => _stockage.write(key: _nom, value: cle);

  @override
  Future<void> effacer() => _stockage.delete(key: _nom);
}

/// Coffre en mémoire, pour les tests uniquement.
class CoffreCleMemoire implements CoffreCle {
  String? _valeur;

  @override
  Future<String?> lire() async => _valeur;

  @override
  Future<void> ecrire(String cle) async => _valeur = cle;

  @override
  Future<void> effacer() async => _valeur = null;
}
