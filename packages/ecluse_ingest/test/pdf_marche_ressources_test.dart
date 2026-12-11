import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-466 : flux décodés par la bibliothèque hors de la marche des
/// ressources mesurées (P2-430, P2-455, P2-459, P2-465).
///
/// Sonde sur #808 (2e passage). Ces cas bouclaient sur `main`, sans motif :
/// - H05b et H07 : un prédicteur TIFF `/Predictor 2 /Colors 0` (P1) sur la
///   `/ToUnicode` d'une police citée au 9e ou au 10e niveau de formulaires :
///   la mesure s'arrêtait en silence au-delà de 8 niveaux ;
/// - H09 : police citée par un motif de pavage (`/PatternType 1`) ;
/// - H11 : police citée par les `/CharProcs` d'une police Type3.
///
/// Décision du mainteneur (9 décembre 2026) : au-delà de 8 niveaux
/// d'imbrication, le PDF est refusé avec un motif fixe,
/// `imbrication_excessive`. Un refus voulu, pas une régression.
///
/// Chaque cas s'exécute dans un isolat tué après un délai explicite
/// ([ingestionSousDelai]) : sur un arbre qui boucle, le test échoue par
/// dépassement, il ne bloque jamais la CI. Contenu synthétique.

const _phrase = 'Ligne de texte synthetique pour la page';
const _phraseImbriquee = 'Texte synthetique du niveau le plus profond';

/// Motif fixe du refus d'imbrication (décision du 9 décembre 2026).
const _motifImbrication = 'imbrication_excessive';

const _p1 = '/Filter /FlateDecode /DecodeParms << /Predictor 2 /Colors 0 >>';

/// CMap `/ToUnicode` identité sur l'ASCII imprimable, codes d'un octet.
final List<int> _cmap = latin1.encode('''
/CIDInit /ProcSet findresource begin
12 dict begin
begincmap
/CMapName /Synthetique def
/CMapType 2 def
1 begincodespacerange
<00> <FF>
endcodespacerange
1 beginbfrange
<20> <7E> <0020>
endbfrange
endcmap
CMapName currentdict /CMap defineresource pop
end
end
''');

/// Constructeur de PDF : objets numérotés dans l'ordre d'ajout, à partir de
/// 1 (le catalogue).
final class _Pdf {
  final objets = <String>[];
  final flux = <List<int>?>[];

  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  /// Flux de dictionnaire [extra] (sans `/Length`).
  int ajouteFlux(String extra, List<int> octets) =>
      ajoute('<< $extra /Length ${octets.length} >>', octets);

  /// Police Type1 standard avec sa table `/ToUnicode`, en P1 si [p1].
  int police({bool p1 = false}) {
    final table =
        p1 ? ajouteFlux(_p1, zlibOctets(_cmap)) : ajouteFlux('', _cmap);
    return ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
        '/Encoding /WinAnsiEncoding /ToUnicode $table 0 R >>');
  }
}

/// PDF d'une page : catalogue, pages, page de contenu [contenu] et de
/// ressources [ressources], ajoutés après les objets de [pdf] (qui doit
/// avoir réservé l'objet 1 au catalogue).
Uint8List _page(_Pdf pdf, String contenu, String ressources) {
  final c = pdf.ajouteFlux('', latin1.encode(contenu));
  final pages = pdf.objets.length + 2;
  final page = pdf.ajoute('<< /Type /Page /Parent $pages 0 R '
      '/MediaBox [0 0 600 850] /Resources $ressources /Contents $c 0 R >>');
  pdf.ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
  pdf.objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
  return pdfObjets(pdf.objets, pdf.flux);
}

_Pdf _nouveau() => _Pdf()..ajoute('<< >>');

/// Page qui affiche [_phrase] et dessine une chaîne de [niveaux]
/// formulaires imbriqués ; le dernier affiche [_phraseImbriquee] avec une
/// police dont la `/ToUnicode` est en P1 si [p1].
Uint8List _formulaires(int niveaux, {bool p1 = false}) {
  final pdf = _nouveau();
  final f1 = pdf.police();
  final profonde = pdf.police(p1: p1);
  var suivant = pdf.ajouteFlux(
      '/Type /XObject /Subtype /Form /BBox [0 0 600 850] '
      '/Resources << /Font << /F9 $profonde 0 R >> >>',
      latin1.encode('BT /F9 12 Tf 40 400 Td ($_phraseImbriquee) Tj ET\n'));
  for (var n = niveaux - 1; n >= 1; n--) {
    suivant = pdf.ajouteFlux(
        '/Type /XObject /Subtype /Form /BBox [0 0 600 850] '
        '/Resources << /XObject << /Fm $suivant 0 R >> >>',
        latin1.encode('q /Fm Do Q\n'));
  }
  return _page(pdf, 'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\nq /Fm Do Q\n',
      '<< /Font << /F1 $f1 0 R >> /XObject << /Fm $suivant 0 R >> >>');
}

/// Page qui affiche [_phrase] et remplit un rectangle avec un motif de
/// pavage dont le contenu affiche [_phraseImbriquee] (police en P1 si [p1]).
Uint8List _motif({bool p1 = false}) {
  final pdf = _nouveau();
  final f1 = pdf.police();
  final profonde = pdf.police(p1: p1);
  final motif = pdf.ajouteFlux(
      '/Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 '
      '/BBox [0 0 600 850] /XStep 600 /YStep 850 '
      '/Resources << /Font << /F9 $profonde 0 R >> >>',
      latin1.encode('BT /F9 12 Tf 40 400 Td ($_phraseImbriquee) Tj ET\n'));
  return _page(
      pdf,
      'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n'
          '/Pattern cs /Pm scn 0 0 600 300 re f\n',
      '<< /Font << /F1 $f1 0 R >> /Pattern << /Pm $motif 0 R >> >>');
}

/// Page qui affiche [_phrase] puis un glyphe d'une police Type3 dont la
/// procédure affiche du texte avec une police (en P1 si [p1]).
Uint8List _type3({bool p1 = false}) {
  final pdf = _nouveau();
  final f1 = pdf.police();
  final profonde = pdf.police(p1: p1);
  final glyphe = pdf.ajouteFlux(
      '', latin1.encode('1000 0 d0 BT /F9 12 Tf 0 0 Td (x) Tj ET\n'));
  final t3 = pdf.ajoute('<< /Type /Font /Subtype /Type3 '
      '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
      '/CharProcs << /a $glyphe 0 R >> '
      '/Encoding << /Type /Encoding /Differences [97 /a] >> '
      '/FirstChar 97 /LastChar 97 /Widths [1000] '
      '/Resources << /Font << /F9 $profonde 0 R >> >> >>');
  return _page(
      pdf,
      'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n'
          'BT /T3 12 Tf 40 600 Td (a) Tj ET\n',
      '<< /Font << /F1 $f1 0 R /T3 $t3 0 R >> >>');
}

/// Police Type3 qui se cite elle-même dans ses ressources (`/T3`) : la
/// marche ne doit pas boucler.
Uint8List _type3AutoCite() {
  final pdf = _nouveau();
  final f1 = pdf.police();
  final glyphe = pdf.ajouteFlux('', latin1.encode('1000 0 d0 0 0 m 1 1 l S\n'));
  final t3 = pdf.objets.length + 1;
  pdf.ajoute('<< /Type /Font /Subtype /Type3 '
      '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
      '/CharProcs << /a $glyphe 0 R >> '
      '/Encoding << /Type /Encoding /Differences [97 /a] >> '
      '/FirstChar 97 /LastChar 97 /Widths [1000] '
      '/Resources << /Font << /T3 $t3 0 R >> >> >>');
  return _page(
      pdf,
      'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n'
          'BT /T3 12 Tf 40 600 Td (a) Tj ET\n',
      '<< /Font << /F1 $f1 0 R /T3 $t3 0 R >> >>');
}

void main() {
  const uneSeconde = Duration(seconds: 1);

  test('le motif d\'imbrication est stable', () {
    expect(pdfRefusalTooDeep, _motifImbrication);
  });

  test('police Type3 qui se cite elle-même : lue, sans boucler', () async {
    final (code, duree) = await ingestionSousDelai(_type3AutoCite());
    expect(code, startsWith('texte:$_phrase'));
    expect(duree, lessThan(uneSeconde));
  });

  group('cas de la sonde : refus avec motif en moins d\'une seconde', () {
    for (final (nom, pdf, motif) in [
      (
        'H05b : P1 au 9e niveau de formulaires',
        _formulaires(9, p1: true),
        _motifImbrication
      ),
      (
        'H07 : P1 au 10e niveau de formulaires',
        _formulaires(10, p1: true),
        _motifImbrication
      ),
      (
        'H09 : P1 dans un motif de pavage',
        _motif(p1: true),
        pdfRefusalUnsupportedFilter
      ),
      (
        'H11 : P1 dans les /CharProcs d\'une police Type3',
        _type3(p1: true),
        pdfRefusalUnsupportedFilter
      ),
    ]) {
      test(nom, () async {
        final (code, duree) =
            await ingestionSousDelai(pdf, delai: const Duration(seconds: 10));
        expect(code, motif);
        expect(duree, lessThan(uneSeconde));
      });
    }
  });

  // Sur `main`, ces PDF étaient acceptés sans le texte du niveau le plus
  // profond (« Ligne de texte… » seul) : la bibliothèque ne lit pas le
  // texte au-delà de 8 niveaux. Le refus remplace une perte silencieuse.
  group('imbrication au-delà de 8 niveaux : refus voulu', () {
    for (final niveaux in [9, 10, 20]) {
      test('$niveaux niveaux de formulaires, sans P1', () async {
        final (code, duree) = await ingestionSousDelai(_formulaires(niveaux));
        expect(code, _motifImbrication);
        expect(duree, lessThan(uneSeconde));
      });
    }
  });

  // Lu sur `main` (« x a ») ; refusé depuis P2-498 : le glyphe cite une
  // police (`Tf`). Écart voulu par la fiche (décision 96), listé dans la PR.
  test('police Type3 dont le glyphe affiche du texte : refus P2-498', () async {
    final (code, _) = await ingestionSousDelai(_type3());
    expect(code, pdfRefusalType3CitesResource);
  });

  // Témoins : lus comme sur `main` (relevé sur `main` avant la correction).
  group('témoins lus comme sur main', () {
    for (final (nom, pdf, attendu) in [
      for (final n in [1, 2, 8])
        (
          '$n niveaux de formulaires',
          _formulaires(n),
          'texte:$_phrase\n$_phraseImbriquee'
        ),
      (
        'motif de pavage (pavé sur trois rangs de trois)',
        _motif(),
        'texte:$_phrase\n${List.filled(3, List.filled(3, _phraseImbriquee).join(' ')).join('\n')}'
      ),
    ]) {
      test(nom, () async {
        final (code, _) = await ingestionSousDelai(pdf);
        expect(code, attendu);
      });
    }
  });
}
