import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-629 (décision 137) : deux constructions bénignes de la sonde de
/// #1027, refusées depuis P2-620, sont lues à nouveau.
///
/// - S07 : 100 pages de 1 000 `0 0 20 20 re f` sous un pavage 4 × 4 de
///   cellule `0 0 1 4 re f` (hachure). Lu en 0,76 à 0,81 s par la base de
///   #1027, refusé après 95 pages par sa tête.
/// - T16 : 30 pages de 8 000 `(a) Tj` remplis par le même pavage. Lu en
///   0,37 à 0,40 s par la base, refusé après 8 pages par la tête.
///
/// Jugé sans horloge (P2-601, P2-603) : l'issue et le nombre de pages
/// remises à `pdf_graphics` ([PdfMeasureWork.pagesExtracted]).
///
/// Contenu synthétique : seul « Patient ZORGLUB Norbert », inventé.

const _motif = 'plafond_operateurs';
const _entete = 'BT /F1 12 Tf 72 720 Td (Patient ZORGLUB Norbert) Tj ET';
const _lu = 'texte:Patient ZORGLUB Norbert';
const _hachure = '0 0 1 4 re f';

/// Document de [pages] pages au même contenu [corps], précédé de l'en-tête,
/// avec un pavage 4 × 4 de cellule [cellule] nommé `/P0`.
Uint8List _document(String corps, int pages, {String cellule = _hachure}) {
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
      dict: '/Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 '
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

/// S07 : [n] remplissages de [cote] pt sous le pavage, par page.
String _remplissages(int n,
        {int cote = 20, String choix = '/Pattern cs /P0 scn'}) =>
    '$choix ${'0 0 $cote $cote re f ' * n}';

/// T16 : [n] `(a) Tj` remplis par le pavage, par page.
String _texte(int n, {String choix = '/Pattern cs /P0 scn'}) =>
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
  group('constructions bénignes de la sonde de #1027 : lues', () {
    test('S07 : 1 000 remplissages hachurés de 20 pt × 100 pages', () {
      // Base de #1027 : lu en 0,76 à 0,81 s ; tête : refusé après 95 pages.
      final (code, w) = _ingere(_document(_remplissages(1000), 100));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 100);
    });
    test('T16 : 8 000 (a) Tj en Helvetica sous le pavage × 30 pages', () {
      // Base de #1027 : lu en 0,37 à 0,40 s ; tête : refusé après 8 pages.
      final (code, w) = _ingere(_document(_texte(8000), 30));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 30);
    });
  });

  group('témoins de la sonde de #1027 : toujours lus', () {
    test('T17 : même texte en couleur unie', () {
      final (code, w) = _ingere(_document(_texte(8000, choix: '0 0 1 rg'), 30));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 30);
    });
    test('T24 : mêmes remplissages en gris uni', () {
      final (code, w) =
          _ingere(_document(_remplissages(1000, choix: '0.5 g'), 100));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 100);
    });
    test('T13 : 3 000 (a) Tj sous le pavage × 50 pages', () {
      final (code, w) = _ingere(_document(_texte(3000), 50));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 50);
    });
    test('T25 : 1 000 remplissages × 100 pages, cellule « n »', () {
      final (code, w) =
          _ingere(_document(_remplissages(1000), 100, cellule: 'n'));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 100);
    });
  });

  group('texte en police substituée sous une cellule lourde : refusé tôt', () {
    test('cellule de 20 000 « 0 g », 8 000 (a) Tj × 10 pages', () {
      // `main` : refusé après 21 s et 7 pages remises (défaut ancien). Pour
      // chaque affichage, `_tilingPatternColor` parcourt toutes les
      // opérations de la cellule (environ 20 ns chacune).
      final (code, w) =
          _ingere(_document(_texte(8000), 10, cellule: '0 g ' * 20000));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(2));
    });
  });
}
