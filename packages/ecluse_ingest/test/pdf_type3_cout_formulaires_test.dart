import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-516 (décision 100) : coût de la règle P2-498 quand une police Type3 à
/// beaucoup de procédures est nommée par beaucoup de formulaires.
///
/// Sonde sur #859 : une Type3 de 20 000 procédures nommée par 2 000
/// formulaires passait de 195 ms à 1 269 ms (×6,5), et de 1,4 s à 8,0 s pour
/// 50 000 procédures et 5 000 formulaires, alors que le compte en octets de
/// [PdfMeasureWork] restait à 1,00 × : la règle reparcourait toutes les
/// procédures de la police à chaque formulaire qui la nomme, sans rien
/// décoder. Le coût est compté ici en procédures examinées, sans horloge :
/// `main` parcourt les procédures une fois par police et par page
/// ([PdfMeasureWork.type3ProcsWalked]) ; la règle ne doit pas y ajouter plus
/// que ce parcours (critère « ≤ 2 × main » de la décision 100).
///
/// Contenu synthétique : textes inventés.

const _phrase = 'Ligne de texte synthetique pour la page';

/// Montage de la sonde : une page qui affiche [_phrase] puis dessine
/// [formulaires] formulaires ; chacun affiche le glyphe `a` d'une police
/// Type3 qui a 1 + [procedures] procédures (le même petit flux de traits).
/// Sur [pages] pages, chaque page dessine les mêmes formulaires.
Uint8List _eventail(int procedures, int formulaires, {int pages = 1}) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  int ajouteFlux(String contenu) {
    final o = latin1.encode(contenu);
    return ajoute('<< /Length ${o.length} >>', o);
  }

  final trait = ajouteFlux('1000 0 d0 0 0 m 1000 1000 l S');
  final procs = StringBuffer('/a $trait 0 R');
  for (var i = 0; i < procedures; i++) {
    procs.write(' /g$i $trait 0 R');
  }
  final t3 = ajoute('<< /Type /Font /Subtype /Type3 '
      '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
      '/CharProcs << $procs >> '
      '/Encoding << /Type /Encoding /Differences [97 /a] >> '
      '/FirstChar 97 /LastChar 97 /Widths [1000] >>');
  final f1 = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  final xobjets = StringBuffer();
  final dessins = StringBuffer();
  for (var i = 0; i < formulaires; i++) {
    final o = latin1.encode('BT /T3 12 Tf 40 600 Td (a) Tj ET');
    final x = ajoute(
        '<< /Type /XObject /Subtype /Form /BBox [0 0 600 850] '
        '/Resources << /Font << /T3 $t3 0 R >> >> /Length ${o.length} >>',
        o);
    xobjets.write(' /X$i $x 0 R');
    dessins.write('/X$i Do\n');
  }
  final parent = objets.length + 2 * pages + 1;
  final kids = <int>[];
  for (var p = 0; p < pages; p++) {
    final c = ajouteFlux('BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n$dessins');
    kids.add(ajoute('<< /Type /Page /Parent $parent 0 R '
        '/MediaBox [0 0 600 850] /Resources << /Font << /F1 $f1 0 R >> '
        '/XObject << $xobjets >> >> /Contents $c 0 R >>'));
  }
  final racine = ajoute('<< /Type /Pages '
      '/Kids [${kids.map((k) => '$k 0 R').join(' ')}] /Count $pages >>');
  assert(racine == parent);
  objets[0] = '<< /Type /Catalog /Pages $parent 0 R >>';
  return pdfObjets(objets, flux);
}

/// Ingestion de [pdf] dans ce processus, travail de la mesure compté.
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

/// Critère de la décision 100 (« ≤ 2 × main »), en procédures : la règle
/// n'examine pas plus de procédures que `main` n'en parcourt.
void _auPlusDeuxFoisMain(PdfMeasureWork w) {
  expect(w.type3ProcsJudged, lessThanOrEqualTo(w.type3ProcsWalked),
      reason: 'parcourues comme sur main ${w.type3ProcsWalked}, '
          'examinées par la règle ${w.type3ProcsJudged}');
}

void main() {
  group('Type3 nommée par beaucoup de formulaires : ≤ 2 × main', () {
    test('sonde de #859 : 20 000 procédures, 5 000 formulaires', () {
      final (code, w) = _travail(_eventail(20000, 5000));
      expect(code, startsWith('texte:$_phrase'));
      expect(w.type3ProcsWalked, 20001);
      _auPlusDeuxFoisMain(w);
      expect(w.ruleDecodedBytes, 0);
    });

    test('3 000 procédures, 300 formulaires', () {
      final (code, w) = _travail(_eventail(3000, 300));
      expect(code, startsWith('texte:$_phrase'));
      _auPlusDeuxFoisMain(w);
    });

    test('même montage sur 4 pages : police jugée une fois pour le document',
        () {
      final (code, w) = _travail(_eventail(2000, 200, pages: 4));
      expect(code, startsWith('texte:$_phrase'));
      expect(w.type3ProcsWalked, 4 * 2001);
      expect(w.type3ProcsJudged, lessThanOrEqualTo(2001));
    });
  });

  // Le verdict gardé pour une police ne doit rien relâcher : une police
  // dont un glyphe cite une ressource reste refusée, quel que soit le
  // nombre de formulaires qui la nomment.
  test('police dont un glyphe cite une ressource : toujours refusée', () {
    final objets = <String>['<< >>'];
    final flux = <List<int>?>[null];
    int ajoute(String dict, [List<int>? octets]) {
      objets.add(dict);
      flux.add(octets);
      return objets.length;
    }

    final o = latin1.encode('1000 0 d0 BT /F1 12 Tf 0 0 Td (cache) Tj ET');
    final g = ajoute('<< /Length ${o.length} >>', o);
    final t3 = ajoute('<< /Type /Font /Subtype /Type3 '
        '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
        '/CharProcs << /a $g 0 R >> '
        '/Encoding << /Type /Encoding /Differences [97 /a] >> '
        '/FirstChar 97 /LastChar 97 /Widths [1000] >>');
    final f1 = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
        '/Encoding /WinAnsiEncoding >>');
    final xobjets = StringBuffer();
    final dessins = StringBuffer();
    for (var i = 0; i < 50; i++) {
      final c = latin1.encode('BT /T3 12 Tf 40 600 Td (a) Tj ET');
      final x = ajoute(
          '<< /Type /XObject /Subtype /Form /BBox [0 0 600 850] '
          '/Resources << /Font << /T3 $t3 0 R >> >> /Length ${c.length} >>',
          c);
      xobjets.write(' /X$i $x 0 R');
      dessins.write('/X$i Do\n');
    }
    final contenu =
        latin1.encode('BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n$dessins');
    final c = ajoute('<< /Length ${contenu.length} >>', contenu);
    final parent = objets.length + 2;
    final page = ajoute('<< /Type /Page /Parent $parent 0 R '
        '/MediaBox [0 0 600 850] /Resources << /Font << /F1 $f1 0 R >> '
        '/XObject << $xobjets >> >> /Contents $c 0 R >>');
    ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
    objets[0] = '<< /Type /Catalog /Pages $parent 0 R >>';
    final (code, _) = _travail(pdfObjets(objets, flux));
    expect(code, pdfRefusalType3CitesResource);
  });
}
