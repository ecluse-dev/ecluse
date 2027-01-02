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

  test('sans dose ni heure, le nombre derrière le point reste dans la date',
      () async {
    const mois = [
      'janvier', 'février', 'mars', 'avril', 'mai', 'juin', //
      'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
    ];
    for (final m in mois) {
      expect(await masque('Née le 12 $m. 58'), 'Née le [DATE_NAISSANCE_1]');
    }
    for (final (texte, attendu) in [
      ('Née le 12 MARS. 58', 'Née le [DATE_NAISSANCE_1]'),
      ('Née le 12 March. 58', 'Née le [DATE_NAISSANCE_1]'),
      ('Née le 1er mai. 45', 'Née le [DATE_NAISSANCE_1]'),
      ('Née le 12 mars. 58, à Dole', 'Née le [DATE_NAISSANCE_1], à Dole'),
      ('Née le 12 mars. 19 50', 'Née le [DATE_NAISSANCE_1] 50'),
      ('Née le 12 mars. 1895', 'Née le [DATE_NAISSANCE_1]'),
      ('Née le 12 mars. 58 H', 'Née le [DATE_NAISSANCE_1] H'),
      ('Née le 12 mars. 58 gardienne', 'Née le [DATE_NAISSANCE_1] gardienne'),
    ]) {
      expect(await masque(texte), attendu, reason: texte);
    }
  });

  test('devant une dose ou une heure, le nombre reste lisible', () async {
    for (final suite in [
      '20 mg le soir', '10 ml', '15 gouttes', '20 cp', '22 h ronde', //
      '08h30', '18 : 30', '12 heures de jeûne',
    ]) {
      expect(await masque('Né le deux mars. $suite'), contains(suite),
          reason: suite);
    }
  });

  test('devant un lieu ou un nom propre en S, l’année garde le nombre',
      () async {
    for (final ligne in [
      'TROIS REIMS', 'TROIS TOURS', 'NEUF LENS', //
      'DEUX ZELGOVAS',
    ]) {
      final nombre = ligne.split(' ').first;
      expect(await masque('NÉ LE DOUZE MARS MILLE NEUF CENT CINQUANTE\n$ligne'),
          isNot(contains(nombre)),
          reason: ligne);
    }
  });
}
