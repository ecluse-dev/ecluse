import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// Noms synthétiques, inventés par syllabes.
Future<String> _masque(String texte) async =>
    (await Ecluse.redact(texte)).maskedText;

void main() {
  group('P2-1734 : « Appeler AS X avant midi. »', () {
    for (final titre in ['AS', 'Psy', 'psy', 'ide']) {
      test('« $titre »', () async {
        for (final suite in ['avant midi', 'après 14 h']) {
          expect(await _masque('Appeler $titre Zelgof $suite.'),
              isNot(contains('Zelgof')));
        }
      });
    }

    test('témoins derrière « AS »', () async {
      for (final mot in ['de', 'repas', 'toilette', 'matin', 'Retour']) {
        final texte = 'Appeler AS $mot avant midi.';
        expect(await _masque(texte), texte);
      }
    });
  });
}
