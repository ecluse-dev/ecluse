/// P2-1217 : le cache des communes découpées gardait, après l'appel, les
/// départements des adresses du document. Textes inventés.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/adresse_detector.dart';
import 'package:test/test.dart';

const _texte = 'Courrier à envoyer :\n12 rue des Lilas\n25000 Besançon\n'
    'puis 3 chemin du Moulin, 39100 Dole.';

void main() {
  test('rien n’est retenu après une lecture du détecteur', () {
    expect(const AdresseDetector().detect(_texte), isNotEmpty);
    expect(AdresseDetector.retientDuTextePourTest, isFalse);
  });

  test('rien n’est retenu après redact', () async {
    final r = await Ecluse.redact(_texte);
    expect(r.maskedText, isNot(contains('Besançon')));
    expect(AdresseDetector.retientDuTextePourTest, isFalse);
  });
}
