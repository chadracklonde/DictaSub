import 'package:dictasub/lecture/controleur_lecture.dart';
import 'package:dictasub/lecture/lecteur_simule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('la vitesse est transmise au lecteur, même réglée avant l\'ouverture',
      () async {
    final lecteur = LecteurSimule();
    final c = ControleurLecture(lecteur);
    await c.reglerVitesse(0.75);
    expect(c.vitesse, 0.75);
    await c.ouvrir('/video.mp4');
    expect(lecteur.vitesse, 0.75);
    await c.reglerVitesse(1.25);
    expect(lecteur.vitesse, 1.25);
    expect(() => c.reglerVitesse(0), throwsArgumentError);
    c.dispose();
  });
}
