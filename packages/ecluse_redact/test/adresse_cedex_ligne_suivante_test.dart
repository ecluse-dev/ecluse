import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// « Cedex » sur la ligne de la commune, sous un code postal (P2-396,
/// décision 57). Chemin mesuré : `Ecluse.redact`.
///
/// Constat sur `main` : « BP 42 75001⏎Paris Cedex » laissait le code postal,
/// la commune et « Cedex » en clair (30 cas sur 30 au rejeu de l'agent B sur
/// #702). La règle de la commune seule sur sa ligne (« 75001⏎Paris ») ne
/// lisait que la ligne entière : « Paris Cedex » n'était plus une commune du
/// référentiel. Textes synthétiques.
void main() {
  const lignesAvant = [
    'BP 42',
    'Hugo Roux',
    'Mme Durand',
    'EHPAD Les Tilleuls',
    'Hôpital Saint-Louis',
  ];
  const communes = [
    ('75001', 'Paris Cedex'),
    ('75008', 'PARIS CEDEX 08'),
    ('69003', 'Lyon Cedex 03'),
    ('13001', 'Marseille CEDEX'),
    ('33000', 'Bordeaux cedex 1'),
    ('31000', 'Toulouse Cedex 9'),
  ];

  for (final avant in lignesAvant) {
    for (final (cp, ligne) in communes) {
      // Deux mises en page : le code postal seul sur sa ligne, ou en fin de
      // la ligne d'avant, ce que la vue de détection ne recolle qu'après un
      // chiffre (« BP 42 75001⏎Paris Cedex »). « Hugo Roux 75001⏎Paris » reste
      // en clair sur `main` avec ou sans « Cedex » : autre défaut, hors fiche.
      for (final sep in avant == 'BP 42' ? ['\n', ' '] : ['\n']) {
        final entree = '$avant$sep$cp\n$ligne';
        test('${entree.replaceAll('\n', '⏎')} : masqué', () async {
          final r = await Ecluse.redact(entree);
          final commune = ligne.split(' ').first;
          expect(r.maskedText, isNot(contains(cp)), reason: r.maskedText);
          expect(r.maskedText, isNot(contains(commune)), reason: r.maskedText);
          expect(r.maskedText.toLowerCase(), isNot(contains('cedex')),
              reason: r.maskedText);
          expect(Ecluse.restore(r.maskedText, r.mapping), entree);
        });
      }
    }
  }

  // Voisins d'un autre type (décision 41) : jamais laissés en clair.
  const voisins = {
    'Mme Inès Schmitt\n75001\nParis Cedex\nTél 06 12 34 56 78': [
      '06 12 34 56 78',
      '75001',
    ],
    'EHPAD Les Tilleuls\n69003\nLyon Cedex 03\nMme Léa Petit': ['Petit'],
    'BP 42 75001\nParis Cedex\nhugo.roux@example.org': [
      'hugo.roux@example.org',
      'Paris',
    ],
    'Adresse :\nHugo Roux\n13001\nMarseille CEDEX\nMme Durand': [
      'Roux',
      'Durand',
      'Marseille',
    ],
    'Mme Durand\nBP 42 75001\nParis Cedex\nM. Hugo Roux': ['Durand', 'Roux'],
  };
  voisins.forEach((entree, valeurs) {
    test('voisins : ${entree.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(entree);
      for (final v in valeurs) {
        expect(r.maskedText, isNot(contains(v)), reason: r.maskedText);
      }
    });
  });

  // Témoins de faux positifs : sans code postal au-dessus, ou sans commune sur
  // la ligne, rien ne change.
  const intacts = [
    'Paris est belle au printemps.',
    'Il habite à Paris Cedex.',
    'Réf. interne\n12345\nCedex',
    'Score\n48213\nBon cedex',
    'Quantité\n73519\nTotal Cedex 3',
  ];
  for (final t in intacts) {
    test('témoin : ${t.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t);
    });
  }
}
