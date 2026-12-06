import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// « Commune Cedex » sous un code postal qui ferme la ligne d'avant
/// (`cp_fin` : « Mme Durand 75830⏎Paris Cedex 09 ») et variantes d'écriture de
/// « Cedex » (P2-409, tâches A et B de `agent/specs/P2-405.md`, décisions 41,
/// 62 et 64).
///
/// Mesure P2-405 sur `Ecluse.redact` : 603/675 documents de la mise en page
/// `cp_fin` gardaient une partie de l'adresse en clair. Deux causes :
///
/// - A : le code postal en fin de ligne n'était lu que derrière un chiffre
///   (« BP 42 75001 »), pas derrière un nom ou un établissement ;
/// - B : « Cédex », les minuscules, « Paris-Cedex », « Cedex 123 » et
///   l'arrondissement écrit (« Paris 6e Cedex ») n'étaient pas reconnus comme
///   « commune + Cedex ».
///
/// Sens « masquer davantage » seulement ; derrière un mot, seule une ligne
/// « commune connue + Cedex » est lue (un code postal suivi d'une commune
/// ordinaire reste lisible comme avant). Textes synthétiques.
void main() {
  const avants = [
    'Albane Marchetti',
    'Mme Maëlle Lebrun',
    'Foyer Saint-Exupéry',
    'EHPAD Les Glycines',
    'BP 42',
    'CS 31234',
    'TSA 60012',
  ];
  const lignes = [
    'Paris Cedex 09',
    'Paris Cedex',
    'PARIS CEDEX 09',
    'Paris Cédex 06',
    'paris cedex 09',
    'Paris-Cedex 08',
    'PARIS-CEDEX 08',
    'Paris Cedex 320',
    'Paris 6e Cedex',
    'Paris 19e Cedex',
    'Lyon 3ème Cedex',
    'Marseille 7e Cedex',
    'Besançon Cedex 01',
    'Besançon Cédex 02',
    'besançon cedex 01',
    'Toulouse-Cedex 07',
  ];

  for (final avant in avants) {
    for (final ligne in lignes) {
      test('$avant 75830⏎$ligne masqué', () async {
        final entree = 'Courrier à adresser à :\n$avant 75830\n$ligne\nMerci.';
        final r = await Ecluse.redact(entree);
        expect(r.maskedText, isNot(contains('75830')), reason: r.maskedText);
        expect(r.maskedText.toLowerCase(), isNot(contains('cedex')),
            reason: r.maskedText);
        expect(r.maskedText.toLowerCase(), isNot(contains('cédex')),
            reason: r.maskedText);
        expect(r.maskedText, endsWith('\nMerci.'), reason: r.maskedText);
        expect(Ecluse.restore(r.maskedText, r.mapping), entree);
      });
    }
  }

  test('fin de ligne CRLF', () async {
    const entree = 'Albane Marchetti 75830\r\nParis Cédex 06\r\nMerci.';
    final r = await Ecluse.redact(entree);
    expect(r.maskedText, isNot(contains('75830')), reason: r.maskedText);
    expect(r.maskedText.toLowerCase(), isNot(contains('dex')),
        reason: r.maskedText);
    expect(Ecluse.restore(r.maskedText, r.mapping), entree);
  });

  // Voisins d'un autre type (décision 41) : jamais laissés en clair.
  const voisins = {
    'Mme Inès Schmitt 75830\nParis Cedex 09\nTél 06 12 34 56 78': [
      '06 12 34 56 78',
      'Schmitt'
    ],
    'EHPAD Les Tilleuls 75830\nParis-Cedex 08\nMme Léa Petit': ['Petit'],
    'Hugo Roux 75830\nParis Cédex 06\nhugo.roux@example.org': [
      'hugo.roux@example.org',
      'Roux'
    ],
    'Hugo Roux hugo.roux@example.org 75830\nParis 6e Cedex\nEHPAD Les Tilleuls':
        ['hugo.roux@example.org', 'Roux', 'Tilleuls'],
    'Mme Durand 75830\nparis cedex 09\n\n25000\nBesançon': ['Durand', '25000'],
  };
  voisins.forEach((entree, valeurs) {
    test('voisins : ${entree.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(entree);
      expect(r.maskedText, isNot(contains('75830')), reason: r.maskedText);
      for (final v in valeurs) {
        expect(r.maskedText, isNot(contains(v)), reason: r.maskedText);
      }
    });
  });

  // Témoins de faux positifs : inchangés.
  const intacts = {
    // « Cedex » dans un texte sans code postal ; « Paris » seul ; une phrase.
    'Le courrier est parti en Cedex ce matin.': ['Cedex'],
    'Paris est une grande ville.': ['Paris'],
    'rendez-vous à Lyon le 3e jour': ['Lyon', '3e'],
    'Mme Durand a écrit à Paris Cedex 09 hier.': ['Cedex'],
    // Derrière un mot, une ligne qui n'est pas « commune connue + Cedex » ne
    // fait pas lire un code postal : rien ne change.
    'Quantité 73519\nTotal Cedex 3': ['73519', 'Total Cedex 3'],
    'Score 48213\nBon': ['48213', 'Bon'],
    'Lot 25290\nBesançon': ['25290'],
    'Commande 12345\nMerci Cedex': ['12345', 'Merci Cedex'],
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
