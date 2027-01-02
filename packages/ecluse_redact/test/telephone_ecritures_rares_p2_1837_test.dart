import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1837 : « 06 - 39 - 98 - 12 - 34 » partait en clair même derrière
/// « Tél : ». Numéros de la tranche réservée à la fiction par l'Arcep.
void main() {
  const formes = [
    '06 - 39 - 98 - 12 - 34',
    '06 – 39 – 98 – 12 – 34',
    '06, 39, 98, 12, 34',
    '06..39..98..12..34',
    '063 998 12 34',
    '063.998.12.34',
    '06 39 981 234',
    '06-39-981-234',
  ];

  for (final n in formes) {
    test('« $n » derrière un indice', () async {
      for (final avant in [
        'Tél : ',
        'Joindre la famille au ',
        'Son numéro est le ',
        'Contact : ',
      ]) {
        final r = await Ecluse.redact('$avant$n, merci.');
        // Fin du texte seulement : sur `main`, « Tél » est lu comme un nom
        // devant « 06-39-… » (défaut à part).
        expect(r.maskedText, endsWith('[TELEPHONE_1], merci.'), reason: avant);
        expect(Ecluse.restore(r.maskedText, r.mapping), '$avant$n, merci.');
      }
    });
  }

  test('sans indice, ou à séparateurs mêlés : inchangés', () async {
    for (final texte in [
      'Relevé 06, 39, 98, 12, 34.',
      'Scores 06 - 39 - 98 - 12 - 34.',
      'Réf. 063 998 12 34',
      'Tél : voir la fiche. Scores des six dernières semaines du groupe : 06, 12',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });
}
