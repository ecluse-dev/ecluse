/// P2-1598 : « L Ma Me J V S D » en tête d'un planning n'est pas « Maître » suivi
/// d'initiales. Textes inventés.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;
  const tabulations = 'L\tMa\tMe\tJ\tV\tS\tD';

  test('les lettres de jours d\'un en-tête restent lisibles', () async {
    for (final entete in [
      tabulations,
      tabulations.replaceAll('\t', ' '),
      tabulations.replaceAll('\t', '  '),
      tabulations.replaceAll('\t', '\u00A0'),
    ]) {
      expect(await masque(entete), entete);
    }
    const tableau = 'Nom\tPrénom\t$tabulations\n'
        'Vordu\tEmma\tCA\tCA\tCA\tCA\tCA\tCA\tCA';
    final sortie = (await masque(tableau)).split('\n');
    expect(sortie.first, tableau.split('\n').first);
    expect(sortie.last, isNot(contains('Vordu')));
    expect(sortie.last, isNot(contains('Emma')));
  });

  test('une initiale devant un patronyme reste masquée', () async {
    for (final (t, nom) in [
      ('Me J. Vordu', 'Vordu'),
      ('Vu par Me J. Vordu le matin', 'Vordu'),
      ('Me J V S Quelbat', 'Quelbat'),
      ('L Ma Me J V S Dupont', 'Dupont'),
      ('L Ma Me J V S D. Vordu', 'Vordu'),
    ]) {
      expect(await masque(t), isNot(contains(nom)), reason: t);
    }
  });
}
