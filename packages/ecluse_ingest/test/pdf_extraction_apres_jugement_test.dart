import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-603 (décision 127), réserve M1 de la sonde de #988 : aucune page n'est
/// exécutée par `pdf_graphics` avant le jugement de la marche.
///
/// Le mutant M1 de la sonde appelait `PdfTextExtractor.extract` AVANT
/// `_checkDecodedSize` : la bibliothèque exécutait la page avant le refus,
/// défaut de la tête fautive de #957 (1,2 à 14,5 s). Le test de #988 le
/// laissait vert ([PdfMeasureWork.pagesExtracted] ne compte que l'appel
/// placé après la marche) ; l'ancien seuil de 1 s ne le voyait qu'une fois
/// sur deux, la page du mutant étant légère.
///
/// Deux gardes, sans horloge :
/// - l'extraction passe par un point d'accès unique, qui compte une page
///   remise avant son jugement ([PdfMeasureWork.pagesExtractedBeforeJudgment]) ;
/// - ce point d'accès est le seul appel à `PdfTextExtractor` dans `lib/` :
///   un appel direct ajouté ailleurs échapperait au compteur.
///
/// Contenu synthétique : textes inventés.
void main() {
  test('un seul appel à PdfTextExtractor dans lib/, dans _extract', () {
    final appels = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final lignes = f.readAsLinesSync();
      for (var i = 0; i < lignes.length; i++) {
        final l = lignes[i].trimLeft();
        if (l.startsWith('//')) continue;
        if (l.contains('PdfTextExtractor')) appels.add('${f.path}:${i + 1}');
      }
    }
    expect(appels, hasLength(1), reason: appels.join('\n'));
    final source =
        File('lib/src/pdf/pdf_graphics_source.dart').readAsStringSync();
    final debut = source.indexOf('  String _extract(int index) {');
    expect(debut, greaterThanOrEqualTo(0));
    final fin = source.indexOf('\n  }\n', debut);
    expect(source.substring(debut, fin), contains('PdfTextExtractor.extract('));
    expect(
        source.substring(debut, fin), contains('_judgedPages.contains(index)'));
  });

  test('pages saines : remises après leur jugement, aucune avant', () {
    final w = PdfMeasureWork();
    final r = ingestPdf(_pages(3), source: PdfGraphicsTextSource(work: w));
    expect(r, isA<IngestedText>());
    expect(w.pagesExtracted, 3);
    expect(w.pagesExtractedBeforeJudgment, 0);
  });

  test('page refusée par la marche : rien remis à la bibliothèque', () {
    final w = PdfMeasureWork();
    final r = ingestPdf(_pages(1, contenu: List.filled(200, 'q').join(' ')),
        source: PdfGraphicsTextSource(work: w, maxTokensPerPage: 100));
    expect((r as IngestRefused).code, pdfRefusalTooManyOperators);
    expect(w.pagesExtracted, 0);
    expect(w.pagesExtractedBeforeJudgment, 0);
  });

  test('2e page refusée : seule la 1re, jugée, a été remise', () {
    final w = PdfMeasureWork();
    final pdf = _pages(2, contenu: '', contenuDerniere: 'q ' * 200);
    final r = ingestPdf(pdf,
        source: PdfGraphicsTextSource(work: w, maxTokensPerPage: 100));
    expect((r as IngestRefused).code, pdfRefusalTooManyOperators);
    expect(w.pagesExtracted, 1);
    expect(w.pagesExtractedBeforeJudgment, 0);
  });
}

/// [n] pages d'une ligne de texte, puis [contenu] (la dernière :
/// [contenuDerniere] s'il est donné).
Uint8List _pages(int n, {String contenu = '', String? contenuDerniere}) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  final f1 = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  final pagesObj = objets.length + 2 * n + 1;
  final kids = <int>[];
  for (var i = 0; i < n; i++) {
    final suite = i == n - 1 ? (contenuDerniere ?? contenu) : contenu;
    final o = latin1
        .encode('BT /F1 12 Tf 40 800 Td (Page synthetique $i) Tj ET\n$suite\n');
    final c = ajoute('<< /Length ${o.length} >>', o);
    kids.add(ajoute('<< /Type /Page /Parent $pagesObj 0 R '
        '/MediaBox [0 0 600 850] /Resources << /Font << /F1 $f1 0 R >> >> '
        '/Contents $c 0 R >>'));
  }
  ajoute('<< /Type /Pages /Kids [${kids.map((k) => '$k 0 R').join(' ')}] '
      '/Count $n >>');
  objets[0] = '<< /Type /Catalog /Pages $pagesObj 0 R >>';
  return pdfObjets(objets, flux);
}
