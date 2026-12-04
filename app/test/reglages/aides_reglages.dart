import 'package:dictasub/reglages/coffre_cle.dart';
import 'package:dictasub/reglages/compteur_depense.dart';
import 'package:dictasub/reglages/depot_preferences.dart';
import 'package:dictasub/reglages/service_reglages.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Clé factice : aucune vraie clé d'API dans le dépôt.
const cleFactice = 'cle-factice-ZZ9-test';

/// Compteur contrôlable par les tests.
class CompteurFactice implements CompteurDepense {
  CompteurFactice(this.valeur, {this.unite = '€'});
  double? valeur;
  @override
  final String unite;

  @override
  Future<double> depenseCourante() async {
    final v = valeur;
    if (v == null) throw StateError('mesure impossible');
    return v;
  }
}

/// Coffre qui échoue, pour vérifier qu'aucune valeur ne fuit dans l'erreur.
class CoffreEnPanne implements CoffreCle {
  @override
  Future<String?> lire() async => null;
  @override
  Future<void> ecrire(String cle) async => throw StateError('panne avec $cle');
  @override
  Future<void> effacer() async => throw StateError('panne');
}

/// Magasin de préférences en mémoire, isolé pour chaque test.
SharedPreferencesAsync nouveauMagasin() {
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();
  return SharedPreferencesAsync();
}

({
  ServiceReglages service,
  CoffreCleMemoire coffre,
  SharedPreferencesAsync magasin,
})
creerService({CompteurDepense? compteur, SharedPreferencesAsync? magasin}) {
  final m = magasin ?? nouveauMagasin();
  final coffre = CoffreCleMemoire();
  return (
    service: ServiceReglages(
      depot: DepotPreferencesLocal(m),
      coffre: coffre,
      compteur: compteur,
    ),
    coffre: coffre,
    magasin: m,
  );
}
