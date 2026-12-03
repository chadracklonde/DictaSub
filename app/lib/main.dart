import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

import 'essai_lecteur/page_essai_lecteur.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Initialise les bibliothèques natives de media_kit (libmpv).
  MediaKit.ensureInitialized();
  runApp(const DictaSubApp());
}

class DictaSubApp extends StatelessWidget {
  const DictaSubApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DictaSub',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const PageEssaiLecteur(),
    );
  }
}
