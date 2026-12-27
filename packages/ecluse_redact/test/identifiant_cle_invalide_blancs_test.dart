import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1379 : derrière son libellé, un identifiant à clé fausse reste masqué
/// quand ses groupes sont séparés par des blancs insécables ou doublés, ou par
/// un trait d'union insécable (export de traitement de texte, recopie).
/// Numéros fabriqués, à clé volontairement fausse.
void main() {
  const separateurs = {
    'insécable U+00A0': '\u00A0',
    'fine insécable U+202F': '\u202F',
    'espace doublée': '  ',
    'trait d’union insécable U+2011': '\u2011',
  };
  String blocs(String n, List<int> tailles, String sep) {
    var i = 0;
    return [for (final t in tailles) n.substring(i, i += t)].join(sep);
  }

  // Clés fausses : « 10000000000 » (Luhn), « 100000000 » (Luhn),
  // « 180017500100100 » (mod 97).
  const cas = {
    'RPPS ': ('10000000000', [1, 2, 2, 2, 2, 2]),
    'RPPS : ': ('10000000000', [3, 3, 3, 2]),
    'N° RPPS : ': ('10000000000', [5, 5, 1]),
    'ADELI/RPPS : ': ('10000000000', [4, 4, 3]),
    'ADELI : ': ('100000000', [3, 3, 3]),
    'NIR : ': ('180017500100100', [1, 2, 2, 2, 3, 3, 2]),
  };

  for (final sep in separateurs.entries) {
    for (final c in cas.entries) {
      test('${c.key.trim()} à clé fausse, ${sep.key}', () async {
        final numero = blocs(c.value.$1, c.value.$2, sep.value);
        final texte = 'Fiche.\n${c.key}$numero\nSuite.';
        final r = await Ecluse.redact(texte);
        expect(r.maskedText.replaceAll(RegExp(r'\[[A-Z]+_\d+\]'), ''),
            isNot(matches(RegExp('[0-9]'))));
        expect(r.maskedText, endsWith('\nSuite.'));
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  }

  test('un libellé suivi d’un nombre trop court reste lisible', () async {
    for (final t in [
      'RPPS\u00A0: 10\u00A0000',
      'RPPS  2026  15',
      'RPPS : 100\u00A0000\u00A0000\u00A00001',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t);
    }
  });
}
