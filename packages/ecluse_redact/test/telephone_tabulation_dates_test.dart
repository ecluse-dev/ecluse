import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1592 : dans un planning Word, les cellules voisines sont séparées par une
/// tabulation ; des en-têtes « jj/mm » mis bout à bout avaient la forme d'un
/// numéro de téléphone. Valeurs inventées.
void main() {
  Future<String> envoye(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  group('en-têtes et horaires rendus lisibles', () {
    for (final texte in [
      'Agent\t01/04\t02/04\t03/04\t04/04',
      '01/04\t02/04\t03/04\t04/04\t05/04',
      '05/04\t06/04\t07/04\t08/04\t09/04',
      '05/04\t\t06/04\t07/04\t08/04\t09/04',
      'Jour\t 01/04 \t02/04\t03/04\t04/04\t05/04\nRH\tRH\tRH\tN\tM1\tJ2',
    ]) {
      test(texte, () async {
        expect(await envoye(texte), texte);
      });
    }

    test('l\'heure derrière une date de naissance reste, la date non',
        () async {
      expect(
        await envoye('A12345\t04/05/1998\t21h-7h\t14h-21h'),
        'A12345\t[TELEPHONE_1]\t21h-7h\t14h-21h',
      );
    });
  });

  group('un numéro réparti en cellules reste masqué', () {
    for (final (texte, attendu) in [
      ('06\t12\t34\t56\t78', '[TELEPHONE_1]'),
      ('Téléphone\n06\t12\t34\t56\t78', 'Téléphone\n[TELEPHONE_1]'),
      ('06 12\t34 56\t78', '[TELEPHONE_1]'),
      ('06/12\t34/56\t78', '[TELEPHONE_1]'),
      ('06.12\t05.04\t08', '[TELEPHONE_1]'),
      ('0612345678\t14/04', '[TELEPHONE_1]\t14/04'),
      ('01/04\t06 39 98 41 27', null),
    ]) {
      test(texte, () async {
        final masque = await envoye(texte);
        if (attendu != null) {
          expect(masque, attendu);
        } else {
          expect(masque, isNot(contains('98 41 27')));
        }
      });
    }
  });
}
