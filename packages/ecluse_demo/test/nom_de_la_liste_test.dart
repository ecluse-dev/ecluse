import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:test/test.dart';

/// P2-1875 : la liste porte un seul nom partout où il se lit, celui de la page.
void main() {
  test('documents, page et refus disent « Personnes du service »', () {
    for (final chemin in [
      '../../LIMITES.md',
      'QUESTIONS-RGPD.md',
      'SCENARIO-10-MIN.md',
      'web/index.html',
    ]) {
      final texte = File(chemin).readAsStringSync();
      expect(texte, isNot(contains('« Personnes connues »')), reason: chemin);
      expect(texte, isNot(contains('liste de personnes connues')),
          reason: chemin);
      expect(texte, contains('Personnes du service'), reason: chemin);
    }
    expect(messagePersonnesTropLongues, contains('personnes du service'));
  });
}
