/// P2-1271 : colonnes centrées ou à droite, rangée unique. Aucune tabulation
/// n'est posée et les noms restent lisibles : le document doit le dire.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// Une page dont chaque ligne est une liste de fragments `(abscisse, texte)`,
/// en Courier 10 (6 points par caractère), texte inventé.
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

IngestedText _lu(List<List<(double, String)>> lignes) =>
    ingestFile(_page(lignes), filename: 'a.pdf') as IngestedText;

/// Ligne dont chaque cellule est centrée sur (ou finit à) l'abscisse donnée.
List<(double, String)> _cale(
        List<double> x, List<String> cellules, double part) =>
    [
      for (var i = 0; i < cellules.length; i++)
        (x[i] - cellules[i].length * 6 * part, cellules[i]),
    ];

const _code = 'colonnes_douteuses:1';

void main() {
  for (final (nom, part) in [('centrées', 0.5), ('alignées à droite', 1.0)]) {
    test('colonnes $nom : avertissement', () {
      const x = [120.0, 260.0, 420.0];
      expect(
          _lu([
            _cale(x, ['Chambre', 'Nom', 'Observation'], part),
            _cale(x, ['101', 'Tassvaux', 'RAS'], part),
            _cale(x, ['102', 'Gauvonielle', 'Pansement'], part),
          ]).warnings,
          contains(_code));
    });
  }

  test('rangée unique : avertissement', () {
    expect(
        _lu([
          [(72, '101'), (160, 'Tassvaux'), (300, 'RAS')],
        ]).warnings,
        contains(_code));
  });

  test('tableau reconnu : pas d’avertissement', () {
    final lu = _lu([
      [(72, 'Chambre'), (160, 'Nom'), (300, 'Observation')],
      [(72, '101'), (160, 'Tassvaux'), (300, 'RAS')],
    ]);
    expect(lu.text, contains('101\tTassvaux\tRAS'));
    expect(lu.warnings, isEmpty);
  });

  test('rangée aux blancs égaux, sous un tableau reconnu', () {
    // « 102 Gauvvaux RAS » : les deux blancs sont égaux, la règle de
    // justification l'écarte du tableau et le nom reste lisible.
    final lu = _lu([
      [(72, 'Chambre'), (160, 'Nom'), (300, 'Observation')],
      [(72, '101'), (160, 'Tassvaux'), (300, 'RAS')],
      [(72, '102'), (160, 'Gauvonielles12'), (300, 'RAS')],
      [(72, '103'), (160, 'Perrquin'), (300, 'RAS')],
    ]);
    // 160 - 90 = 70 et 300 - 244 = 56 : on égalise en déplaçant le numéro.
    expect(lu.warnings, isEmpty);
    final egale = _lu([
      [(72, 'Chambre'), (160, 'Nom'), (270, 'Observation')],
      [(72, '101'), (160, 'Tassvaux'), (270, 'RAS')],
      [(68, '102'), (160, 'Gauvvaux1234'), (306, 'RAS')],
    ]);
    expect(egale.warnings, [_code]);
  });

  test('rangée unique aux grands blancs égaux : avertissement', () {
    expect(
        _lu([
          [(72, '101'), (160, 'Tassvaux'), (278, 'RAS')],
        ]).warnings,
        [_code]);
  });

  test('blancs égaux, comme en texte justifié : pas d’avertissement', () {
    expect(
        _lu([
          [(72, 'soin'), (110, 'soin'), (148, 'soin')],
          [(72, 'soin'), (115, 'soin'), (158, 'soin')],
        ]).warnings,
        isEmpty);
  });

  test('espaces ordinaires : pas d’avertissement', () {
    expect(
        _lu([
          [(72, 'Repas'), (105, 'pris')],
          [(72, 'Repas'), (105, 'servi')],
        ]).warnings,
        isEmpty);
  });

  test('le code ne porte que des numéros de page', () {
    final lu = _lu([
      [(72, 'Nom'), (300, 'Tassvaux')],
    ]);
    expect(lu.warnings, [_code]);
  });
}
