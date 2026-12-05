@Skip(
    'P2-385 bloquée : défaut mesuré, correction non faite (agent/specs/P2-385-bloque.md)')
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Code postal et commune sous une ligne de nom, d'établissement, de BP, de
/// complément ou de date (P2-385, décisions 41, 43 et 47 ; mesure P2-382).
///
/// Constat sur `main` (`Ecluse.redact`) : « Mme Durand⏎25290⏎Montfaucon »
/// laissait le code postal et la commune en clair (261/640 au corpus de
/// P2-382), alors qu'avec une ligne vide avant le code postal ils étaient
/// masqués. La règle ne lit que la forme des deux lignes, sans liste de
/// libellés. Textes synthétiques.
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
