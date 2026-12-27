/// P2-1511 : une liste à tabulations exportée en PDF. La valeur commence au
/// taquet, souvent à moins d'une hauteur de texte du nom : la colonne se prouve
/// par l'alignement de plusieurs lignes. Textes inventés.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// Une page dont chaque ligne est une liste de fragments `(abscisse, texte)`,
/// en Courier 10 : chaque caractère y fait 6 points, les bords sont calculables.
Uint8List _page(List<List<(double, String)>> lignes) {
  final c = StringBuffer();
  var y = 760.0;
  for (final ligne in lignes) {
    for (final (x, t) in ligne) {
      c.write('BT /F1 10 Tf $x $y Td ($t) Tj ET\n');
    }
    y -= 16;
  }
  final flux = latin1.encode(c.toString());
  return pdfObjets([
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>',
    '<< /Length ${flux.length} >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Courier '
        '/Encoding /WinAnsiEncoding >>',
  ], [
    null,
    null,
    null,
    flux,
    null
  ]);
}

String _lu(List<List<(double, String)>> lignes) =>
    (ingestFile(_page(lignes), filename: 'a.pdf') as IngestedText).text;

/// Marge à 72, taquets à 120 puis 156.
void main() {
  test('blancs étroits et inégaux, alignés : des tabulations', () {
    expect(
        _lu([
          [(72, 'Nom'), (120, 'Heures')],
          [(72, 'Quelbat'), (120, '12')],
          [(72, 'Rodu'), (120, '27')],
          [(72, 'Vordu'), (120, '15')],
        ]),
        'Nom\tHeures\nQuelbat\t12\nRodu\t27\nVordu\t15');
  });

  test('en-tête seul à son taquet : la liste qui le suit le confirme', () {
    expect(
        _lu([
          [(72, 'Nom'), (120, 'Heures')],
          [(72, 'Queldubat'), (156, '12')],
          [(72, 'Batanlin'), (156, '28')],
          [(72, 'Chaududu'), (156, '18')],
        ]),
        'Nom\tHeures\nQueldubat\t12\nBatanlin\t28\nChaududu\t18');
  });

  test('valeur collée au nom, à un taquet de la liste : séparée', () {
    expect(
        _lu([
          [(72, 'Nom'), (120, 'Heures')],
          [(72, 'Queldura'), (120, '12')],
          [(72, 'Rodu'), (120, '27')],
          [(72, 'Vor'), (120, '15')],
        ]),
        'Nom\tHeures\nQueldura\t12\nRodu\t27\nVor\t15');
  });

  test('lettre suivie d’un chiffre hors de tout taquet : intacte', () {
    expect(
        _lu([
          [(72, 'Nom'), (120, 'Heures')],
          [(72, 'Quelbat'), (120, '12')],
          [(72, 'Rodu'), (120, '27')],
          [(72, 'Vordu'), (120, '15')],
          [(72, 'Tanlo'), (102, '3')],
        ]),
        endsWith('Vordu\t15\nTanlo3'));
  });

  test('préfixe répété, blancs égaux : des espaces', () {
    expect(
        _lu([
          [(72, 'Mme'), (96, 'Tassvaux')],
          [(72, 'Mme'), (96, 'Gauvoni')],
          [(72, 'Mme'), (96, 'Perrquin')],
        ]),
        'Mme Tassvaux\nMme Gauvoni\nMme Perrquin');
  });

  test('deux lignes alignées seulement : des espaces, comme avant', () {
    expect(
        _lu([
          [(72, 'Nom'), (120, 'Heures')],
          [(72, 'Quelbat'), (120, '12')],
        ]),
        'Nom Heures\nQuelbat 12');
  });

  test('blancs ordinaires seulement : des espaces', () {
    expect(
        _lu([
          // Marges à un point près : blancs de 6, 4 et 3 points.
          [(72, 'avant'), (108, 'midi')],
          [(74, 'soirs'), (108, 'calme')],
          [(75, 'nuits'), (108, 'calme')],
        ]),
        'avant midi\nsoirs calme\nnuits calme');
  });

  test('page de 3000 rangées alignées : coût borné', () {
    final chrono = Stopwatch()..start();
    _lu([
      for (var i = 0; i < 3000; i++)
        [(72, i.isEven ? 'Quelbat' : 'Rodu'), (120, '$i')],
    ]);
    expect(chrono.elapsed, lessThan(const Duration(seconds: 20)));
  });
}
