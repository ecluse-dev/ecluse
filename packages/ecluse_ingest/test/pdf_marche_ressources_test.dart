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

/// Police Type3 à un glyphe (« a ») de procédure [procedure], avec
/// `/Resources` [ressources] (aucune si `null`).
int _policeType3(_Pdf pdf, String procedure, {String? ressources}) {
  final glyphe = pdf.ajouteFlux('', latin1.encode('1000 0 d0 $procedure\n'));
  return pdf.ajoute('<< /Type /Font /Subtype /Type3 '
      '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
      '/CharProcs << /a $glyphe 0 R >> '
      '/Encoding << /Type /Encoding /Differences [97 /a] >> '
      '/FirstChar 97 /LastChar 97 /Widths [1000] '
      '${ressources == null ? '' : '/Resources $ressources '}>>');
}

const _trait = '0 0 m 1 1 l S';

/// Page **sans formulaire** qui dessine un glyphe de chacune de [n] polices
/// Type3 sans `/Resources` (P2-484 : refusée dès 9 polices).
Uint8List _type3Plates(int n, {int formulaires = 0}) {
  final pdf = _nouveau();
  final f1 = pdf.police();
  final polices = [for (var i = 0; i < n; i++) _policeType3(pdf, _trait)];
  final plats = [
    for (var i = 0; i < formulaires; i++)
      pdf.ajouteFlux('/Type /XObject /Subtype /Form /BBox [0 0 9 9]',
          latin1.encode('q $_trait Q\n'))
  ];
  return _page(
      pdf,
      'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n'
          '${[for (var i = 0; i < n; i++) 'BT /T$i 1 Tf (a) Tj ET\n'].join()}'
          '${[for (var i = 0; i < formulaires; i++) '/Fm$i Do\n'].join()}',
      '<< /Font << /F1 $f1 0 R '
          '${[
        for (var i = 0; i < n; i++) '/T$i ${polices[i]} 0 R'
      ].join(' ')} >> '
          '/XObject << '
          '${[
        for (var i = 0; i < formulaires; i++) '/Fm$i ${plats[i]} 0 R'
      ].join(' ')}'
          ' >> >>');
}

/// Chaîne de [niveaux] formulaires ; les niveaux [parNiveau] (tous si vrai,
/// le dernier seulement sinon) dessinent un glyphe d'une Type3 de procédure
/// [procedure], à ressources [ressources]. [surLaPage] : la page aussi.
/// [dessinee] faux : la chaîne est déclarée par la page, jamais dessinée.
Uint8List _formulairesType3(int niveaux,
    {bool parNiveau = true,
    bool dansFormulaires = true,
    bool surLaPage = false,
    bool dessinee = true,
    String procedure = _trait,
    String? ressources}) {
  final pdf = _nouveau();
  final f1 = pdf.police();
  final r = ressources?.replaceAll('F1REF', '$f1 0 R');
  int? suivant;
  for (var n = niveaux; n >= 1; n--) {
    final t = dansFormulaires && (parNiveau || n == niveaux)
        ? _policeType3(pdf, procedure, ressources: r)
        : null;
    suivant = pdf.ajouteFlux(
        '/Type /XObject /Subtype /Form /BBox [0 0 600 850] /Resources << '
        '/Font << /F9 $f1 0 R ${t == null ? '' : '/T3 $t 0 R'} >> '
        '${suivant == null ? '' : '/XObject << /Fm $suivant 0 R >>'} >>',
        latin1.encode('${t == null ? '' : 'BT /T3 1 Tf (a) Tj ET\n'}'
            '${suivant == null ? 'BT /F9 12 Tf 40 400 Td ($_phraseImbriquee) Tj ET\n' : 'q /Fm Do Q\n'}'));
  }
  final tp = surLaPage ? _policeType3(pdf, procedure) : null;
  return _page(
      pdf,
      'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n'
          '${tp == null ? '' : 'BT /T3 1 Tf (a) Tj ET\n'}'
          '${dessinee ? 'q /Fm Do Q\n' : ''}',
      '<< /Font << /F1 $f1 0 R ${tp == null ? '' : '/T3 $tp 0 R'} >> '
          '/XObject << /Fm $suivant 0 R >> >>');
}

/// [n] polices Type3 sans `/Resources` qui se dessinent l'une l'autre (T0
/// dessine T1, …) ; la dernière affiche du texte (police en P1 si [p1]).
/// Une imbrication réelle : la bibliothèque ne lit pas au-delà de 16.
Uint8List _type3EnChaine(int n, {bool p1 = false}) {
  final pdf = _nouveau();
  final f1 = pdf.police();
  final f9 = pdf.police(p1: p1);
  final polices = [
    for (var i = 0; i < n; i++)
      _policeType3(
          pdf,
          i == n - 1
              ? 'BT /F9 1000 Tf ($_phraseImbriquee) Tj ET'
              : 'BT /T${i + 1} 1000 Tf (a) Tj ET')
  ];
  return _page(
      pdf,
      'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\nBT /T0 12 Tf 40 600 Td (a) Tj ET\n',
      '<< /Font << /F1 $f1 0 R /F9 $f9 0 R '
          '${[
        for (var i = 0; i < n; i++) '/T$i ${polices[i]} 0 R'
      ].join(' ')} >> >>');
}

/// Type3 sans `/Resources` dont la procédure dessine une chaîne de
/// [niveaux] formulaires déclarée par la page.
Uint8List _type3VersFormulaires(int niveaux) {
  final pdf = _nouveau();
  final f1 = pdf.police();
  int? suivant;
  for (var n = niveaux; n >= 1; n--) {
    suivant = pdf.ajouteFlux(
        '/Type /XObject /Subtype /Form /BBox [0 0 600 850] /Resources << '
        '/Font << /F9 $f1 0 R >> '
        '${suivant == null ? '' : '/XObject << /Fm $suivant 0 R >>'} >>',
        latin1.encode(suivant == null
            ? 'BT /F9 12 Tf ($_phraseImbriquee) Tj ET\n'
            : 'q /Fm Do Q\n'));
  }
  final t = _policeType3(pdf, 'q /Fm Do Q');
  return _page(
      pdf,
      'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\nBT /T3 12 Tf 40 600 Td (a) Tj ET\n',
      '<< /Font << /F1 $f1 0 R /T3 $t 0 R >> /XObject << /Fm $suivant 0 R >> >>');
}

/// Chaîne de [n] polices Type3 (T0 dessine T1, …, la dernière affiche
/// [_phraseImbriquee]), avec les variantes de la sonde sur #845.
///
/// - [communes] : les polices partagent un même `/Resources` propre ; sinon
///   elles n'en ont pas et empruntent celles de leur appelant ;
/// - [nommees] : polices que la page nomme, sans rien dessiner, avant de
///   dessiner T0 (l'ordre dans lequel la marche les rencontre) ;
/// - [dessinees] : la page dessine un glyphe de ces polices au lieu de T0 ;
/// - [formulaire] : la chaîne est dessinée depuis un formulaire ;
/// - [retour] : la dernière police cite aussi la police de ce rang (cycle) ;
/// - [boucle] : cycle de deux polices, B0 et B1, dont chacune cite T0.
Uint8List _chaineType3(int n,
    {bool communes = false,
    List<int> nommees = const [],
    List<int> dessinees = const [0],
    bool formulaire = false,
    int? retour,
    bool boucle = false}) {
  final pdf = _nouveau();
  final f1 = pdf.police();
  final f9 = pdf.police();
  final partagees = pdf.ajoute('');
  final ressources = communes ? '$partagees 0 R' : null;
  final polices = [
    for (var i = 0; i < n; i++)
      _policeType3(
          pdf,
          i == n - 1
              ? 'BT /F9 1000 Tf ($_phraseImbriquee) Tj '
                  '${retour == null ? '' : '/T$retour 1000 Tf (a) Tj '}ET'
              : 'BT /T${i + 1} 1000 Tf (a) Tj ET',
          ressources: ressources)
  ];
  final b = [
    if (boucle)
      for (var i = 0; i < 2; i++)
        _policeType3(pdf, 'BT /B${1 - i} 1000 Tf (a) Tj /T0 1000 Tf (a) Tj ET',
            ressources: ressources)
  ];
  final dict = '<< /Font << /F1 $f1 0 R /F9 $f9 0 R '
      '${[for (var i = 0; i < n; i++) '/T$i ${polices[i]} 0 R'].join(' ')} '
      '${[for (var i = 0; i < b.length; i++) '/B$i ${b[i]} 0 R'].join(' ')}'
      ' >> >>';
  pdf.objets[partagees - 1] = dict;
  final dessin = 'BT ${[for (final i in nommees) '/T$i 1 Tf '].join()}ET\n'
      '${boucle ? 'BT /B0 12 Tf (a) Tj /B1 12 Tf (a) Tj ET\n' : ''}'
      '${[
    for (final i in dessinees) 'BT /T$i 12 Tf 40 600 Td (a) Tj ET\n'
  ].join()}';
  if (!formulaire) {
    return _page(pdf, 'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n$dessin',
        '$partagees 0 R');
  }
  final fm = pdf.ajouteFlux(
      '/Type /XObject /Subtype /Form /BBox [0 0 600 850] '
      '/Resources $partagees 0 R',
      latin1.encode(dessin));
  return _page(pdf, 'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\nq /Fm Do Q\n',
      '<< /Font << /F1 $f1 0 R >> /XObject << /Fm $fm 0 R >> >>');
}

/// Chaîne de [n] formulaires, tous nommés par la page du plus profond au
/// moins profond avant que le premier ne soit dessiné.
Uint8List _formulairesNommesAlEnvers(int n) {
  final pdf = _nouveau();
  final f1 = pdf.police();
  final refs = <int>[];
  int? suivant;
  for (var i = n; i >= 1; i--) {
    suivant = pdf.ajouteFlux(
        '/Type /XObject /Subtype /Form /BBox [0 0 600 850] /Resources << '
        '/Font << /F9 $f1 0 R >> '
        '${suivant == null ? '' : '/XObject << /Fm $suivant 0 R >>'} >>',
        latin1.encode(suivant == null
            ? 'BT /F9 12 Tf ($_phraseImbriquee) Tj ET\n'
            : 'q /Fm Do Q\n'));
    refs.add(suivant);
  }
  return _page(
      pdf,
      'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n'
          '${[for (var i = 0; i < n - 1; i++) '/Fm$i /Perceptual ri\n'].join()}'
          'q /Fm${n - 1} Do Q\n',
      '<< /Font << /F1 $f1 0 R >> /XObject << '
          '${[for (var i = 0; i < n; i++) '/Fm$i ${refs[i]} 0 R'].join(' ')}'
          ' >> >>');
}

/// Témoin de coût de la sonde sur #845 : [pages] pages qui dessinent chacune
/// [formulaires] formulaires, à ressources propres citant [polices] polices
/// Type3 ; 200 glyphes communs, qui nomment chacun [noms] noms distincts. Les
/// polices ont un `/Resources` vide si [vides], aucun sinon.
Uint8List _glyphesAuxNomsNombreux(
    {int pages = 1,
    int formulaires = 200,
    int noms = 100,
    required int polices,
    bool vides = false}) {
  final pdf = _nouveau();
  final f1 = pdf.police();
  final glyphes = [
    for (var g = 0; g < 200; g++)
      pdf.ajouteFlux(
          '',
          latin1.encode('1000 0 d0 $_trait '
              '${[for (var k = 0; k < noms; k++) '/N${g * noms + k}'].join()}'))
  ];
  final procs =
      [for (var g = 0; g < 200; g++) '/g$g ${glyphes[g]} 0 R'].join(' ');
  final ids = [
    for (var i = 0; i < polices; i++)
      pdf.ajoute('<< /Type /Font /Subtype /Type3 '
          '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
          '/CharProcs << $procs >> '
          '/Encoding << /Type /Encoding /Differences [97 /g0] >> '
          '/FirstChar 97 /LastChar 97 /Widths [1000] '
          '${vides ? '/Resources << >> ' : ''}>>')
  ];
  final fonts =
      [for (var i = 0; i < polices; i++) '/T$i ${ids[i]} 0 R'].join(' ');
  final dessin =
      [for (var i = 0; i < polices; i++) 'BT /T$i 1 Tf (a) Tj ET\n'].join();
  final fms = [
    for (var i = 0; i < formulaires; i++)
      pdf.ajouteFlux(
          '/Type /XObject /Subtype /Form /BBox [0 0 9 9] '
          '/Resources << /Font << $fonts >> >>',
          latin1.encode(dessin))
  ];
  final c = pdf.ajouteFlux(
      '',
      latin1.encode('BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n$dessin'
          '${[for (var i = 0; i < formulaires; i++) '/Fm$i Do\n'].join()}'));
  final racine = pdf.objets.length + pages + 1;
  final kids = [
    for (var p = 0; p < pages; p++)
      pdf.ajoute('<< /Type /Page /Parent $racine 0 R '
          '/MediaBox [0 0 600 850] /Contents $c 0 R /Resources << '
          '/Font << /F1 $f1 0 R $fonts >> /XObject << '
          '${[
        for (var i = 0; i < formulaires; i++) '/Fm$i ${fms[i]} 0 R'
      ].join(' ')} >> >> >>')
  ];
  pdf.ajoute('<< /Type /Pages /Kids [${kids.map((k) => '$k 0 R').join(' ')}] '
      '/Count $pages >>');
  pdf.objets[0] = '<< /Type /Catalog /Pages $racine 0 R >>';
  return pdfObjets(pdf.objets, pdf.flux);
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
      ('police Type3', _type3(), 'texte:$_phrase\nx a'),
    ]) {
      test(nom, () async {
        final (code, _) = await ingestionSousDelai(pdf);
        expect(code, attendu);
      });
    }
  });

  // P2-484 (sonde sur #834) : une police Type3 sans `/Resources` emprunte
  // celles de son appelant. La marche y prenait tout pour dessiné, un niveau
  // plus bas : N polices sur une page plate comptaient pour N niveaux.
  group('P2-484 : Type3 sans ressources, huit niveaux réels au plus : lue', () {
    const complet = '$_phrase|$_phraseImbriquee';
    for (final (nom, pdf, attendus) in [
      for (final n in [8, 9, 12, 30])
        ('$n polices sur une page plate', _type3Plates(n), _phrase),
      (
        '400 polices et 400 formulaires plats',
        _type3Plates(400, formulaires: 400),
        _phrase
      ),
      (
        'sur la page, plus 8 niveaux de formulaires',
        _formulairesType3(8, dansFormulaires: false, surLaPage: true),
        complet
      ),
      for (final n in [5, 6, 7, 8])
        ('une par niveau, $n niveaux', _formulairesType3(n), complet),
      (
        '8 niveaux, la dernière avec une police inutilisée',
        _formulairesType3(8,
            parNiveau: false, ressources: '<< /Font << /F7 F1REF >> >>'),
        complet
      ),
      (
        'sur la page, 9 niveaux déclarés jamais dessinés',
        _formulairesType3(9,
            dansFormulaires: false, surLaPage: true, dessinee: false),
        _phrase
      ),
      // La bibliothèque exécute les glyphes d'une Type3 sans `/Resources`
      // avec des ressources vides : ce qu'ils citent chez leur appelant
      // n'est pas lu, sur `main` comme ici. Seul le refus est vérifié.
      ('7 niveaux dessinés par un glyphe', _type3VersFormulaires(7), _phrase),
      ('3 polices en chaîne', _type3EnChaine(3), _phrase),
    ]) {
      test(nom, () async {
        final (code, _) = await ingestionSousDelai(pdf);
        expect(code, startsWith('texte:'));
        for (final a in attendus.split('|')) {
          expect(code, contains(a));
        }
      });
    }
  });

  group('P2-484 : plus de huit niveaux réels, refus gardé', () {
    for (final (nom, pdf, motif) in [
      (
        'Type3 sur la page et 9 niveaux de formulaires',
        _formulairesType3(9, dansFormulaires: false, surLaPage: true),
        _motifImbrication
      ),
      (
        'une Type3 par niveau, 9 niveaux',
        _formulairesType3(9),
        _motifImbrication
      ),
      (
        '9 niveaux dessinés par un glyphe',
        _type3VersFormulaires(9),
        _motifImbrication
      ),
      (
        // Niveaux réels : le glyphe (1), puis 8 formulaires.
        '8 niveaux dessinés par un glyphe',
        _type3VersFormulaires(8),
        _motifImbrication
      ),
      (
        // Texte affiché par un glyphe sans `/Resources` : la bibliothèque n'a
        // pas la police qu'il cite, rien ne dit qu'elle le lit bien.
        'une par niveau, 8 niveaux, glyphes de texte (police empruntée)',
        _formulairesType3(8, procedure: 'BT /F9 1 Tf (x) Tj ET'),
        _motifImbrication
      ),
      ('12 polices en chaîne', _type3EnChaine(12), _motifImbrication),
      ('20 polices en chaîne', _type3EnChaine(20), _motifImbrication),
      (
        'P1 au bout de 3 polices en chaîne',
        _type3EnChaine(3, p1: true),
        pdfRefusalUnsupportedFilter
      ),
    ]) {
      test(nom, () async {
        final (code, _) = await ingestionSousDelai(pdf);
        expect(code, motif);
      });
    }
  });

  // Sonde sur #845 : le niveau d'une police dépendait de l'ordre dans lequel
  // la marche rencontrait les noms, et la dernière police d'une chaîne ne
  // comptait pas. Refusées sur la base, ces chaînes étaient lues sans leur
  // texte profond, et sans avertissement.
  group('P2-484 : chaîne de plus de huit Type3, refus quel que soit l\'ordre',
      () {
    List<int> envers(int n, [int pas = 1]) =>
        [for (var i = n - 1; i >= 1; i -= pas) i];
    for (final communes in [false, true]) {
      final r = communes ? '/Resources commun' : 'sans /Resources';
      for (final (nom, pdf) in [
        for (final n in [9, 12, 17, 20]) ...[
          ('$n polices, ordre normal', _chaineType3(n, communes: communes)),
          (
            '$n polices nommées à l\'envers',
            _chaineType3(n, communes: communes, nommees: envers(n))
          ),
          (
            '$n polices, une sur deux nommée à l\'envers',
            _chaineType3(n, communes: communes, nommees: envers(n, 2))
          ),
          (
            '$n polices dessinées à l\'envers',
            _chaineType3(n, communes: communes, dessinees: [...envers(n), 0])
          ),
        ],
        for (final n in [8, 12]) ...[
          (
            '$n polices depuis un formulaire',
            _chaineType3(n, communes: communes, formulaire: true)
          ),
          (
            '$n polices depuis un formulaire, nommées à l\'envers',
            _chaineType3(n,
                communes: communes, formulaire: true, nommees: envers(n))
          ),
        ],
        (
          'cycle de 9 polices',
          _chaineType3(9, communes: communes, retour: 0, nommees: envers(9))
        ),
        (
          'cycle de 2 polices, puis 7 en chaîne',
          _chaineType3(7, communes: communes, boucle: true)
        ),
      ]) {
        test('$r : $nom', () async {
          final (code, duree) = await ingestionSousDelai(pdf);
          expect(code, _motifImbrication);
          expect(duree, lessThan(uneSeconde));
        });
      }
    }
    // Lu en entier sur `main` (la bibliothèque lit jusqu'à 16 niveaux) : la
    // reprise 1 le refusait, la reprise 2 le lit de nouveau.
    test('12 formulaires nommés à l\'envers : lus, comme sur main', () async {
      final (code, _) =
          await ingestionSousDelai(_formulairesNommesAlEnvers(12));
      expect(code, 'texte:$_phrase\n$_phraseImbriquee');
    });
  });

  group('P2-484 : huit niveaux au plus, lue quel que soit l\'ordre', () {
    for (final (nom, pdf) in [
      for (final n in [2, 8]) ...[
        ('$n polices', _chaineType3(n, communes: true)),
        (
          '$n polices nommées à l\'envers',
          _chaineType3(n,
              communes: true, nommees: [for (var i = n - 1; i >= 1; i--) i])
        ),
      ],
      (
        '7 polices depuis un formulaire',
        _chaineType3(7, communes: true, formulaire: true)
      ),
      ('cycle de 3 polices', _chaineType3(3, communes: true, retour: 0)),
      (
        'cycle de 2 polices, puis 6 en chaîne',
        _chaineType3(6, communes: true, boucle: true)
      ),
      ('8 formulaires nommés à l\'envers', _formulairesNommesAlEnvers(8)),
    ]) {
      test(nom, () async {
        final (code, _) = await ingestionSousDelai(pdf);
        expect(code, startsWith('texte:$_phrase'));
        // Dans un cercle de polices, la bibliothèque ne lit pas le texte
        // profond, sur `main` comme ici : seul le refus est vérifié.
        if (!nom.startsWith('cycle de 2')) {
          expect(code, contains(_phraseImbriquee));
        }
      });
    }
  });

  // Au-delà de 256 noms par glyphe, la police passait pour tout citer.
  test('P2-484 : glyphes de 300 noms sur des contenus plats, lus', () async {
    final (code, _) = await ingestionSousDelai(
        _glyphesAuxNomsNombreux(polices: 6, formulaires: 20, noms: 300));
    expect(code, startsWith('texte:$_phrase'));
  });

  // Le relevé des noms des glyphes était recopié à chaque glyphe, pour
  // chaque couple (police, ressources) et chaque page : 51 s pour 276 Ko.
  group('P2-484 : coût du relevé des noms des glyphes', () {
    for (final (nom, pdf) in [
      ('200 formulaires, 6 polices', _glyphesAuxNomsNombreux(polices: 6)),
      (
        '50 pages, 20 polices à /Resources vide',
        _glyphesAuxNomsNombreux(
            pages: 50, formulaires: 0, polices: 20, vides: true)
      ),
      (
        '50 pages, 7 polices sans /Resources',
        _glyphesAuxNomsNombreux(pages: 50, formulaires: 0, polices: 7)
      ),
    ]) {
      test(nom, () async {
        final (code, duree) = await ingestionSousDelai(pdf);
        expect(code, startsWith('texte:$_phrase'));
        expect(duree, lessThan(const Duration(seconds: 2)));
      });
    }
  });
}
