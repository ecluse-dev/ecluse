/// P2-1504 : une valeur qui porte un guillemet casse une réponse JSON ; le
/// rapport le dit, sans valeur. Données inventées.
library;

import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

(String, List<JetonNonRestaure>) _restaure(String reponse, String valeur) =>
    Ecluse.restoreAvecRapport(
        reponse, TableDeCorrespondance.depuis({'[NOM_1]': valeur}));

void main() {
  for (final (cas, valeur) in [
    ('guillemet', 'Résidence "Les Zavrils"'),
    ('barre oblique inverse', r'Zavril\Quorvaux'),
    ('saut de ligne', 'Zavril\nQuorvaux'),
  ]) {
    test('$cas : signalé, texte inchangé, aucune valeur', () {
      const reponse = '{"qui": "[NOM_1]"}';
      final (texte, rapport) = _restaure(reponse, valeur);
      expect(texte, '{"qui": "$valeur"}');
      expect(rapport, [JetonNonRestaure.reponseJsonInvalide]);
      expect(rapport.join(), isNot(contains('Zavril')));
    });
  }

  test('200 réponses saines : aucun signalement', () {
    final hasard = Random(1504);
    const formes = [
      '{"qui": "[NOM_1]", "n": 3}',
      '["[NOM_1]", "ok"]',
      'Voici [NOM_1] : "rien".',
      '{"qui": [NOM_1]}',
      '[NOM_1] est venu.',
    ];
    for (var i = 0; i < 200; i++) {
      final (_, rapport) = _restaure(
          formes[i % formes.length], 'Zavril ${hasard.nextInt(1000)} d’Ormont');
      expect(rapport, isEmpty, reason: '$i');
    }
  });

  test('un JSON déjà invalide avant n’est pas signalé', () {
    expect(_restaure('{"qui": "[NOM_1]",', 'a"b').$2, isEmpty);
  });
}
