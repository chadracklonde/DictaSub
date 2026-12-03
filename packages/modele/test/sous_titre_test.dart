import 'package:modele/modele.dart';
import 'package:test/test.dart';

void main() {
  test('corriger le texte ne change pas les temps', () {
    const s = SousTitre(id: 'a', debutMs: 1000, finMs: 3000, texte: 'x');
    final t = s.avecTexte('y');
    expect((t.debutMs, t.finMs, t.texte), (1000, 3000, 'y'));
  });
}
