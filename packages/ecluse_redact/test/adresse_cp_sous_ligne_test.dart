import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Code postal et commune sous une ligne de nom, d'établissement, de BP, de
/// complément ou de date (P2-385 puis P2-386, décisions 41, 43, 47 et 48 ;
/// mesure P2-382).
///
/// Constat sur `main` (`Ecluse.redact`) : « Mme Durand⏎25290⏎Montfaucon »
/// laissait le code postal et la commune en clair (261/640 au corpus de
/// P2-382), alors qu'avec une ligne vide avant le code postal ils étaient
/// masqués. La règle ne lit que la forme des deux lignes, sans liste de
/// libellés. Textes synthétiques.
///
/// P2-386 : la règle de forme seule masquait à tort 182 témoins sur 280
/// (« 12345⏎Bon », P2-385). Elle est remplacée par la table de toutes les
/// communes, par département : la ligne qui suit un code postal seul n'est
/// masquée que si elle est exactement une commune du département de ce code.
///
/// Les familles « BP » et « date » (« BP 42⏎25000⏎Besançon ») : la vue de
/// détection recolle la fin d'une ligne qui finit par un chiffre à la ligne
/// suivante (« BP 42 25000⏎Besançon ») ; le détecteur lit aussi cette forme.
void main() {
  const lignesAvant = [
    'Hugo Roux',
    'Mme Durand',
    'EHPAD Les Tilleuls',
    'BP 42',
    'Le Bourg',
    'ZA des Prés',
    'Né le 12/03/1950',
  ];

  // La commune est connue par le référentiel embarqué (grandes communes) :
  // masquée quelle que soit la ligne d'avant.
  for (final avant in lignesAvant) {
    test('${avant.replaceAll('\n', '⏎')}⏎25000⏎Besançon : masqué', () async {
      final entree = '$avant\n25000\nBesançon';
      final r = await Ecluse.redact(entree);
      expect(r.maskedText, isNot(contains('25000')), reason: r.maskedText);
      expect(r.maskedText, isNot(contains('Besançon')), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), entree);
    });
  }

  // Voisins d'un autre type (décision 41) : jamais laissés en clair.
  const voisins = {
    'Mme Inès Schmitt\n25000\nBesançon\nTél 06 12 34 56 78': ['06 12 34 56 78'],
    'EHPAD Les Tilleuls\n25000\nBesançon\nMme Léa Petit': ['Petit'],
    'M. Hugo Roux\n12 rue des Lilas\nBP 42\n25000\nBesançon': [
      'Lilas',
      '25000'
    ],
    'Né le 12/03/1950\n25000\nBesançon\nhugo.roux@example.org': [
      'hugo.roux@example.org',
      '25000'
    ],
    'Adresse :\nHugo Roux\n25000\nBesançon\nMme Durand': ['Roux', 'Durand'],
  };
  voisins.forEach((entree, valeurs) {
    test('voisins : ${entree.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(entree);
      for (final v in valeurs) {
        expect(r.maskedText, isNot(contains(v)), reason: r.maskedText);
      }
    });
  });

  // P2-386 : communes que le référentiel des grandes communes ne contient
  // pas, lues dans la table de leur département (code postal compris).
  const petites = [
    ('25290', 'Montfaucon'),
    ('70200', 'Lure'),
    ('39100', 'Dole'),
    ('25300', 'Pontarlier'),
    ('70190', 'Rioz'),
    ('25800', 'Valdahon'),
    ('70000', 'SAINT-SAUVEUR'),
    ('70000', 'St Sauveur'),
    ('25410', 'Saint-Vit'),
    ('25110', 'Baume-les-Dames'),
    ('25220', 'LA VEZE'),
    ('25220', 'Chalezeule'),
  ];
  const lignesSousLesquelles = [
    'Hugo Roux',
    'Mme Durand',
    'EHPAD Les Tilleuls',
    'Le Bourg',
    'ZA des Prés',
  ];
  for (final (cp, commune) in petites) {
    for (final avant in lignesSousLesquelles) {
      test('table : $avant⏎$cp⏎$commune masqué', () async {
        final entree = '$avant\n$cp\n$commune';
        final r = await Ecluse.redact(entree);
        expect(r.maskedText, isNot(contains(cp)), reason: r.maskedText);
        expect(r.maskedText, isNot(contains(commune)), reason: r.maskedText);
        expect(Ecluse.restore(r.maskedText, r.mapping), entree);
      });
    }
  }

  // Une commune d'un autre département, ou un mot qui n'est pas une commune du
  // département du code, ne suffit pas : le code postal et la ligne restent
  // lisibles (budget de faux positifs, décisions 35 et 47).
  const hors = [
    'Hugo Roux\n25290\nLure',
    'Mme Durand\n70200\nMontfaucon',
    'Hugo Roux\n25290\nBon',
    'EHPAD Les Tilleuls\n70200\nMerci',
    'Réf. interne\n12345\nOui',
    'Score\n48213\nBon',
    'Quantité\n73519\nTotal',
    // Département sans table (97 sans trois chiffres connus, 00, 96, 99).
    'Hugo Roux\n99999\nMontfaucon',
    'Hugo Roux\n00000\nLure',
  ];
  for (final t in hors) {
    test('hors département : ${t.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(t);
      final lignes = r.maskedText.split('\n');
      expect(lignes.length, 3, reason: r.maskedText);
      expect(lignes[1], t.split('\n')[1], reason: r.maskedText);
      expect(lignes[2], t.split('\n')[2], reason: r.maskedText);
    });
  }

  // Voisins de la zone prolongée (décision 41) : le nom, l'établissement et
  // le téléphone qui suivent ou précèdent la commune sont masqués aussi.
  const voisinsTable = {
    'Hugo Roux\n25290\nMontfaucon\nMme Léa Petit': ['Roux', 'Petit', '25290'],
    'EHPAD Les Tilleuls\n70200\nLure\nTél 06 12 34 56 78': [
      '06 12 34 56 78',
      '70200',
      'Lure'
    ],
    'Mme Durand\n70200\nLure\nhugo.roux@example.org': [
      'Durand',
      'hugo.roux@example.org',
      'Lure'
    ],
    'M. Hugo Roux\nZA des Prés\n25800\nValdahon\nDr Inès Schmitt': [
      'Roux',
      'Schmitt',
      'Valdahon'
    ],
  };
  voisinsTable.forEach((entree, valeurs) {
    test('table, voisins : ${entree.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(entree);
      for (final v in valeurs) {
        expect(r.maskedText, isNot(contains(v)), reason: r.maskedText);
      }
    });
  });

  // Témoin : un nombre seul sur sa ligne suivi d'un mot courant, sous une
  // ligne ordinaire, reste lisible (budget de faux positifs, décision 47).
  const temoins = [
    'Score\n48213\nBon',
    'Lot\n61004\nMerci',
    'Quantité\n73519\nTotal',
    'Réf. interne\n12345\nOui',
  ];
  for (final t in temoins) {
    test('témoin : ${t.replaceAll('\n', '⏎')} intact', () async {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t, reason: r.maskedText);
    });
  }
}
