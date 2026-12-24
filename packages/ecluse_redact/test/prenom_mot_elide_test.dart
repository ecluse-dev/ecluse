/// P2-1042 (décision 278) : un mot élidé (« s'est », « n'a ») ou « comme » n'est
/// pas un patronyme en minuscules : il n'est ni pris avec le prénom ni repris
/// ailleurs. Un nom à élision (« d'Arcy ») reste masqué. Personnes inventées.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _prenoms = [
  'Nora', 'Hugo', 'Claire', 'Paul', 'Marie', 'Jean', 'Louis', 'Emma', 'Léa', //
  'Lucas', 'Chloé', 'Jules', 'Manon', 'Arthur', 'Sophie', 'Pierre', 'Julie',
  'Nicolas', 'Camille', 'Antoine',
];

/// Mot à garder lisible, puis le reste de la phrase.
const _suites = [
  ['s’est', 'levé tôt'],
  ['s’était', 'levé tôt'],
  ['s’endort', 'tard'],
  ['n’a', 'rien dit'],
  ['n’est', 'pas venu'],
  ['l’a', 'noté'],
  ['m’a', 'appelé'],
  ['t’a', 'vu'],
  ['j’ai', 'noté'],
  ['qu’on', 'attend'],
  ['d’abord', 'refusé'],
  ['d’ailleurs', 'refusé'],
  ['comme', 'toujours'],
  ['l’aide', 'au repas'],
];

Future<String> _masque(String t) async {
  final r = await Ecluse.redact(t);
  expect(Ecluse.restore(r.maskedText, r.mapping), t);
  return r.maskedText;
}

void main() {
  test('20 prénoms, suites élidées, deux apostrophes : le mot reste', () async {
    var pris = 0;
    for (final p in _prenoms) {
      for (final [mot, reste] in _suites) {
        for (final m in {mot, mot.replaceAll('’', "'")}) {
          final sortie = await _masque('$p $m $reste. Elle $m $reste.');
          final attendu = '$m $reste';
          if (attendu.allMatches(sortie).length != 2) pris++;
          expect(sortie, isNot(contains('$p ')), reason: '$p $m');
        }
      }
    }
    expect(pris, 0);
  });

  test('en minuscules, le prénom reste masqué et le mot lisible', () async {
    for (final m in ['s’est', "n'a", 'comme', 'd’abord']) {
      final sortie = await _masque('ce soir nora $m bien.');
      expect(sortie, contains('$m bien'), reason: m);
      expect(sortie, isNot(contains('nora')), reason: m);
    }
  });

  test('civilité : le mot élidé n’est pas pris avec le prénom', () async {
    expect(await _masque('mme nora s’est levée.'), contains('s’est levée'));
  });

  test('un nom à élision reste masqué', () async {
    for (final nom in [
      'd’Arcy', 'd’arcy', 'l’Hermite', 'l’hermite', 'd’angelo', //
      'l’huillier', "n'diaye", 'n’guyen', "m'barek", 'l’ange', 'l’ami',
      "d'alembert", 'd’orsay',
    ]) {
      for (final t in ['Nora $nom vient.', 'ce soir nora $nom vient.']) {
        final avant = await _masque(t);
        expect(avant.toLowerCase(), isNot(contains(nom.substring(2))),
            reason: t);
      }
    }
  });
}
