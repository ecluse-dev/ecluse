import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// Noms synthétiques, inventés par syllabes.
Future<String> _masque(String texte) async =>
    (await Ecluse.redact(texte)).maskedText;

void main() {
  group('P2-1732 : en-tête de courriel à un seul mot', () {
    for (final cle in ['De', 'À', 'A', 'Cc', 'Cci']) {
      test('« $cle : » devant « Objet : »', () async {
        expect(await _masque('$cle : Zelgof\nObjet : planning'),
            isNot(contains('Zelgof')));
      });
    }

    test('« Date : » plus bas, fonction entre parenthèses, CRLF', () async {
      expect(
          await _masque('De : Zelgof (cadre de santé)\r\nÀ : Tulvec\r\n'
              'Date : 12/03'),
          allOf(isNot(contains('Zelgof')), isNot(contains('Tulvec'))));
    });

    test('témoins', () async {
      for (final mot in [
        'Accueil',
        'Direction',
        'Cuisine',
        'Directrice',
        'Blanchisserie',
        'Besançon',
        'Tous',
        'EHPAD',
        'Lundi',
        'Confidentiel',
      ]) {
        expect(
            await _masque('À : $mot\nObjet : suite'), startsWith('À : $mot'));
      }
    });

    test('sans en-tête complet, rien', () async {
      for (final texte in [
        'De : Zelgof\nBonjour.',
        'De : Zelgof\n\nObjet : suite',
      ]) {
        expect(await _masque(texte), startsWith('De : Zelgof'), reason: texte);
      }
    });
  });
}
