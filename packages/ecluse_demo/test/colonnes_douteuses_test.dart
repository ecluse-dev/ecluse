/// P2-1271 : l'avertissement de colonnes douteuses arrive à la page en code
/// fermé, sans les numéros de page.
library;

import 'package:ecluse_demo/src/server.dart';
import 'package:test/test.dart';

void main() {
  test('code connu, paramètres non recopiés', () {
    expect(codesAvertissementsIngestion(['colonnes_douteuses:1,3']),
        ['colonnes_douteuses']);
  });
}
