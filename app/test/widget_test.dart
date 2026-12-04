import 'package:dictasub/essai_lecteur/page_essai_lecteur.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formaterDuree affiche heures, minutes et secondes', () {
    expect(formaterDuree(Duration.zero), '00:00:00');
    expect(formaterDuree(const Duration(hours: 1, minutes: 5, seconds: 9)), '01:05:09');
    expect(formaterDuree(const Duration(hours: 12, minutes: 59, seconds: 59)), '12:59:59');
  });
}
