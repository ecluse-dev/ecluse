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

  // Note du pilote (décision 378) : sous un libellé de téléphone, une cellule
  // « jj/mm » ou horaire peut être un morceau du numéro.
  group('derrière un libellé de téléphone, rien n\'est retiré', () {
    for (final texte in [
      'Portable : 06/12\t05/04\t08h',
      'Téléphone\t06/12\t05/04\t08h',
      'TÉL\u00A0: 06/12\t05/04\t08h00',
      'Lundi\tTéléphone\n\t06/12\t05/04\t08h',
      'Mobiles\n06/12\t05/04\t08h',
      'GSM 06/12\t05/04\t08h',
      'Port. 06/12\t05/04\t08h',
      'Joignable au\u202F06/12\t05/04\t08h',
      'Contact\t06/12\t05/04\t08h',
    ]) {
      test(texte, () async {
        final masque = await envoye(texte);
        expect(masque, contains('[TELEPHONE_1]'));
        expect(masque, isNot(contains('06/12')));
        expect(masque, isNot(contains('05/04')));
      });
    }

    test('un mot qui contient « tel » ou « port » n\'est pas un libellé',
        () async {
      const texte = 'Hôtel Support Portail\t01/04\t02/04\t03/04\t04/04\t05/04';
      expect(
          await envoye(texte), contains('01/04\t02/04\t03/04\t04/04\t05/04'));
    });
  });
}
