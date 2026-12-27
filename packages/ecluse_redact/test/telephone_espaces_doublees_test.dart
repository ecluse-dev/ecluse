import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1337 : « au 03  81  22  33  44 » (blancs doublés, tabulations, export
/// PDF) partait en clair. Numéros inventés.
void main() {
  const blancs = {
    'deux espaces': '  ',
    'trois espaces': '   ',
    'tabulation': '\t',
    'deux tabulations': '\t\t',
    'insécable et espace': '\u00A0 ',
    'deux fines insécables': '\u202F\u202F',
    'fine et espace': '\u2009 ',
  };
  const formes = [
    ['03', '81', '22', '33', '44'],
    ['0612', '345', '678'],
    ['+33', '3', '81', '22', '33', '44'],
    ['(0)', '6', '39', '98', '41', '27'],
  ];
  const detecteur = TelephoneDetector();

  for (final entree in blancs.entries) {
    test('numéro entier masqué et restauré : ${entree.key}', () async {
      for (final groupes in formes) {
        final numero = groupes[0] == '(0)'
            ? '+33 (0)${entree.value}${groupes.skip(1).join(entree.value)}'
            : groupes.join(entree.value);
        final texte = 'Appeler au $numero ce soir.';
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, 'Appeler au [TELEPHONE_1] ce soir.');
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
    });
  }

  test('mélange d’un, deux et trois blancs : positions exactes', () {
    const texte = 'Joindre  le  03 81  22 33   44, merci.';
    final lus = detecteur.detect(texte);
    expect(lus.single.value, '03 81  22 33   44');
    expect(lus.single.start, texte.indexOf('03'));
    expect(lus.single.end, texte.indexOf(','));
  });

  test('un saut de ligne n’est pas un blanc doublé', () {
    expect(detecteur.detect('Lits 03  81\n\nLot 22  33  44'), isEmpty);
  });

  test('longs numéros : rien de plus qu’avec une espace', () {
    for (final texte in [
      'Référence 1203  8122  3344  5566',
      'Lot 903  81  22  33  44',
      'Montant 03  81  22  33  449',
    ]) {
      expect(detecteur.detect(texte), isEmpty, reason: texte);
    }
  });
}
