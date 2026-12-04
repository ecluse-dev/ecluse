// P2-372 : `Ecluse.redact` levait une `RangeError` quand un type de voie
// ouvrait le texte (`_debutDepuisCodePostal`, `lastIndexOf` appelé avec -1).
// Règle 4 : jamais d'échec non motivé. Textes synthétiques.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  const textes = <String>[
    'Ch. 829 508 521 899 50960 noté.', // texte de la sonde (#664)
    'Rue   70000   rue 0', // premier texte du balayage, graine 42
    'Rue 70000 Vesoul',
    'Chemin 12',
    'rue',
    'Ch.',
    'Place 80120 Rue du Moulin',
  ];

  for (final t in textes) {
    test('aucune exception : « ${t.replaceAll('\n', '\\n')} »', () async {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNotNull);
    });
  }

  test('un type de voie en tête n\'empêche pas de masquer l\'adresse après',
      () async {
    final r = await Ecluse.redact('Rue 12 rue des Lilas 70000 Vesoul');
    expect(r.maskedText, isNot(contains('Lilas')));
  });
}
