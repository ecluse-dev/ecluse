import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-609 (décision 131) : le budget par document (P2-602) contourné par
/// les polices Type3.
///
/// Sonde de #999, 2e passage : une police Type3 dont le glyphe `a` est un
/// carré plein, affichée 40 000, 80 000 ou 130 000 fois par page en un seul
/// `Tj`, contenu partagé par toutes les pages. Chaque code affiché ne pesait
/// qu'environ une unité (son octet de chaîne) dans le budget du document,
/// alors qu'il coûte environ 0,5 µs à la bibliothèque (placement du glyphe
/// gardé et extraction de son caractère, mesure de #971), soit deux unités
/// de 0,25 µs. Mesures de la sonde : 200 pages de 40 000 codes refusées
/// après 4,2 s (199 pages lues), 100 pages de 80 000 refusées après 5,8 s,
/// 60 pages de 130 000 lues en 4,0 s sous le budget.
///
/// Jugé sans horloge (P2-601, P2-603) : l'issue, et le nombre de pages
/// remises à `pdf_graphics` ([PdfMeasureWork.pagesExtracted]). Bornes tirées
/// des durées par page de la sonde (21, 43 et 89 ms) pour un refus avant
/// 2 s sur sa machine, avec une marge.
///
/// Contenu synthétique : seul « Patient ZORGLUB Norbert », inventé.

const _motif = 'plafond_operateurs';
const _entete = 'BT /F1 12 Tf 72 720 Td (Patient ZORGLUB Norbert) Tj ET';

/// Document de [pages] pages qui citent toutes le même contenu : l'en-tête,
/// puis [codes] fois `a` en Type3 en un seul `Tj`.
Uint8List _type3(int codes, int pages) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  int ajouteFlux(String contenu) {
    final z = zlibOctets(latin1.encode(contenu));
    return ajoute('<< /Filter /FlateDecode /Length ${z.length} >>', z);
  }

  final helv = ajoute('<< /Type /Font /Subtype /Type1 '
      '/BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');
  final glyphe = ajouteFlux('1000 0 d0 0 0 1000 1000 re f');
  final t3 = ajoute('<< /Type /Font /Subtype /Type3 '
      '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
      '/CharProcs << /a $glyphe 0 R >> '
      '/Encoding << /Type /Encoding /Differences [97 /a] >> '
      '/FirstChar 97 /LastChar 97 /Widths [1000] >>');
  final contenu =
      ajouteFlux('$_entete\nBT /T3 1 Tf 10 10 Td (${'a' * codes}) Tj ET');
  final arbre = objets.length + pages + 1;
  final kids = <int>[];
  for (var i = 0; i < pages; i++) {
    kids.add(ajoute('<< /Type /Page /Parent $arbre 0 R '
        '/MediaBox [0 0 595 842] '
        '/Resources << /Font << /F1 $helv 0 R /T3 $t3 0 R >> >> '
        '/Contents $contenu 0 R >>'));
  }
  ajoute('<< /Type /Pages /Kids [${kids.map((k) => '$k 0 R').join(' ')}] '
      '/Count $pages >>');
  objets[0] = '<< /Type /Catalog /Pages $arbre 0 R >>';
  return pdfObjets(objets, flux);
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
  group('pages Type3 de la sonde de #999 : refusées tôt', () {
    // Sur `main` : 199, 99 et 60 pages remises à la bibliothèque.
    test('200 pages de 40 000 codes', () {
      final (code, w) = _ingere(_type3(40000, 200));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(70));
    });
    test('100 pages de 80 000 codes', () {
      final (code, w) = _ingere(_type3(80000, 100));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(35));
    });
    test('60 pages de 130 000 codes', () {
      final (code, w) = _ingere(_type3(130000, 60));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(15));
    });
  });

  group('Type3 sain : lu', () {
    test('une page de 40 000 codes', () {
      final (code, w) = _ingere(_type3(40000, 1));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 1);
    });
    test('200 pages de 3 000 codes (police bitmap d\'un export ancien)', () {
      final (code, w) = _ingere(_type3(3000, 200));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 200);
    });
  });
}
