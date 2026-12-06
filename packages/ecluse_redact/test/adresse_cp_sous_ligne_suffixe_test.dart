import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Code postal seul sur sa ligne, puis une commune du département suivie d'un
/// suffixe d'adresse : « Montfaucon (25) », « Montfaucon, France »,
/// « Montfaucon FRANCE », « Montfaucon 25 » (P2-407, décisions 41 et 63).
///
/// Écart établi avec la mesure P2-382 : les formes « Mme Durand⏎25290⏎Montfaucon »
/// et « Hospitalisé à la Clinique Les Acacias⏎25290⏎Montfaucon » sont déjà
/// masquées sur `main` (0/640 en clair au corpus de P2-382 depuis P2-386) ; ce
/// qui restait en clair, c'est la même ligne avec un suffixe que la table des
/// communes ne connaît pas (la ligne n'était plus « exactement » une commune).
/// Le suffixe n'est admis que si ce qui le précède est une commune du
/// département du code postal, et un numéro de département seulement s'il est
/// celui du code postal. Sens « masquer davantage » seulement. Textes
/// synthétiques.
void main() {
  const avants = [
    'Mme Durand',
    'Hospitalisé à la Clinique Les Acacias',
    'Hugo Roux',
    'EHPAD Les Tilleuls',
  ];
  const lignes = [
    'Montfaucon (25)',
    'Montfaucon, France',
    'Montfaucon FRANCE',
    'Montfaucon - France',
    'Montfaucon 25',
    'MONTFAUCON (25)',
  ];

  // Témoin de la mesure : les formes d'origine de la fiche, sans suffixe.
  for (final avant in avants) {
    test('forme de la fiche : $avant⏎25290⏎Montfaucon masqué', () async {
      final entree = '$avant\n25290\nMontfaucon';
      final r = await Ecluse.redact(entree);
      expect(r.maskedText, isNot(contains('25290')), reason: r.maskedText);
      expect(r.maskedText, isNot(contains('Montfaucon')), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), entree);
    });
  }

  for (final avant in avants) {
    for (final ligne in lignes) {
      test('$avant⏎25290⏎$ligne masqué', () async {
        final entree = '$avant\n25290\n$ligne\nMerci.';
        final r = await Ecluse.redact(entree);
        expect(r.maskedText, isNot(contains('25290')), reason: r.maskedText);
        expect(r.maskedText.toLowerCase(), isNot(contains('montfaucon')),
            reason: r.maskedText);
        expect(r.maskedText, isNot(contains('France')), reason: r.maskedText);
        expect(r.maskedText, endsWith('\nMerci.'), reason: r.maskedText);
        expect(Ecluse.restore(r.maskedText, r.mapping), entree);
      });
    }
  }

  test('fin de ligne CRLF', () async {
    const entree = 'Mme Durand\r\n25290\r\nMontfaucon, France\r\nMerci.';
    final r = await Ecluse.redact(entree);
    expect(r.maskedText, isNot(contains('25290')), reason: r.maskedText);
    expect(r.maskedText, isNot(contains('Montfaucon')), reason: r.maskedText);
    expect(Ecluse.restore(r.maskedText, r.mapping), entree);
  });

  // Voisins d'un autre type (décision 41) : jamais laissés en clair.
  const voisins = {
    'Mme Inès Schmitt\n25290\nMontfaucon, France\nTél 06 12 34 56 78': [
      '06 12 34 56 78',
      'Schmitt'
    ],
    'EHPAD Les Tilleuls\n25290\nMontfaucon (25)\nMme Léa Petit': ['Petit'],
    'Hugo Roux\n25290\nMontfaucon FRANCE\nhugo.roux@example.org': [
      'hugo.roux@example.org',
      'Roux'
    ],
    'Hugo Roux\nhugo.roux@example.org\n25290\nMontfaucon 25': [
      'hugo.roux@example.org',
      'Roux'
    ],
  };
  voisins.forEach((entree, valeurs) {
    test('voisins : ${entree.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(entree);
      expect(r.maskedText, isNot(contains('25290')), reason: r.maskedText);
      for (final v in valeurs) {
        expect(r.maskedText, isNot(contains(v)), reason: r.maskedText);
      }
    });
  });

  // Témoins de faux positifs : ce qui n'est pas une commune du département du
  // code postal, avec ou sans suffixe, reste lisible (budget de P2-386).
  const intacts = [
    'Score\n48213\nBon France',
    'Quantité\n73519\nTotal, France',
    'Réf. interne\n12345\nOui (25)',
    'Hugo Roux\n25290\nLure France',
    'Hugo Roux\n25290\nMontfaucon 70',
    'Hugo Roux\n25290\nMontfaucon 2025',
    'Score\n25290\nBon 25',
  ];
  for (final t in intacts) {
    test('intact : ${t.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(t);
      final ligneCp = t.split('\n')[1];
      final ligne = t.split('\n')[2];
      expect(r.maskedText, contains(ligneCp), reason: r.maskedText);
      expect(r.maskedText, contains(ligne), reason: r.maskedText);
    });
  }
}
