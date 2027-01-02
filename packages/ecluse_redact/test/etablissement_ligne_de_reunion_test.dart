// P2-1864 : « Réunion », « Séance », « Synthèse » ou « Tenue » en tête de la
// ligne suivante étaient pris dans le nom de l'établissement.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<String> _masque(String texte) async {
  final r = await Ecluse.redact(texte);
  expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  return r.maskedText;
}

void main() {
  const titre = 'Établissement : ESAT Les Ateliers du Sillon';

  test('la ligne suivante reste entière', () async {
    const suites = [
      'Réunion du 5 février',
      'Réunion de lundi',
      'Séance de mars',
      'Synthèse du 12/03',
      'Tenue du 3',
      'Réunion\u00A0du 5 février',
      'Réunion',
      'Réunion\n\nOrdre du jour',
      'Réunion\n',
    ];
    for (final suite in suites) {
      expect(await _masque('$titre\n$suite'),
          'Établissement : [ETABLISSEMENT_1]\n$suite',
          reason: suite);
    }
    expect(await _masque('$titre\r\nRéunion du 5 février'),
        'Établissement : [ETABLISSEMENT_1]\r\nRéunion du 5 février');
  });

  test('un nom coupé sur deux lignes reste masqué en entier', () async {
    const coupes = [
      'ESAT Les Ateliers\ndu Sillon',
      'ESAT Les Ateliers du\nSillon',
      'ESAT Les Ateliers\nDurand',
      'ESAT\nRéunion du Sillon',
      'Foyer Les Amis\nRéunion Zorvor',
      'Foyer Saint\nTenue-Zorvor',
    ];
    for (final nom in coupes) {
      expect(
          await _masque('Accueil à l’$nom.'), 'Accueil à l’[ETABLISSEMENT_1].',
          reason: nom);
    }
  });

  // Sonde de #2574 : hors des formes ci-dessus, rien ne change.
  test('un nom derrière le titre reste masqué', () async {
    const noms = [
      'Zelgof', 'Kervella', 'ZELGOF', 'Le Gall', 'Morvaux', 'N\'Diaye', //
      'Petit', 'De La Roche', 'Saint-Martin', 'Juillet', 'Mars',
    ];
    for (final titre in const ['Réunion', 'Séance', 'Synthèse', 'Tenue']) {
      for (final liaison in const [' de ', ' du ', ' des ', ' de\n', '\n']) {
        for (final nom in noms) {
          // « De » en tête de ligne ouvre une phrase : déjà lisible avant.
          if (liaison == '\n' && nom == 'De La Roche') continue;
          final masque = await _masque(
              'Établissement : EHPAD Les Tilleuls\n$titre$liaison$nom');
          expect(masque, isNot(contains(nom)), reason: '$titre$liaison$nom');
        }
      }
    }
    expect(await _masque('ESAT Les Ateliers\nSynthèse d’Anaïs'),
        isNot(contains('Anaïs')));
    expect(await _masque('Foyer Les Amis\nTenue du Sillon'),
        isNot(contains('Sillon')));
  });

  test('un jour ou un mois en capitales ne détache pas la ligne', () async {
    for (final suite in const [
      'RÉUNION DE LUNDI KERVELLA ZORVOR',
      'SÉANCE DU JEUDI ZORVOR',
      'Réunion du MARDI Zorvor',
      'Réunion de JUIN Petit',
      'Séance de JUIN',
      'Séance de Juin',
      'Réunion de lundi KERVELLA ZORVOR',
    ]) {
      final masque = await _masque('Foyer Les Amis\n$suite');
      for (final nom in const [
        'ZORVOR',
        'Zorvor',
        'Petit',
        'JUIN',
        'Juin',
        'KERVELLA'
      ]) {
        if (suite.contains(nom)) {
          expect(masque, isNot(contains(nom)), reason: suite);
        }
      }
    }
  });
}
