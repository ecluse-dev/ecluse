import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-530 (décision 103) : police Type3 choisie par un état graphique
/// (`/G0 gs`, avec `/Font [T3 12]` dans l'`/ExtGState`) dont un glyphe cite
/// une ressource.
///
/// Sur `main` (9ba5dbe, compte rendu de l'agent C sur #882 ; sonde de #859,
/// « T3 posée par `gs` ») : la même Type3, dont le glyphe affiche du texte
/// avec `/F1`, faisait refuser le document `type3_ressource_citee` quand la
/// page la choisissait par `Tf`, mais le document était **accepté** quand
/// elle la choisissait par `gs`, et le texte du glyphe était absent : perte
/// silencieuse. La règle P2-498 ne jugeait que les polices nommées dans
/// `/Font` des ressources. Règle qui n'ajoute que des refus.
///
/// Contenu synthétique : noms et textes inventés.

const _phrase = 'Ligne de texte synthetique pour la page';
const _profond = 'Patient VALQUIN Norbert';
const _motif = 'type3_ressource_citee';

/// Constructeur : le catalogue est l'objet 1, posé par [_page].
final class _Pdf {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];

  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  int ajouteFlux(String extra, String contenu) {
    final o = latin1.encode(contenu);
    return ajoute('<< $extra /Length ${o.length} >>', o);
  }

  int helvetica() => ajoute('<< /Type /Font /Subtype /Type1 '
      '/BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');

  /// Police Type3 d'un glyphe `a` de procédure [glyphe], sans `/Resources`.
  int type3(String glyphe) {
    final g = ajouteFlux('', glyphe);
    return ajoute('<< /Type /Font /Subtype /Type3 '
        '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
        '/CharProcs << /a $g 0 R >> '
        '/Encoding << /Type /Encoding /Differences [97 /a] >> '
        '/FirstChar 97 /LastChar 97 /Widths [1000] >>');
  }

  /// État graphique qui choisit [police] en corps 12.
  int etat(int police) =>
      ajoute('<< /Type /ExtGState /Font [$police 0 R 12] >>');
}

/// Page qui affiche [_phrase] avec /F1, puis [contenu], avec [ressources]
/// (la police /F1 de la page est ajoutée).
Uint8List _page(_Pdf pdf, String contenu, String ressources) {
  final f1 = pdf.helvetica();
  final c =
      pdf.ajouteFlux('', 'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n$contenu\n');
  final pages = pdf.objets.length + 2;
  final page = pdf.ajoute('<< /Type /Page /Parent $pages 0 R '
      '/MediaBox [0 0 600 850] /Resources << /Font << /F1 $f1 0 R >> '
      '$ressources >> /Contents $c 0 R >>');
  pdf.ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
  pdf.objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
  return pdfObjets(pdf.objets, pdf.flux);
}

/// Glyphe qui affiche du texte avec la police de la page (cite `Tf`).
const _glypheCite = '1000 0 d0 BT /F1 12 Tf 0 0 Td ($_profond) Tj ET';

/// Glyphe qui ne cite rien : un carré plein.
const _glypheSain = '1000 0 d0 0 0 1000 1000 re f';

/// La Type3 est choisie par `/G0 gs`, puis un glyphe est affiché.
const _afficheParGs = '/G0 gs BT 40 600 Td (a) Tj ET';

/// Témoin : Type3 choisie par `gs` dans le contenu de la page.
Uint8List _temoinPage(String glyphe) {
  final pdf = _Pdf();
  final g0 = pdf.etat(pdf.type3(glyphe));
  return _page(pdf, _afficheParGs, '/ExtGState << /G0 $g0 0 R >>');
}

/// Variante : la Type3 est choisie par `gs` dans un formulaire dessiné.
Uint8List _temoinFormulaire(String glyphe) {
  final pdf = _Pdf();
  final g0 = pdf.etat(pdf.type3(glyphe));
  final form = pdf.ajouteFlux(
      '/Type /XObject /Subtype /Form /BBox [0 0 600 850] '
      '/Resources << /ExtGState << /G0 $g0 0 R >> >>',
      _afficheParGs);
  return _page(pdf, 'q /X0 Do Q', '/XObject << /X0 $form 0 R >>');
}

/// Contrôle : la même Type3 choisie par `Tf` (refus de P2-498 sur `main`).
Uint8List _parTf(String glyphe) {
  final pdf = _Pdf();
  final t3 = pdf.type3(glyphe);
  final f1 = pdf.helvetica();
  final c = pdf.ajouteFlux('',
      'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\nBT /T3 12 Tf 40 600 Td (a) Tj ET\n');
  final pages = pdf.objets.length + 2;
  final page = pdf.ajoute('<< /Type /Page /Parent $pages 0 R '
      '/MediaBox [0 0 600 850] /Resources << /Font << /F1 $f1 0 R '
      '/T3 $t3 0 R >> >> /Contents $c 0 R >>');
  pdf.ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
  pdf.objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
  return pdfObjets(pdf.objets, pdf.flux);
}

/// État graphique à Type3 déclaré dans les ressources, jamais cité par le
/// contenu : la règle ne juge que ce qu'un contenu lu cite.
Uint8List _etatNonCite(String glyphe) {
  final pdf = _Pdf();
  final g0 = pdf.etat(pdf.type3(glyphe));
  return _page(pdf, '', '/ExtGState << /G0 $g0 0 R >>');
}

String _lu(Uint8List pdf) => switch (ingestPdf(pdf)) {
      IngestRefused(:final code) => code ?? 'refus sans motif',
      IngestedText(:final text) => 'texte:$text',
    };

void main() {
  group('témoin de #882 : Type3 qui cite une ressource, choisie par gs', () {
    test('dans le contenu de la page : refus avec motif', () {
      expect(_lu(_temoinPage(_glypheCite)), _motif);
    });

    test('dans un formulaire dessiné : refus avec motif', () {
      expect(_lu(_temoinFormulaire(_glypheCite)), _motif);
    });

    test('contrôle : choisie par Tf, refus comme sur main', () {
      expect(_lu(_parTf(_glypheCite)), _motif);
    });
  });

  group('lu comme sur main', () {
    // Valeurs relevées sur `main` (fd1e135) avant la correction : la
    // bibliothèque n'applique pas l'entrée `/Font` d'un état graphique, le
    // code affiché après `gs` est lu avec la police /F1 de la page (« a »).
    test('Type3 sans citation choisie par gs (page)', () {
      expect(_lu(_temoinPage(_glypheSain)), 'texte:$_phrase\na');
    });

    test('Type3 sans citation choisie par gs (formulaire)', () {
      expect(_lu(_temoinFormulaire(_glypheSain)), 'texte:$_phrase\na');
    });

    test('état graphique à Type3 qui cite, jamais cité par le contenu', () {
      expect(_lu(_etatNonCite(_glypheCite)), 'texte:$_phrase');
    });
  });

  test('Type3 choisie par gs dans 200 formulaires : jugée une fois', () {
    final pdf = _Pdf();
    final g0 = pdf.etat(pdf.type3(_glypheSain));
    final xobjets = StringBuffer();
    final dessins = StringBuffer();
    for (var i = 0; i < 200; i++) {
      final x = pdf.ajouteFlux(
          '/Type /XObject /Subtype /Form /BBox [0 0 600 850] '
          '/Resources << /ExtGState << /G0 $g0 0 R >> >>',
          _afficheParGs);
      xobjets.write(' /X$i $x 0 R');
      dessins.write('/X$i Do\n');
    }
    final work = PdfMeasureWork();
    final r = ingestPdf(_page(pdf, '$dessins', '/XObject << $xobjets >>'),
        source: PdfGraphicsTextSource(work: work));
    expect(r, isA<IngestedText>());
    expect(work.type3ProcsJudged, lessThanOrEqualTo(1));
  });
}
