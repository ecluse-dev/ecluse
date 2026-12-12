import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-610 (décision 131) : ombres `sh` à fonction PostScript.
///
/// Sonde de #999, 2e passage (défaut ancien, vu aussi sur `main`) :
/// `/S0 sh` répété 20 000 fois par page, ombre axiale dont la fonction est
/// un programme PostScript (type 4), contenu partagé par les pages. Un `sh`
/// ne comptait que ses deux lexèmes, alors que la bibliothèque relit
/// l'ombre et sa fonction à chaque `sh` (`_applyShading`, sans cache) :
/// environ 22 µs par `sh` sur la machine de la sonde. Mesures : 6 pages
/// lues en 2,6 s, 20 pages en 8,4 s, 60 pages en 26 s ; une seule page de
/// 400 000 `sh` lue en 9 s.
///
/// Jugé sans horloge (P2-601, P2-603) : l'issue, et le nombre de pages
/// remises à `pdf_graphics` ([PdfMeasureWork.pagesExtracted]). Une page de
/// 20 000 `sh` se lit en 0,44 s sur la machine de la sonde : refus avant
/// 2 s si au plus deux pages sont remises. La page de 400 000 `sh` est
/// refusée par la marche, avant toute exécution.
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

  /// Ombre axiale à fonction PostScript (type 4), comme la sonde.
  late final int ombre = () {
    final f = ajouteFlux('{ dup 0.5 mul exch dup mul 1 exch sub }',
        dict: '/FunctionType 4 /Domain [0 1] /Range [0 1 0 1 0 1]');
    return ajoute('<< /ShadingType 2 /ColorSpace /DeviceRGB '
        '/Coords [0 0 595 0] /Function $f 0 R /Extend [true true] >>');
  }();

  /// [pages] pages qui citent toutes le contenu [contenu], avec les
  /// ressources de police, d'ombre et [autres].
  Uint8List pages(int pages, String contenu, {String autres = ''}) {
    final c = ajouteFlux('$_entete\n$contenu');
    // Objets créés avant l'arbre : leurs numéros précèdent ceux des pages.
    final helv = helvetica, sh = ombre;
    final arbre = objets.length + pages + 1;
    final kids = <int>[];
    for (var i = 0; i < pages; i++) {
      kids.add(ajoute('<< /Type /Page /Parent $arbre 0 R '
          '/MediaBox [0 0 595 842] /Resources << '
          '/Font << /F1 $helv 0 R >> /Shading << /S0 $sh 0 R >> '
          '$autres >> /Contents $c 0 R >>'));
    }
    ajoute('<< /Type /Pages /Kids [${kids.map((k) => '$k 0 R').join(' ')}] '
        '/Count $pages >>');
    objets[0] = '<< /Type /Catalog /Pages $arbre 0 R >>';
    return pdfObjets(objets, flux);
  }
}

Uint8List _ombres(int sh, int pages) => _Pdf().pages(pages, '/S0 sh ' * sh);

/// Les mêmes `sh`, dans un formulaire `/X` dessiné [dessins] fois par page.
Uint8List _ombresFormulaire(int sh, int dessins, int pages) {
  final pdf = _Pdf();
  final x = pdf.ajouteFlux('/S0 sh ' * sh,
      dict: '/Type /XObject /Subtype /Form /BBox [0 0 595 842] '
          '/Resources << /Shading << /S0 ${pdf.ombre} 0 R >> >>');
  return pdf.pages(pages, List.filled(dessins, '/X Do').join(' '),
      autres: '/XObject << /X $x 0 R >>');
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
  group('ombres de la sonde de #999 : refusées tôt', () {
    // Sur `main` : toutes les pages remises à la bibliothèque.
    for (final pages in [6, 20, 60]) {
      test('$pages pages de 20 000 sh', () {
        final (code, w) = _ingere(_ombres(20000, pages));
        expect(code, _motif);
        expect(w.pagesExtracted, lessThanOrEqualTo(2));
      });
    }
    test('une page de 400 000 sh : refusée par la marche', () {
      final (code, w) = _ingere(_ombres(400000, 1));
      expect(code, _motif);
      expect(w.pagesExtracted, 0);
    });
    test('20 000 sh dans un formulaire dessiné 20 fois : refusée', () {
      final (code, w) = _ingere(_ombresFormulaire(20000, 20, 1));
      expect(code, _motif);
      expect(w.pagesExtracted, 0);
    });
    test('1 000 sh dans un formulaire dessiné 20 fois, 20 pages', () {
      final (code, w) = _ingere(_ombresFormulaire(1000, 20, 20));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(2));
    });
  });

  group('ombres saines : lues', () {
    test('une page de 20 000 sh', () {
      final (code, w) = _ingere(_ombres(20000, 1));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 1);
    });
    test('200 pages de 100 dégradés', () {
      final (code, w) = _ingere(_ombres(100, 200));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 200);
    });
    test('100 pages d\'un formulaire de 50 dégradés dessiné 4 fois', () {
      final (code, w) = _ingere(_ombresFormulaire(50, 4, 100));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 100);
    });
  });
}
