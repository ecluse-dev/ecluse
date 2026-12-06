import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Numéro après « Cédex » et « Cedex 123 », ligne vide entre le code postal et
/// la commune, « Cedex » après un arrondissement écrit, « cp commune cedex » en
/// minuscules sur une ligne (P2-410, tâches C et D de `agent/specs/P2-405.md`,
/// décisions 41, 62 et 64).
///
/// Mesure P2-405 sur `Ecluse.redact` (mise en page `cp_ligne`) : « Cédex » et
/// « Cedex 123 » laissaient leur numéro en clair (« [ADRESSE] 01 »), un
/// arrondissement écrit laissait « Cedex » (« [ADRESSE] Cedex »), une ligne
/// vide entre le code postal et la commune laissait tout en clair, et une ligne
/// « 75148 paris cedex 01 » en minuscules restait en clair sous un nom ou un
/// établissement (le texte n'étant pas entièrement en minuscules, la
/// recapitalisation ne s'applique pas).
///
/// Sens « masquer davantage » seulement ; une ligne sans « Cedex », ou dont la
/// commune n'est pas connue, est lue comme avant. Textes synthétiques.
void main() {
  const avants = [
    'BP 42',
    'CS 31234',
    'Albane Marchetti',
    'Foyer Saint-Exupéry',
    'EHPAD Les Glycines',
  ];

  // C : numéro après « Cédex » ou « Cedex 123 », même ligne que le code postal.
  const lignesC = [
    '75001 Paris Cédex 01',
    '75001 Paris Cedex 123',
    '75001 PARIS CÉDEX 12',
    '69003 Lyon Cedex 444',
    '13001 Marseille Cédex 01',
    '25000 Besançon Cedex 895',
    '25000 Besançon Cédex 2',
  ];
  // D : arrondissement écrit puis « Cedex », ligne vide, minuscules.
  const lignesD = [
    '75003 Paris 19e Cedex',
    '75003 Paris 2e Cedex',
    '69003 Lyon 3ème Cedex',
    '13007 Marseille 7e Cedex',
    '75148 paris cedex 01',
    '69332 lyon cedex 01',
    '13198 marseille cedex 06',
    '25000 besançon cedex 01',
    '75148 paris cédex 01',
  ];

  for (final avant in avants) {
    for (final ligne in [...lignesC, ...lignesD]) {
      test('$avant⏎$ligne masqué', () async {
        final entree = 'Courrier à adresser à :\n$avant\n$ligne\nMerci.';
        final r = await Ecluse.redact(entree);
        final cp = ligne.substring(0, 5);
        expect(r.maskedText, isNot(contains(cp)), reason: r.maskedText);
        expect(r.maskedText.toLowerCase(), isNot(contains('dex')),
            reason: r.maskedText);
        // Rien de la ligne ne subsiste : ni numéro, ni arrondissement.
        expect(r.maskedText, matches(RegExp(r'\n\[ADRESSE[^\]]*\]\nMerci\.$')),
            reason: r.maskedText);
        expect(Ecluse.restore(r.maskedText, r.mapping), entree);
      });
    }
  }

  // D : ligne vide entre le code postal et la commune, deux mises en page.
  const lignesVides = [
    'Paris Cedex 04',
    'Lyon CEDEX 07',
    'PARIS CEDEX 03',
    'Paris Cédex 06',
    'paris cedex 09',
    'Paris-Cedex 08',
    'Paris Cedex 320',
    'Paris 6e Cedex',
    'Besançon Cedex 01',
  ];
  final codes = {
    'Paris': '75579',
    'Lyon': '69083',
    'PARIS': '75579',
    'paris': '75579',
    'Besançon': '25000',
  };
  for (final avant in avants) {
    for (final ligne in lignesVides) {
      final cp = codes[ligne.split(RegExp(r'[ -]')).first]!;
      test('$avant⏎$cp⏎⏎$ligne masqué', () async {
        final entree = 'Courrier à adresser à :\n$avant\n$cp\n\n$ligne\nMerci.';
        final r = await Ecluse.redact(entree);
        expect(r.maskedText, isNot(contains(cp)), reason: r.maskedText);
        expect(r.maskedText.toLowerCase(), isNot(contains('dex')),
            reason: r.maskedText);
        expect(r.maskedText, endsWith('\nMerci.'), reason: r.maskedText);
        expect(Ecluse.restore(r.maskedText, r.mapping), entree);
      });
      test('$avant $cp⏎⏎$ligne masqué (code postal en fin de ligne)', () async {
        final entree = 'Courrier à adresser à :\n$avant $cp\n\n$ligne\nMerci.';
        final r = await Ecluse.redact(entree);
        expect(r.maskedText, isNot(contains(cp)), reason: r.maskedText);
        expect(r.maskedText.toLowerCase(), isNot(contains('dex')),
            reason: r.maskedText);
        expect(Ecluse.restore(r.maskedText, r.mapping), entree);
      });
    }
  }

  test('ligne vide, fin de ligne CRLF', () async {
    const entree = 'Albane Marchetti\r\n75579\r\n\r\nParis Cedex 03\r\nMerci.';
    final r = await Ecluse.redact(entree);
    expect(r.maskedText, isNot(contains('75579')), reason: r.maskedText);
    expect(r.maskedText.toLowerCase(), isNot(contains('dex')),
        reason: r.maskedText);
    expect(Ecluse.restore(r.maskedText, r.mapping), entree);
  });

  // Voisins d'un autre type (décision 41) : jamais laissés en clair.
  const voisins = {
    'Mme Inès Schmitt\n75001 Paris Cédex 01\nTél 06 12 34 56 78': [
      '06 12 34 56 78',
      'Schmitt'
    ],
    'EHPAD Les Tilleuls\n75003 Paris 19e Cedex\nMme Léa Petit': ['Petit'],
    'Hugo Roux\n75579\n\nParis Cedex 03\nhugo.roux@example.org': [
      'hugo.roux@example.org',
      'Roux'
    ],
    'Mme Durand\n75148 paris cedex 01\nTél 06 12 34 56 78': [
      'Durand',
      '06 12 34 56 78'
    ],
    'Hugo Roux hugo.roux@example.org\n69003 Lyon Cedex 444\nEHPAD Les Tilleuls':
        ['hugo.roux@example.org', 'Roux', 'Tilleuls'],
    'Mme Durand\n75003 Paris 2e Cedex\nMme Léa Petit': ['Durand', 'Petit'],
  };
  voisins.forEach((entree, valeurs) {
    test('voisins : ${entree.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(entree);
      for (final v in valeurs) {
        expect(r.maskedText, isNot(contains(v)), reason: r.maskedText);
      }
    });
  });

  // Témoins de faux positifs : inchangés.
  const intacts = {
    // Trois chiffres sur la ligne suivante : jamais absorbés par « Cedex ».
    'Courrier :\n75001 Paris Cedex\n123 dossiers en attente': ['123 dossiers'],
    'Courrier :\n75001 Paris Cédex\n444 agents': ['444 agents'],
    // Quatre chiffres après « Cedex » : un nombre, pas un numéro de distribution.
    'Courrier :\n70000 Vesoul Cedex 2026 dossiers': ['2026 dossiers'],
    // Deux paragraphes séparés par une ligne vide, dont le second commence par
    // un nom de ville.
    'Total 75579\n\nParis est une grande ville.': ['Paris est'],
    'Score 48213\n\nBesançon est loin.': ['Besançon est'],
    'Lot 25290\n\nBesançon\nMerci.': ['Besançon'],
    'Ref 12345\n\nLyon 3e jour de la semaine.': ['Lyon 3e'],
    // Un arrondissement écrit seul, sans code postal ni « Cedex ».
    'rendez-vous à Lyon le 3e jour': ['Lyon', '3e'],
    'Le courrier est parti en Cedex ce matin.': ['Cedex'],
    // Ligne en minuscules dont la commune n'est pas connue, ou sans « Cedex ».
    'Courrier :\nMme Durand\n75148 bonjour cedex 01\nMerci.': ['cedex 01'],
    'Total 75148 paris est grande.': ['paris est'],
  };
  intacts.forEach((entree, valeurs) {
    test('intact : ${entree.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(entree);
      for (final v in valeurs) {
        expect(r.maskedText, contains(v), reason: r.maskedText);
      }
    });
  });
}
