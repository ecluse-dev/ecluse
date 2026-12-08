import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Fins de ligne autour d'un code postal seul sur sa ligne (P2-453, mesure
/// P2-435).
///
/// Constat sur `main` : `"\r75001\nParis"` levait `RangeError` dans
/// `adresse_detector.dart` (`codeUnitAt(cp - 2)`). Le motif du code postal
/// sur sa ligne s'ouvre en début de ligne (`^` multiligne, qui vaut aussi
/// après `\r`, U+2028 et U+2029), mais seul `\n` était reconnu comme fin de
/// la ligne d'avant : le code postal était pris pour la fin d'une ligne
/// recollée, et le caractère « deux avant » lu hors du texte. Dans la démo,
/// l'exception remontait jusqu'au serveur. Textes synthétiques.
void main() {
  const separateurs = {
    r'\r': '\r',
    r'\n': '\n',
    r'\r\n': '\r\n',
    'U+2028': ' ',
    'U+2029': ' ',
    'U+0085': '\u0085',
    r'\f': '\f',
    r'\v': '\v',
  };
  const gabarits = [
    '{s}75001\nParis',
    '{s}75001{s}Paris',
    '75001{s}Paris',
    '{s}{s}75001\nMme Durand',
    'Courrier :{s}75001\nParis',
    'x {s}75001\nParis',
    '{s}75001 PARIS CEDEX 01',
    '12 rue des Lilas{s}75001{s}Paris{s}',
  ];
  separateurs.forEach((nom, s) {
    for (final g in gabarits) {
      final texte = g.replaceAll('{s}', s);
      test('$nom dans « ${g.replaceAll('\n', r'\n')} » : aucune exception',
          () async {
        final r = await Ecluse.redact(texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  // Un code postal en tête de ligne après `\r` (fin de ligne d'un ancien
  // Mac) est lu comme après `\n` : la ville qui suit est masquée.
  for (final s in ['\n', '\r', ' ', ' ']) {
    final texte = 'Courrier :${s}75001\nParis';
    test(
        '${s.codeUnitAt(0).toRadixString(16)} avant « 75001⏎Paris » : '
        'masqué comme après \\n', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('75001')));
      expect(r.maskedText, isNot(contains('Paris')));
    });
  }
}
