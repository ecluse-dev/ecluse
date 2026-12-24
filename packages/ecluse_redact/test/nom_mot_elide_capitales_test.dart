import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1047 : en capitales, « NORA S’EST BLESSÉE. ELLE S’EST ENDORMIE. »
/// masquait « S’EST » avec le prénom, puis ailleurs dans le texte. Le mot élidé
/// reste lisible, le prénom et tout vrai nom restent masqués. Personnes
/// inventées.
const _prenoms = [
  'NORA', 'HUGO', 'CLAIRE', 'PAUL', 'MARIE', 'JEAN', 'LOUIS', 'EMMA', 'LÉA', //
  'LUCAS', 'CHLOÉ', 'JULES', 'MANON', 'ARTHUR', 'SOPHIE', 'PIERRE', 'JULIE',
  'NICOLAS', 'CAMILLE', 'ANTOINE',
];

/// Mot élidé, puis le reste de la phrase.
const _suites = [
  ['S’EST', 'BLESSÉE'],
  ['S’ÉTAIT', 'LEVÉ'],
  ['N’A', 'RIEN DIT'],
  ['N’EST', 'PAS VENU'],
  ['L’A', 'NOTÉ'],
  ['M’A', 'APPELÉ'],
  ['T’A', 'VU'],
  ['J’AI', 'NOTÉ'],
  ['QU’ON', 'ATTEND'],
  ['D’ABORD', 'REFUSÉ'],
  ['D’AILLEURS', 'REFUSÉ'],
  ['L’AIDE', 'AU REPAS'],
];

Future<String> _masque(String t) async {
  final r = await Ecluse.redact(t);
  expect(Ecluse.restore(r.maskedText, r.mapping), t);
  return r.maskedText;
}

void main() {
  test('20 prénoms × 12 suites, deux apostrophes : le mot reste', () async {
    final fautes = <String>[];
    for (final p in _prenoms) {
      for (final [mot, reste] in _suites) {
        for (final m in {mot, mot.replaceAll('’', "'")}) {
          final sortie = await _masque('$p $m $reste. ELLE $m $reste.');
          final attendu = '$m $reste';
          if (attendu.allMatches(sortie).length != 2 ||
              sortie.contains('$p ')) {
            fautes.add(sortie);
          }
        }
      }
    }
    expect(fautes, isEmpty, reason: '${fautes.length} / 480');
  });

  test('le participe repris dans la phrase suivante reste lisible', () async {
    for (final participe in [
      'ENDORMIE', 'ASSISE', 'SORTIE', 'PLAINTE', 'PARTIE', 'LEVÉE', //
    ]) {
      final t = 'NORA S’EST BLESSÉE. ELLE S’EST $participe.';
      expect(await _masque(t), contains('ELLE S’EST $participe.'));
    }
  });

  test('un nom derrière le mot élidé reste masqué', () async {
    for (final nom in ['QUORVEL', 'SOLVEIG', 'KERVADEC', 'PORTE', 'ANDRÉ']) {
      final sortie = await _masque('NORA S’EST LEVÉE. ELLE S’EST $nom.');
      expect(sortie, isNot(contains(nom)), reason: nom);
      expect(sortie, contains('S’EST LEVÉE'), reason: nom);
    }
  });

  test('un nom à élision reste masqué', () async {
    for (final nom in [
      'D’ARCY', 'L’HERMITE', 'N’DIAYE', 'M’BAREK', 'D’ANGELO', //
      'L’HUILLIER', "N'GUYEN", 'L’ANGE', 'L’AMI', 'D’ORSAY',
    ]) {
      final sortie = await _masque('NORA $nom VIENT. $nom SORT.');
      expect(sortie, isNot(contains(nom.substring(2))), reason: nom);
    }
  });
}
