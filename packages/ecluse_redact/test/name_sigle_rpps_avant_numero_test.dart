import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1381 : « RPPS » devant un numéro à tirets ou à points n'est pas un nom.
/// Noms et numéros inventés.
void main() {
  for (final sep in ['-', '.']) {
    for (final libelle in ['RPPS : ', 'RPPS: ', 'N° RPPS : ', 'Rpps : ']) {
      test('« $libelle », groupes séparés par « $sep »', () async {
        final t = '$libelle${['1', '00', '00', '00', '00', '02'].join(sep)}';
        final r = await Ecluse.redact(t);
        expect(r.maskedText, startsWith(libelle));
        expect(r.maskedText, isNot(contains('00${sep}00')));
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
      });
    }

    test('un patronyme devant le même numéro reste masqué (« $sep »)',
        () async {
      for (final nom in [
        'Zorvan', 'ZORVAN', 'Zorvan RPPS', 'Adeli', //
        'Ben RPPS', 'Al RPPS', 'Da RPPS',
      ]) {
        final t = '$nom : ${['1', '00', '00'].join(sep)}';
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains(nom.split(' ').first)));
      }
    });
  }
}
