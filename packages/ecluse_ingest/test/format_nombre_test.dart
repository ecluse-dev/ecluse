import 'package:ecluse_ingest/src/format_nombre.dart';
import 'package:test/test.dart';

/// P2-810 : un nombre de tableur rendu comme la cellule l'affiche.
String _rendu(String? code, String brut, {bool date1904 = false}) {
  final r = FormatNombre(code).rendre(brut, date1904: date1904);
  return '${r.texte}${r.cache ? ' [cache]' : ''}'
      '${r.nonApplique ? ' [brut]' : ''}${r.arrondi ? ' [arrondi]' : ''}';
}

void main() {
  void cas(String groupe, List<(String?, String, String)> liste) {
    test(groupe, () {
      for (final (code, brut, attendu) in liste) {
        expect(_rendu(code, brut), attendu, reason: '$code sur $brut');
      }
    });
  }

  cas('format général : jamais de notation E pour un entier', [
    ('General', '42', '42'),
    ('General', '-42', '-42'),
    ('General', '1.85057812345678E+14', '185057812345678'),
    ('General', '185057812345678', '185057812345678'),
    ('General', '72.400000000000006', '72,4'),
    ('General', '0.30000000000000004', '0,3'),
    ('General', '1E-3', '0,001'),
    ('General', '.5', '0,5'),
    ('General', '5.', '5'),
    ('General', '-0', '0'),
    ('@', '612345678', '612345678'),
    ('General', '1234567890123456', '1234567890123456 [arrondi]'),
    ('General', '1.23456789012346E+15', '1234567890123460 [arrondi]'),
  ]);

  cas('formats faits de 0, # et de séparateurs', [
    ('0000000000', '612345678', '0612345678'),
    ('000000000', '10000024', '010000024'),
    ('0#" "##" "##" "##" "##', '612345678', '06 12 34 56 78'),
    (r'0#\ ##\ ##\ ##\ ##', '612345678', '06 12 34 56 78'),
    ('00"."00"."00"."00"."00', '612345678', '06.12.34.56.78'),
    ('"+33 "0" "00" "00" "00" "00', '612345678', '+33 6 12 34 56 78'),
    ('0', '72.5', '73'),
    ('0', '1234', '1234'),
    ('0.00', '72.4', '72,40'),
    ('0.0#', '72.4', '72,4'),
    ('#,##0', '1234567', '1\u00A0234\u00A0567'),
    ('#,##0.00', '-1234.5', '-1\u00A0234,50'),
    ('0', '-0.4', '0'),
    (r'_-* #,##0.00\ _€_-', '1234.5', '1\u00A0234,50'),
    ('#,##0 ;(#,##0)', '-5', '(5)'),
    ('[Red]0', '7', '7'),
    ('0;-0;"-"', '0', '-'),
  ]);

  cas('valeur cachée par le format', [
    (';;;', '5', ' [cache]'),
    ('0;;', '-5', ' [cache]'),
    ('0;-0;;@', '0', ' [cache]'),
    ('#', '0', ' [cache]'),
  ]);

  cas('format non appliqué : la valeur, signalée', [
    ('0%', '0.155', '0,155 [brut]'),
    ('0" kg"', '72', '72 [brut]'),
    ('#,##0.00 €', '12', '12 [brut]'),
    (r'[$€-40C]0', '12', '12 [brut]'),
    ('[<100]0;0.0', '12', '12 [brut]'),
    ('0.00E+00', '1234', '1234 [brut]'),
    ('# ?/?', '0.5', '0,5 [brut]'),
    ('0,', '12000', '12000 [brut]'),
    (null, '12', '12 [brut]'),
    ('0' * 256, '12', '12 [brut]'),
    ('"jamais fermé', '12', '12 [brut]'),
  ]);

  cas('dates : toujours jj/mm/aaaa', [
    ('dd/mm/yyyy', '18334', '12/03/1950'),
    ('mm-dd-yy', '18334', '12/03/1950'),
    ('mmm-yy', '18334', '12/03/1950'),
    (r'[$-40C]d\ mmmm\ yyyy;@', '18334', '12/03/1950'),
    ('dd/mm/yyyy h:mm', '18334.354166666668', '12/03/1950 08:30'),
    ('h:mm', '0.35416666666666669', '08:30'),
    ('h:mm:ss', '0.35416666666666669', '08:30:00'),
    ('[h]:mm', '1.5451388888888888', '37:05'),
    ('dd/mm/yyyy', '1', '01/01/1900'),
    ('dd/mm/yyyy', '59', '28/02/1900'),
    ('dd/mm/yyyy', '61', '01/03/1900'),
    ('dd/mm/yyyy', '2958465', '31/12/9999'),
    // Jour qui n'existe pas, hors limites, ou que le format ne montre pas.
    ('dd/mm/yyyy', '60', '60 [brut]'),
    ('dd/mm/yyyy', '0', '0 [brut]'),
    ('dd/mm/yyyy', '-3', '-3 [brut]'),
    ('dd/mm/yyyy', '2958466', '2958466 [brut]'),
    ('h:mm', '18334.5', '18334,5 [brut]'),
    ('[mm]:ss', '0.5', '0,5 [brut]'),
  ]);

  test('origine 1904', () {
    expect(_rendu('dd/mm/yyyy', '16872', date1904: true), '12/03/1950');
    expect(_rendu('dd/mm/yyyy', '0', date1904: true), '01/01/1904');
  });

  test('un nombre démesuré est borné, un texte est une erreur sans valeur', () {
    expect(_rendu('General', '1E+999999999'), '1E+999999999 [brut]');
    expect(_rendu('0', '9' * 1000), endsWith(' [brut]'));
    for (final brut in ['Zeltner', '', 'E5', '1,5', '0x10']) {
      expect(
          () => FormatNombre('0').rendre(brut),
          throwsA(isA<FormatException>().having(
              (e) => brut.isEmpty || !'$e'.contains(brut),
              'sans valeur',
              isTrue)));
    }
  });

  test('texte : caché ou décoré par la quatrième partie', () {
    expect(FormatNombre(';;;').cacheTexte, isTrue);
    expect(FormatNombre('0;0;0').cacheTexte, isFalse);
    expect(FormatNombre('0;0;0;@').cacheTexte, isFalse);
    expect(FormatNombre('"Dr "@').decoreTexte, isTrue);
    expect(FormatNombre('@').decoreTexte, isFalse);
  });
}
