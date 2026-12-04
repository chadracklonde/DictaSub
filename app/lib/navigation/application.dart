import 'package:material_ui/material_ui.dart';

import '../ecrans/projets/ecran_projets.dart';
import '../ecrans/reglages/ecran_reglages.dart';
import '../theme/theme_dictasub.dart';
import 'composants_navigation.dart';
import 'dependances.dart';
import 'page_projet.dart';

/// Application DictaSub : Mes projets, puis le projet ouvert (écran
/// principal, Exporter, Corriger), et les Réglages depuis la liste.
///
/// Les dépendances sont injectées : `main.dart` fournit les vraies, les
/// tests des faux.
class DictaSubApp extends StatelessWidget {
  const DictaSubApp({super.key, required this.deps});

  final DependancesApp deps;

  @override
  Widget build(BuildContext context) {
    final theme = themeDictaSub();
    return MaterialApp(
      title: 'DictaSub',
      debugShowCheckedModeBanner: false,
      // Transitions courtes, supprimées si l'appareil réduit les animations.
      theme: theme.copyWith(
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: TransitionCourte(),
            TargetPlatform.iOS: TransitionCourte(),
            TargetPlatform.windows: TransitionCourte(),
            TargetPlatform.macOS: TransitionCourte(),
            TargetPlatform.linux: TransitionCourte(),
          },
        ),
      ),
      home: _Racine(deps: deps),
    );
  }
}

class _Racine extends StatelessWidget {
  const _Racine({required this.deps});

  final DependancesApp deps;

  @override
  Widget build(BuildContext context) {
    return EcranProjets(
      depot: deps.depot,
      analyseur: deps.analyseur,
      selecteurDocument: deps.selecteurDocument,
      surOuvrirProjet: (projet) async {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => PageProjet(projet: projet, deps: deps),
          ),
        );
      },
      surReglages: () {
        Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (ctx) => EcranReglages(
              service: deps.reglages,
              onRetour: () => Navigator.of(ctx).pop(),
            ),
          ),
        );
      },
    );
  }
}
