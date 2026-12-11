import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-517 (décision 100) : coût d'un profil ICC sain d'au moins 1 Mo depuis
/// P2-501.
///
/// Sonde de #872 : un profil ICC sain de 1 à 8 Mo coûtait ×2,8 à ×27 en
/// temps (+25 à +230 ms) ; la fiche demandait de « ne pas relire le profil à
/// chaque usage ». Mesuré ici sans horloge ([PdfMeasureWork.measuredBytes]) :
/// le profil est décodé **une fois pour le document**, quel que soit le
/// nombre de pages ou de formulaires qui le citent (cache des flux de
/// police, P2-459 et P2-465, que P2-501 réutilise). Le surcoût restant est
/// ce décodage unique sous plafond, la protection elle-même : il reste sous
/// les 300 ms de plus que tolère la décision 100 (mesures dans la PR). Ces
/// tests gardent cette propriété.
///
/// Contenu synthétique : textes inventés.

/// Profil de [octets] octets décodés, compressé en Flate.
List<int> _profil(int octets) {
  final brut = Uint8List(octets);
  for (var i = 0; i < brut.length; i++) {
    brut[i] = (i * 7 + (i >> 9)) & 0xFF;
  }
  return zlibOctets(brut);
}

/// [pages] pages ; chacune peint avec l'espace `/C0` (profil ICC de
/// [octets] octets, le même objet pour tout le document), puis dessine
/// [formulaires] formulaires qui le citent chacun dans leurs propres
/// ressources.
Uint8List _icc(int octets, int pages, {int formulaires = 0}) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String d, [List<int>? o]) {
    objets.add(d);
    flux.add(o);
    return objets.length;
  }

  final z = _profil(octets);
  final profil =
      ajoute('<< /N 3 /Filter /FlateDecode /Length ${z.length} >>', z);
  final espace = '/ColorSpace << /C0 [/ICCBased $profil 0 R] >>';
  final f1 = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  final xobjets = StringBuffer();
  final dessins = StringBuffer();
  for (var i = 0; i < formulaires; i++) {
    final o = latin1.encode('/C0 cs 0 1 0 sc 0 0 5 5 re f');
    final x = ajoute(
        '<< /Type /XObject /Subtype /Form /BBox [0 0 600 850] '
        '/Resources << $espace >> /Length ${o.length} >>',
        o);
    xobjets.write(' /X$i $x 0 R');
    dessins.write('/X$i Do\n');
  }
  final parent = objets.length + 2 * pages + 1;
  final kids = <int>[];
  for (var k = 0; k < pages; k++) {
    final c = latin1.encode('/C0 cs 1 0 0 sc 0 0 10 10 re f\n$dessins'
        'BT /F1 12 Tf 40 800 Td (Texte synthetique page $k) Tj ET');
    final ci = ajoute('<< /Length ${c.length} >>', c);
    kids.add(ajoute('<< /Type /Page /Parent $parent 0 R '
        '/MediaBox [0 0 600 850] /Resources << /Font << /F1 $f1 0 R >> '
        '$espace /XObject << $xobjets >> >> /Contents $ci 0 R >>'));
  }
  final racine = ajoute('<< /Type /Pages '
      '/Kids [${kids.map((k) => '$k 0 R').join(' ')}] /Count $pages >>');
  assert(racine == parent);
  objets[0] = '<< /Type /Catalog /Pages $parent 0 R >>';
  return pdfObjets(objets, flux);
}

/// Ingestion de [pdf], travail de la mesure compté.
(String, PdfMeasureWork) _travail(Uint8List pdf) {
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
  const mo = 1024 * 1024;

  group('profil ICC sain : décodé une fois pour le document', () {
    for (final octets in [1 * mo, 4 * mo]) {
      test('${octets ~/ mo} Mo, 1 page puis 200 pages', () {
        final (code1, une) = _travail(_icc(octets, 1));
        final (code200, deux) = _travail(_icc(octets, 200));
        expect(code1, startsWith('texte:Texte synthetique page 0'));
        expect(code200, contains('Texte synthetique page 199'));
        // Le profil compte une fois ; chaque page n'ajoute que son
        // contenu (moins de 200 octets).
        expect(une.measuredBytes, inInclusiveRange(octets, octets + 200));
        expect(deux.measuredBytes - une.measuredBytes, lessThan(199 * 200));
      });
    }

    test('1 Mo, cité par 200 formulaires sur 10 pages', () {
      final (code, w) = _travail(_icc(1 * mo, 10, formulaires: 200));
      expect(code, contains('Texte synthetique page 9'));
      // Profil une fois, plus contenus des pages et des formulaires
      // (moins de 30 octets par formulaire et par page).
      expect(w.measuredBytes, lessThan(mo + 10 * 2000 + 10 * 200 * 30));
    });
  });

  test('profil au-delà du plafond de la page : refus avec motif', () {
    final (code, _) = _travail(_icc(33 * mo, 1));
    expect(code, pdfRefusalTooLarge);
  });
}
