import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1849 : le point admis derrière « sept. » l'était aussi derrière un mois
/// écrit en entier, et le nombre de la phrase suivante passait pour l'année.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  test('derrière un mois entier, la dose qui suit reste lisible', () async {
    for (final (texte, suite) in [
      ('Né le deux mars. 20 mg le soir', '20 mg le soir'),
      ('Née le 12 septembre. 50 mg', '50 mg'),
      ('Née le trois mai.\n22 h ronde.', '22 h ronde.'),
    ]) {
      expect(await masque(texte), contains(suite));
    }
  });

  test('derrière un mois abrégé, l’année à deux chiffres reste masquée',
      () async {
    for (final texte in ['né le douze sept. 50', 'né le 12 janv. 33']) {
      expect(await masque(texte), 'né le [DATE_NAISSANCE_1]');
    }
  });

  test('une année entière derrière le point reste masquée', () async {
    for (final texte in [
      'né le 12 mars. 1933',
      'né le douze mars. mille neuf cent trente',
      'né le douze mars. deux mille douze',
    ]) {
      expect(await masque(texte), 'né le [DATE_NAISSANCE_1]');
    }
  });

  test('ligne en capitales derrière une année complète : lisible', () async {
    for (final annee in [
      'MILLE NEUF CENT TRENTE',
      'MILLE NEUF CENT CINQUANTE',
      'MILLE NEUF CENT QUATRE-VINGT',
      'DEUX MILLE',
    ]) {
      final texte = 'NÉ LE DOUZE MARS $annee\nTROIS ENFANTS.';
      expect(await masque(texte), 'NÉ LE [DATE_NAISSANCE_1]\nTROIS ENFANTS.');
    }
  });

  test('une année coupée en fin de ligne reste masquée en entier', () async {
    for (final texte in [
      'NÉ LE DOUZE MARS MILLE NEUF CENT CINQUANTE\nTROIS.',
      'NÉ LE DOUZE MARS MILLE NEUF CENT\nTRENTE',
      'NÉ LE DOUZE MARS MILLE NEUF CENT CINQUANTE\nTROIS À BESANÇON',
      'NÉ LE DOUZE MARS MILLE NEUF CENT CINQUANTE\nTROIS DANS LE DOUBS',
    ]) {
      expect(await masque(texte),
          allOf(isNot(contains('TROIS')), isNot(contains('TRENTE'))));
    }
  });
}
