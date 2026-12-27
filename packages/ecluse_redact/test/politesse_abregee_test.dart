import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1377 : « CDLT » et les autres abréviations de politesse ne sont pas un
/// nom. Données inventées.
void main() {
  const noms = [
    'EMMANUELLE TRÉGUIER',
    'Emmanuelle Tréguier',
    'Paul Martin',
    'KARIM',
    'Mme LEFEBVRE',
  ];
  const formes = [
    '{a}, {n}.',
    '{a}, {n}',
    'Merci.\n{a},\n{n}',
    '{a}\n{n}',
    '{a} {n}',
  ];

  for (final a in ['CDLT', 'Cdlt', 'CORDLT', 'BAV', 'BCDT']) {
    test('« $a » reste lisible, le nom reste masqué', () async {
      for (final f in formes) {
        for (final n in noms) {
          final texte = f.replaceAll('{a}', a).replaceAll('{n}', n);
          final r = await Ecluse.redact(texte);
          expect(r.maskedText, contains(a), reason: f);
          expect(r.maskedText, isNot(contains(n.split(' ').last)), reason: f);
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        }
      }
    });
  }
}
