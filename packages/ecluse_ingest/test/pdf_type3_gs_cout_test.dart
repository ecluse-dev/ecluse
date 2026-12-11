import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-535 (décision 106) : coût d'un glyphe Type3 sain, de 16 à 30 Mo
/// décodés, dans une police choisie par un état graphique (`/G0 gs`).
///
/// Sonde de #896 (P2-530) : +425 ms à 16 Mo, +650 à +750 ms à 30 Mo, sur une
/// base qui ne décodait pas ces glyphes (la bibliothèque n'applique pas
/// `/Font` d'un état graphique). Critère de la décision 100 : au plus
/// 2 × la base ou +300 ms. Le surcoût a deux parts : le décodage borné
/// (la mesure, nécessaire pour juger) et la relecture lexicale complète par
/// [glyphCitesResource]. Compté ici sans horloge : octets relus par le
/// lexique complet ([PdfMeasureWork.scannedBytes]) et octets décodés une
/// seconde fois ([PdfMeasureWork.ruleDecodedBytes]).
///
/// Contenu synthétique : textes inventés.

const _phrase = 'Ligne de texte synthetique pour la page';

/// Page qui affiche [_phrase], choisit par `/G0 gs` une Type3 dont le
/// glyphe `a` a pour procédure `1000 0 d0` puis [motif] répété jusqu'à
/// [mo] Mo (compressé), [fin] ensuite, et affiche `a`.
Uint8List _parGs(int mo, String motif, {String fin = ''}) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  final glyphe = '1000 0 d0\n${motif * (mo * 1024 * 1024 ~/ motif.length)}$fin';
  final z = zlib.encode(latin1.encode(glyphe));
  final g = ajoute('<< /Filter /FlateDecode /Length ${z.length} >>', z);
  final t3 = ajoute('<< /Type /Font /Subtype /Type3 '
      '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
      '/CharProcs << /a $g 0 R >> '
      '/Encoding << /Type /Encoding /Differences [97 /a] >> '
      '/FirstChar 97 /LastChar 97 /Widths [1000] >>');
  final g0 = ajoute('<< /Type /ExtGState /Font [$t3 0 R 12] >>');
  final f1 = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  final contenu = latin1.encode('BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n'
      '/G0 gs BT 40 600 Td (a) Tj ET\n');
  final c = ajoute('<< /Length ${contenu.length} >>', contenu);
  final pages = objets.length + 2;
  final page = ajoute('<< /Type /Page /Parent $pages 0 R '
      '/MediaBox [0 0 600 850] /Resources << /Font << /F1 $f1 0 R >> '
      '/ExtGState << /G0 $g0 0 R >> >> /Contents $c 0 R >>');
  ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
  objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
  return pdfObjets(objets, flux);
}

(String, PdfMeasureWork) _lire(Uint8List pdf) {
  final work = PdfMeasureWork();
  final r = ingestPdf(pdf, source: PdfGraphicsTextSource(work: work));
  return (
    switch (r) {
      IngestRefused(:final code) => code ?? 'refus sans motif',
      IngestedText(:final text) => 'texte:$text',
    },
    work,
  );
}

void main() {
  group('glyphe sain choisi par gs : aucune relecture lexicale complète', () {
    for (final (mo, motif) in const [
      (16, '1 1 l\n'),
      (30, '1 1 l\n'),
      (30, '0 0 1000 1000 re f\n'),
      (30, '0 0 m 1000 1000 l S\n'),
    ]) {
      test('$mo Mo de « ${motif.trim()} »', () {
        final (code, w) = _lire(_parGs(mo, motif));
        expect(code, startsWith('texte:$_phrase'));
        expect(w.scannedBytes, 0);
        expect(w.ruleDecodedBytes, 0);
        // La mesure décode le glyphe une fois, comme sur `main`.
        expect(w.measuredBytes, greaterThan(mo * 1024 * 1024));
      });
    }
  });

  group('pièges de #896 : toujours refusés', () {
    test('30 Mo sains puis une citation de police à la fin', () {
      final (code, _) =
          _lire(_parGs(30, '1 1 l\n', fin: 'BT /F1 12 Tf (cache) Tj ET\n'));
      expect(code, pdfRefusalType3CitesResource);
    });

    test('citation sans nom (Do seul) à la fin', () {
      final (code, _) = _lire(_parGs(16, '1 1 l\n', fin: 'q Do Q\n'));
      expect(code, pdfRefusalType3CitesResource);
    });

    test('motif par nom à la fin (scn)', () {
      final (code, _) = _lire(_parGs(16, '1 1 l\n', fin: '/P0 scn\n'));
      expect(code, pdfRefusalType3CitesResource);
    });
  });

  group('octets suspects hors citation : lus, verdict du lexique', () {
    test('Tf et /F1 dans un commentaire', () {
      final (code, w) = _lire(_parGs(1, '1 1 l\n', fin: '% /F1 12 Tf\n'));
      expect(code, startsWith('texte:$_phrase'));
      expect(w.scannedBytes, greaterThan(0));
    });
  });

  test('glyphCitesResource : même verdict que le lexique complet', () {
    bool cite(String s) =>
        glyphCitesResource(Uint8List.fromList(latin1.encode(s)));
    expect(cite('0 0 1 1 re f'), isFalse);
    expect(cite('1 1 l h S'), isFalse);
    expect(cite('/F1 12 Tf'), isTrue);
    expect(cite('12 Tf'), isTrue);
    expect(cite('q /X Do Q'), isTrue);
    expect(cite('/GS0 gs'), isTrue);
    expect(cite('/Sh sh'), isTrue);
    expect(cite('/CS0 cs'), isTrue);
    expect(cite('/DeviceRGB cs'), isFalse);
    expect(cite('(Tf Do gs sh) Tj'), isFalse);
    expect(cite('% Tf\n0 0 m'), isFalse);
  });
}
