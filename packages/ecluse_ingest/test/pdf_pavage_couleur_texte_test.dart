import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-630 (décision 138) : quatre constructions bénignes de la sonde de
/// #1034, refusées depuis P2-629, sont lues à nouveau, sans qu'une cellule
/// que la bibliothèque parcourt soit oubliée.
///
/// Texte en police substituée (Helvetica, sans contours) rempli par un
/// motif de pavage : `pdf_graphics` 16.2.0 (`_tilingPatternColor`) ne
/// parcourt la cellule que pour un motif coloré (`/PaintType 1`) ; pour un
/// motif non coloré (`/PaintType 2`, entier), il prend la couleur des
/// opérandes de `scn`.
///
/// Jugé sans horloge (P2-601, P2-603) : l'issue et le nombre de pages
/// remises à `pdf_graphics` ([PdfMeasureWork.pagesExtracted]).
///
/// Contenu synthétique : seul « Patient ZORGLUB Norbert », inventé.

const _motif = 'plafond_operateurs';
const _entete = 'BT /F1 12 Tf 72 720 Td (Patient ZORGLUB Norbert) Tj ET';
const _lu = 'texte:Patient ZORGLUB Norbert';
const _colore = '/Pattern cs /P0 scn';
const _nonColore = '/Pattern cs 0.2 0.4 0.6 /P0 scn';

/// Cellule « mosaïque » de la sonde de #1034 : [n] carrés de 0,5 pt.
String _mosaique(int n) => [
      for (var i = 0; i < n; i++)
        '${(i % 8) * 0.5} ${((i ~/ 8) % 8) * 0.5} 0.5 0.5 re f',
    ].join(' ');

/// Document de [pages] pages au même contenu [corps], précédé de l'en-tête,
/// avec un pavage 4 × 4 de cellule [cellule] et de `/PaintType` [paint]
/// (écrit tel quel), nommé `/P0`.
Uint8List _document(String corps, int pages,
    {required String cellule, String paint = '1'}) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  int ajouteFlux(List<int> contenu, {String dict = ''}) {
    final z = zlibOctets(contenu);
    return ajoute('<< $dict /Filter /FlateDecode /Length ${z.length} >>', z);
  }

  final helv = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  final p = ajouteFlux(latin1.encode(cellule),
      dict: '/Type /Pattern /PatternType 1 /PaintType $paint /TilingType 1 '
          '/BBox [0 0 4 4] /XStep 4 /YStep 4 /Resources << >>');
  final c = ajouteFlux(latin1.encode('$_entete\n$corps'));
  final arbre = objets.length + pages + 1;
  final kids = <int>[];
  for (var i = 0; i < pages; i++) {
    kids.add(ajoute('<< /Type /Page /Parent $arbre 0 R '
        '/MediaBox [0 0 595 842] /Resources << /Font << /F1 $helv 0 R >> '
        '/Pattern << /P0 $p 0 R >> >> /Contents $c 0 R >>'));
  }
  ajoute('<< /Type /Pages /Kids [${kids.map((k) => '$k 0 R').join(' ')}] '
      '/Count $pages >>');
  objets[0] = '<< /Type /Catalog /Pages $arbre 0 R >>';
  return pdfObjets(objets, flux);
}

/// [n] `(a) Tj` remplis par le motif choisi par [choix], par page.
String _texte(int n, String choix) =>
    '$choix BT /F1 10 Tf 72 700 Td ${'(a) Tj ' * n}ET';

(String, PdfMeasureWork) _ingere(Uint8List pdf) {
  final w = PdfMeasureWork();
  final r = ingestPdf(pdf, source: PdfGraphicsTextSource(work: w));
  final code = switch (r) {
    IngestRefused(:final code) => code ?? 'refus sans motif',
    IngestedText(:final text) => 'texte:$text',
  };
  return (code, w);
}

void main() {
  group('constructions bénignes de la sonde de #1034 : lues', () {
    test('B1 : cellule de 200 carrés, 3 000 (a) Tj × 20 pages', () {
      // Base de #1034 : lu en 0,54 s ; tête : refusé.
      final (code, w) = _ingere(
          _document(_texte(3000, _colore), 20, cellule: _mosaique(200)));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 20);
    });
    test('B2 : cellule de 200 carrés, 8 000 (a) Tj × 5 pages', () {
      // Base de #1034 : lu en 0,45 s ; tête : refusé.
      final (code, w) =
          _ingere(_document(_texte(8000, _colore), 5, cellule: _mosaique(200)));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 5);
    });
    test('B9 : PaintType 2, cellule de 2 000 « 0 0 1 1 re f », × 50 pages', () {
      // Base de #1034 : lu en 0,35 s ; tête : refusé.
      final (code, w) = _ingere(_document(_texte(3000, _nonColore), 50,
          cellule: '0 0 1 1 re f ' * 2000, paint: '2'));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 50);
    });
    test('B9b : PaintType 2, cellule de 200 carrés, × 50 pages', () {
      // Base de #1034 : lu en 0,32 s ; tête : refusé.
      final (code, w) = _ingere(_document(_texte(3000, _nonColore), 50,
          cellule: _mosaique(200), paint: '2'));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 50);
    });
  });

  group('cellule parcourue par la bibliothèque : refusée tôt', () {
    test('PaintType 2.0 (réel) : la bibliothèque parcourt la cellule', () {
      // `_tilingPatternColor` ne saute la cellule que pour l'entier 2.
      final (code, w) = _ingere(_document(_texte(8000, _nonColore), 10,
          cellule: '0 g ' * 20000, paint: '2.0'));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(2));
    });
    test('cellule de 20 000 « n » (opérations d\'un lexème)', () {
      // Mesure de la PR : environ 12 ns par opération et par affichage,
      // soit 2 s par page de 8 000 affichages.
      final (code, w) =
          _ingere(_document(_texte(8000, _colore), 10, cellule: 'n ' * 20000));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(2));
    });
    test('cellule de 5 000 « k » (couleur CMJN, la plus chère)', () {
      // Mesure de la PR : environ 45 ns par `k` et par affichage, soit
      // 1,8 s par page de 8 000 affichages.
      final (code, w) = _ingere(_document(_texte(8000, _colore), 10,
          cellule: '0.1 0.2 0.3 0.4 k ' * 5000));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(2));
    });
    test('PaintType 2 : un remplissage exécute toujours la cellule', () {
      // `_fillWithTilingPattern` carrelle la cellule même non colorée :
      // 200 remplissages de 2 pt (moins de 4 carreaux, 3 exécutions)
      // d'une cellule de 20 000 « n ».
      final (code, w) = _ingere(_document(
          '$_nonColore ${'0 0 2 2 re f ' * 200}', 10,
          cellule: 'n ' * 20000, paint: '2'));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(2));
    });
  });
}
