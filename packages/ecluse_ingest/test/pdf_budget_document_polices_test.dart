import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-611 (décision 131) : changements de police répétés.
///
/// Sonde de #999, 2e passage (défaut ancien, vu aussi sur `main`) : 2 000
/// polices Type1 distinctes (`/Widths` et `/Differences` de 256 entrées),
/// 20 000 `/Gi 1 Tf (a) Tj` en cycle par page. `pdf_graphics` 16.2.0 garde
/// les polices chargées dans un cache de 128 entrées (LRU, `_sharedFonts`) :
/// au-delà de 128 polices en cycle, chaque `Tf` recharge sa police
/// (`PdfFontInfo.load`), environ 50 µs sur la machine de la sonde, alors
/// que le `Tf` ne comptait que ses trois lexèmes. Mesures : 2 pages lues en
/// 2,2 s, 6 pages en 6,6 s, 20 pages en 20 s.
///
/// Jugé sans horloge (P2-601, P2-603) : l'issue, et le nombre de pages
/// remises à `pdf_graphics` ([PdfMeasureWork.pagesExtracted]).
///
/// Contenu synthétique : seul « Patient ZORGLUB Norbert », inventé.

const _motif = 'plafond_operateurs';
const _entete = 'BT /F1 12 Tf 72 720 Td (Patient ZORGLUB Norbert) Tj ET';

/// Constructeur minimal : le catalogue est l'objet 1.
final class _Pdf {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];

  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  int ajouteFlux(String contenu, {String dict = ''}) {
    final z = zlibOctets(latin1.encode(contenu));
    return ajoute('<< $dict /Filter /FlateDecode /Length ${z.length} >>', z);
  }

  late final int helvetica =
      ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
          '/Encoding /WinAnsiEncoding >>');

  /// [n] polices Type1 distinctes, de `/Widths` et `/Differences` de 256
  /// entrées, nommées `/G0` à `/G(n-1)`.
  String polices(int n) {
    final widths = List.filled(256, '500').join(' ');
    final diffs = '0 ${List.generate(256, (i) => '/g$i').join(' ')}';
    final b = StringBuffer();
    for (var i = 0; i < n; i++) {
      final id = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
          '/FirstChar 0 /LastChar 255 /Widths [$widths] '
          '/Encoding << /Type /Encoding /Differences [$diffs] >> >>');
      b.write('/G$i $id 0 R ');
    }
    return b.toString();
  }

  /// [pages] pages qui citent toutes le contenu [contenu], avec les polices
  /// [polices] en plus de `/F1`, et les ressources [autres].
  Uint8List pages(int pages, String contenu,
      {String polices = '', String autres = ''}) {
    final c = ajouteFlux('$_entete\n$contenu');
    final helv = helvetica;
    final arbre = objets.length + pages + 1;
    final kids = <int>[];
    for (var i = 0; i < pages; i++) {
      kids.add(ajoute('<< /Type /Page /Parent $arbre 0 R '
          '/MediaBox [0 0 595 842] /Resources << '
          '/Font << /F1 $helv 0 R $polices >> $autres >> '
          '/Contents $c 0 R >>'));
    }
    ajoute('<< /Type /Pages /Kids [${kids.map((k) => '$k 0 R').join(' ')}] '
        '/Count $pages >>');
    objets[0] = '<< /Type /Catalog /Pages $arbre 0 R >>';
    return pdfObjets(objets, flux);
  }
}

/// [tf] changements de police en cycle sur [polices] polices.
String _cycle(int polices, int tf) {
  final b = StringBuffer('BT 10 10 Td ');
  for (var k = 0; k < tf; k++) {
    b.write('/G${k % polices} 1 Tf (a) Tj ');
  }
  b.write('ET');
  return b.toString();
}

Uint8List _changements(int polices, int tf, int pages) {
  final pdf = _Pdf();
  final p = pdf.polices(polices);
  return pdf.pages(pages, _cycle(polices, tf), polices: p);
}

/// Les mêmes changements dans un formulaire `/X` dessiné [dessins] fois.
Uint8List _changementsFormulaire(int polices, int tf, int dessins, int pages) {
  final pdf = _Pdf();
  final p = pdf.polices(polices);
  final x = pdf.ajouteFlux(_cycle(polices, tf),
      dict: '/Type /XObject /Subtype /Form /BBox [0 0 595 842] '
          '/Resources << /Font << $p >> >>');
  return pdf.pages(pages, List.filled(dessins, '/X Do').join(' '),
      autres: '/XObject << /X $x 0 R >>');
}

/// [pages] pages, chacune avec ses [polices] polices propres et [tf]
/// changements de police en cycle.
Uint8List _policesParPage(int pages, int polices, int tf) {
  final pdf = _Pdf();
  final helv = pdf.helvetica;
  final c = pdf.ajouteFlux('$_entete\n${_cycle(polices, tf)}');
  final ressources = [for (var i = 0; i < pages; i++) pdf.polices(polices)];
  final arbre = pdf.objets.length + pages + 1;
  final kids = <int>[];
  for (var i = 0; i < pages; i++) {
    kids.add(pdf.ajoute('<< /Type /Page /Parent $arbre 0 R '
        '/MediaBox [0 0 595 842] /Resources << '
        '/Font << /F1 $helv 0 R ${ressources[i]} >> >> '
        '/Contents $c 0 R >>'));
  }
  pdf.ajoute('<< /Type /Pages /Kids [${kids.map((k) => '$k 0 R').join(' ')}] '
      '/Count $pages >>');
  pdf.objets[0] = '<< /Type /Catalog /Pages $arbre 0 R >>';
  return pdfObjets(pdf.objets, pdf.flux);
}

/// Ingestion avec relevé du travail : (code ou `texte:…`, relevé).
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
  group('changements de police de la sonde de #999 : refusés tôt', () {
    // Sur `main` : toutes les pages remises à la bibliothèque.
    for (final pages in [2, 6, 20]) {
      test('2 000 polices, 20 000 Tf par page, $pages pages', () {
        final (code, w) = _ingere(_changements(2000, 20000, pages));
        expect(code, _motif);
        expect(w.pagesExtracted, lessThanOrEqualTo(1));
      });
    }
    test('200 polices, 5 000 Tf par page, 20 pages', () {
      final (code, w) = _ingere(_changements(200, 5000, 20));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(2));
    });
    test('200 polices, 1 000 Tf dans un formulaire dessiné 5 fois, 20 pages',
        () {
      final (code, w) = _ingere(_changementsFormulaire(200, 1000, 5, 20));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(2));
    });
  });

  group('changements de police sains : lus', () {
    test('100 polices en cycle, 20 000 Tf par page, 20 pages', () {
      // Sous les 128 entrées du cache : chaque police chargée une fois.
      final (code, w) = _ingere(_changements(100, 20000, 20));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 20);
    });
    test('5 polices propres à chaque page (1 000 en tout), 300 Tf, 200 pages',
        () {
      // Comme un export qui intègre des sous-ensembles de polices par page :
      // plus de 128 polices dans le document, au plus 5 par page.
      final (code, w) = _ingere(_policesParPage(200, 5, 300));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 200);
    });
  });
}
