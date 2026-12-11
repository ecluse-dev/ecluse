import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-498 (décision 96) : refus explicite de toute police Type3 dont une
/// procédure de glyphe cite une autre ressource (police, formulaire, motif,
/// état graphique, dégradé, espace de couleur, propriétés).
///
/// Sondes sur #834 et #845 : une procédure de glyphe qui affiche du texte
/// (`Tf`) ou dessine un formulaire (`Do`) est exécutée par la bibliothèque
/// avec des ressources qui ne sont pas toujours celles que la norme prévoit
/// (vides pour une Type3 sans `/Resources`) : le texte ainsi cité était
/// perdu sans avertissement (« perte ancienne », 23 cas au 1er passage, 35
/// au 2e). Règle qui n'ajoute que des refus : un PDF refusé sur `main` le
/// reste, avec le même motif quand `main` refusait la même page.
///
/// Contenu synthétique : noms et textes inventés.

const _phrase = 'Ligne de texte synthetique pour la page';
const _profond = 'Patient VALQUIN Norbert';
const _motif = 'type3_ressource_citee';
const _p1 = '/Filter /FlateDecode /DecodeParms << /Predictor 2 /Colors 0 >>';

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

  int helvetica({bool p1 = false}) {
    if (!p1) {
      return ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
          '/Encoding /WinAnsiEncoding >>');
    }
    final z = zlibOctets(latin1.encode('begincmap endcmap'));
    final table = ajoute('<< $_p1 /Length ${z.length} >>', z);
    return ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
        '/Encoding /WinAnsiEncoding /ToUnicode $table 0 R >>');
  }

  /// Police Type3 d'un glyphe `a` de procédure [glyphe] ; [ressources]
  /// absentes si `null`.
  int type3(String glyphe, {String? ressources}) {
    final g = ajouteFlux('', glyphe);
    final r = ressources == null ? '' : '/Resources << $ressources >>';
    return ajoute('<< /Type /Font /Subtype /Type3 '
        '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
        '/CharProcs << /a $g 0 R >> '
        '/Encoding << /Type /Encoding /Differences [97 /a] >> '
        '/FirstChar 97 /LastChar 97 /Widths [1000] $r >>');
  }
}

/// Page qui affiche [_phrase], puis [contenu], avec [ressources] (la police
/// /F1 de la page est ajoutée).
Uint8List _page(_Pdf pdf, String contenu, String ressources,
    {String polices = ''}) {
  final f1 = pdf.helvetica();
  final c =
      pdf.ajouteFlux('', 'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n$contenu\n');
  final pages = pdf.objets.length + 2;
  final page = pdf.ajoute('<< /Type /Page /Parent $pages 0 R '
      '/MediaBox [0 0 600 850] /Resources << /Font << /F1 $f1 0 R $polices >> '
      '$ressources >> /Contents $c 0 R >>');
  pdf.ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
  pdf.objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
  return pdfObjets(pdf.objets, pdf.flux);
}

const _afficheT3 = 'BT /T3 12 Tf 40 600 Td (a) Tj ET';

/// Type3 sans `/Resources` dont le glyphe affiche du texte avec la police
/// de la page.
Uint8List _sansRessourcesTexte() {
  final pdf = _Pdf();
  final t3 = pdf.type3('1000 0 d0 BT /F1 12 Tf 0 0 Td ($_profond) Tj ET');
  return _page(pdf, _afficheT3, '', polices: '/T3 $t3 0 R');
}

/// Type3 sans `/Resources` dont le glyphe dessine un formulaire de la page.
Uint8List _sansRessourcesFormulaire() {
  final pdf = _Pdf();
  final f9 = pdf.helvetica();
  final form = pdf.ajouteFlux(
      '/Type /XObject /Subtype /Form /BBox [0 0 600 850] '
          '/Resources << /Font << /F9 $f9 0 R >> >>',
      'BT /F9 12 Tf 0 0 Td ($_profond) Tj ET');
  final t3 = pdf.type3('1000 0 d0 /X0 Do');
  return _page(pdf, '$_afficheT3 q /X0 Do Q', '/XObject << /X0 $form 0 R >>',
      polices: '/T3 $t3 0 R');
}

/// Chaîne de deux Type3 sans `/Resources` : T3 dessine un glyphe de T4, qui
/// affiche du texte.
Uint8List _chaineSansRessources() {
  final pdf = _Pdf();
  final t4 = pdf.type3('1000 0 d0 BT /F1 12 Tf 0 0 Td ($_profond) Tj ET');
  final t3 = pdf.type3('1000 0 d0 BT /T4 1000 Tf (a) Tj ET');
  return _page(pdf, '$_afficheT3 BT /T4 12 Tf 40 500 Td (a) Tj ET', '',
      polices: '/T3 $t3 0 R /T4 $t4 0 R');
}

/// Type3 à `/Resources` propres : le glyphe affiche du texte avec sa police.
Uint8List _avecRessourcesTexte() {
  final pdf = _Pdf();
  final f9 = pdf.helvetica();
  final t3 = pdf.type3('1000 0 d0 BT /F9 12 Tf 0 0 Td ($_profond) Tj ET',
      ressources: '/Font << /F9 $f9 0 R >>');
  return _page(pdf, _afficheT3, '', polices: '/T3 $t3 0 R');
}

/// Glyphe qui remplit avec un motif de pavage posé par `sc` (sonde sur
/// #845, 3e passage : la bibliothèque traite `sc` comme `scn`).
Uint8List _motifParSc() {
  final pdf = _Pdf();
  final f9 = pdf.helvetica();
  final m = pdf.ajouteFlux(
      '/PatternType 1 /PaintType 1 /TilingType 1 /BBox [0 0 600 850] '
          '/XStep 600 /YStep 850 /Resources << /Font << /F9 $f9 0 R >> >>',
      'BT /F9 12 Tf 0 0 Td ($_profond) Tj ET');
  final t3 = pdf.type3('1000 0 d0 /Pattern cs /M sc 0 0 1000 1000 re f',
      ressources: '/Pattern << /M $m 0 R >>');
  return _page(pdf, _afficheT3, '', polices: '/T3 $t3 0 R');
}

/// Glyphe qui choisit une police par un état graphique (`gs`).
Uint8List _policeParGs() {
  final pdf = _Pdf();
  final f9 = pdf.helvetica();
  final t3 = pdf.type3('1000 0 d0 BT /G0 gs 0 0 Td ($_profond) Tj ET',
      ressources: '/ExtGState << /G0 << /Font [$f9 0 R 12] >> >>');
  return _page(pdf, _afficheT3, '', polices: '/T3 $t3 0 R');
}

/// Glyphe qui cite un espace de couleur des ressources (`cs`).
Uint8List _espaceCouleur() {
  final pdf = _Pdf();
  final t3 = pdf.type3('1000 0 d0 /C0 cs 0.5 sc 0 0 1000 1000 re f',
      ressources: '/ColorSpace << /C0 /DeviceRGB >>');
  return _page(pdf, _afficheT3, '', polices: '/T3 $t3 0 R');
}

/// Type3 à `/Resources` propres contenant une police dont la `/ToUnicode`
/// est en P1, chargée par `Tf` : refusée par la mesure sur `main`.
Uint8List _policePiegee() {
  final pdf = _Pdf();
  final e = pdf.helvetica(p1: true);
  final t3 =
      pdf.type3('1000 0 d0 BT /E 1 Tf ET', ressources: '/Font << /E $e 0 R >>');
  return _page(pdf, _afficheT3, '', polices: '/T3 $t3 0 R');
}

/// Neuf Type3 « plates » sans `/Resources` imbriquées (chacune dessine la
/// suivante), plus une Type3 sans `/Resources` qui affiche du texte :
/// refusé pour imbrication sur `main`.
Uint8List _neufPlatesPlusTexte() {
  final pdf = _Pdf();
  final texte = pdf.type3('1000 0 d0 BT /F1 12 Tf 0 0 Td ($_profond) Tj ET');
  var suivante = pdf.type3('1000 0 d0 0 0 1 1 re f');
  final polices = StringBuffer('/TX $texte 0 R /P0 $suivante 0 R ');
  for (var i = 1; i < 9; i++) {
    suivante = pdf.type3('1000 0 d0 0 0 1 1 re f',
        ressources: '/Font << /P0 $suivante 0 R >>');
    polices.write('/P$i $suivante 0 R ');
  }
  return _page(pdf,
      'BT /P8 12 Tf 40 600 Td (a) Tj ET BT /TX 12 Tf 40 500 Td (a) Tj ET', '',
      polices: polices.toString());
}

/// Témoins qui ne citent aucune ressource : lus comme sur `main`.
Uint8List _temoin(String glyphe, {String? ressources}) {
  final pdf = _Pdf();
  final t3 = pdf.type3(glyphe, ressources: ressources);
  return _page(pdf, _afficheT3, '', polices: '/T3 $t3 0 R');
}

/// Glyphe Flate de [traits] traits (environ 14 octets décodés par trait).
int _gros(_Pdf pdf, int traits) {
  final z = zlibOctets(latin1.encode('0 0 m 1 1 l S\n' * traits));
  return pdf.ajoute('<< /Filter /FlateDecode /Length ${z.length} >>', z);
}

/// Police Type3 de deux glyphes `a` et `b` ([charProcs]) ; [ressources]
/// éventuelles.
String _type3ab(String charProcs, [String ressources = '']) => '<< /Type /Font '
    '/Subtype /Type3 /FontBBox [0 0 1000 1000] '
    '/FontMatrix [0.001 0 0 0.001 0 0] /CharProcs << $charProcs >> '
    '/Encoding << /Type /Encoding /Differences [97 /a /b] >> '
    '/FirstChar 97 /LastChar 98 /Widths [1000 1000] $ressources >>';

/// Témoins de coût (sonde sur #859). La page affiche le glyphe `a` d'une
/// Type3 ; un glyphe `b` **jamais dessiné**, de [traits] traits en Flate,
/// est porté :
///
/// - si [jugee], par cette Type3 elle-même, nommée dans le contenu : la
///   règle P2-498 le juge ;
/// - sinon, par une seconde Type3 citée seulement par les `/Resources` de la
///   première : mesuré comme sur `main` (marche prudente), jamais jugé.
Uint8List _glypheNonDessine(int traits, {required bool jugee}) {
  final pdf = _Pdf();
  final trait = pdf.ajouteFlux('', '1000 0 d0 0 0 m 1000 1000 l S');
  final gros = _gros(pdf, traits);
  final int t3;
  if (jugee) {
    t3 = pdf.ajoute(_type3ab('/a $trait 0 R /b $gros 0 R'));
  } else {
    final t4 = pdf.ajoute(_type3ab('/a $trait 0 R /b $gros 0 R'));
    t3 = pdf.ajoute(
        _type3ab('/a $trait 0 R', '/Resources << /Font << /T4 $t4 0 R >> >>'));
  }
  return _page(pdf, _afficheT3, '', polices: '/T3 $t3 0 R');
}

/// Document de plusieurs pages : chaque page affiche [_phrase] avec /F1,
/// puis son contenu, avec ses polices.
Uint8List _pages(_Pdf pdf, List<(String contenu, String polices)> pages) {
  final f1 = pdf.helvetica();
  final parent = pdf.objets.length + 2 * pages.length + 1;
  final kids = <int>[];
  for (final (contenu, polices) in pages) {
    final c = pdf.ajouteFlux(
        '', 'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n$contenu\n');
    kids.add(pdf.ajoute('<< /Type /Page /Parent $parent 0 R '
        '/MediaBox [0 0 600 850] /Resources << /Font << /F1 $f1 0 R '
        '$polices >> >> /Contents $c 0 R >>'));
  }
  final pagesObj = pdf.ajoute('<< /Type /Pages '
      '/Kids [${kids.map((k) => '$k 0 R').join(' ')}] /Count ${kids.length} >>');
  assert(pagesObj == parent);
  pdf.objets[0] = '<< /Type /Catalog /Pages $parent 0 R >>';
  return pdfObjets(pdf.objets, pdf.flux);
}

/// Sonde sur #859 : quatre pages, une Type3 distincte par page, chacune
/// avec un glyphe `b` non dessiné de [traits] traits.
Uint8List _quatrePagesType3Distinctes(int traits) {
  final pdf = _Pdf();
  final trait = pdf.ajouteFlux('', '1000 0 d0 0 0 m 1000 1000 l S');
  final pages = <(String, String)>[];
  for (var k = 0; k < 4; k++) {
    final t =
        pdf.ajoute(_type3ab('/a $trait 0 R /b ${_gros(pdf, traits)} 0 R'));
    pages.add((_afficheT3, '/T3 $t 0 R'));
  }
  return _pages(pdf, pages);
}

/// Une Type3 T4 atteinte d'abord par la seule marche prudente (page 1 :
/// citée par les `/Resources` de T3, jamais nommée dans un contenu), puis
/// nommée dans le contenu de la page 2 : ses procédures, déjà mesurées sur
/// la page 1, sont jugées sur la page 2.
Uint8List _mesureeAvantJugee(int traits) {
  final pdf = _Pdf();
  final trait = pdf.ajouteFlux('', '1000 0 d0 0 0 m 1000 1000 l S');
  final t4 = pdf.ajoute(_type3ab('/a $trait 0 R /b ${_gros(pdf, traits)} 0 R'));
  final t3 = pdf.ajoute(
      _type3ab('/a $trait 0 R', '/Resources << /Font << /T4 $t4 0 R >> >>'));
  return _pages(pdf, [
    (_afficheT3, '/T3 $t3 0 R'),
    ('BT /T4 12 Tf 40 600 Td (a) Tj ET', '/T4 $t4 0 R'),
  ]);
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

/// Règle de coût de la fiche (« ≤ 2 × main »), en octets : le travail de
/// `main` est la mesure seule ([PdfMeasureWork.measuredBytes], code
/// inchangé) ; la règle y ajoute ses décodages et ses relectures.
void _auPlusDeuxFoisMain(PdfMeasureWork w) {
  final total = w.measuredBytes + w.ruleDecodedBytes + w.scannedBytes;
  expect(total, lessThanOrEqualTo(2 * w.measuredBytes),
      reason: 'mesure ${w.measuredBytes}, second décodage '
          '${w.ruleDecodedBytes}, relecture ${w.scannedBytes}');
}

void main() {
  test('le motif est stable', () {
    expect(pdfRefusalType3CitesResource, _motif);
  });

  group('Type3 dont un glyphe cite une ressource : refus avec motif', () {
    for (final (nom, pdf) in [
      (
        'sans /Resources, glyphe qui affiche du texte (Tf)',
        _sansRessourcesTexte()
      ),
      (
        'sans /Resources, glyphe qui dessine un formulaire (Do)',
        _sansRessourcesFormulaire()
      ),
      ('chaîne de deux Type3 sans /Resources', _chaineSansRessources()),
      (
        'avec /Resources, glyphe qui affiche du texte (Tf)',
        _avecRessourcesTexte()
      ),
      ('motif de pavage posé par sc', _motifParSc()),
      ('police choisie par gs', _policeParGs()),
      ('espace de couleur des ressources (cs)', _espaceCouleur()),
    ]) {
      test(nom, () async {
        final (code, duree) = await ingestionSousDelai(pdf);
        expect(code, _motif);
        expect(duree, lessThan(const Duration(seconds: 1)));
      });
    }
  });

  group('refusés sur main : même motif', () {
    for (final (nom, pdf, motif) in [
      (
        'police piégée chargée par Tf',
        _policePiegee(),
        pdfRefusalUnsupportedFilter
      ),
      (
        'neuf Type3 plates + Type3 de texte sans /Resources',
        _neufPlatesPlusTexte(),
        pdfRefusalTooDeep
      ),
    ]) {
      test(nom, () async {
        final (code, _) = await ingestionSousDelai(pdf);
        expect(code, motif);
      });
    }
  });

  group('glyphes qui ne citent aucune ressource : lus comme sur main', () {
    // Image en ligne dont les données contiennent « Tf », « Do » et « gs » :
    // ce sont des octets d'image, pas des opérateurs.
    final image = String.fromCharCodes(
        [0x54, 0x66, 0x20, 0x44, 0x6F, 0x0A, 0x67, 0x73, 0x20, 0x2F]);
    for (final (nom, glyphe) in [
      ('tracé seul', '1000 0 d0 0 0 m 1000 1000 l S'),
      ('glyphe d1, rectangle', '1000 0 0 0 1000 1000 d1 0 0 1000 1000 re f'),
      (
        'image en ligne (polices bitmap façon TeX)',
        '1000 0 0 0 1000 1000 d1 q 1000 0 0 1000 0 0 cm '
            'BI /W 10 /H 1 /IM true /BPC 1 ID $image EI Q'
      ),
      (
        'chaîne et commentaire qui contiennent des opérateurs',
        '1000 0 d0 % /X Do /F 1 Tf\n0 0 m 1 1 l S (/F 1 Tf /X Do) pop'
      ),
      (
        'couleur d\'un espace prédéfini',
        '1000 0 d0 /DeviceRGB cs 1 0 0 sc 0 0 1 1 re f'
      ),
      ('contenu marqué sans propriétés', '1000 0 d0 /Tag BMC 0 0 1 1 re f EMC'),
    ]) {
      test(nom, () async {
        final (code, _) = await ingestionSousDelai(_temoin(glyphe));
        expect(code, startsWith('texte:$_phrase'));
      });
    }
  });

  // Sonde sur #859 : un glyphe Type3 non dessiné de 30 Mo décodés était
  // décodé une seconde fois puis relu jeton par jeton (0,58 s → 2,2 s, ×3,8).
  // La reprise 1 a ramené la règle à une relecture des octets de la mesure,
  // mais son test chronométré a échoué en CI de 0,7 % : le coût est compté
  // ici en octets ([PdfMeasureWork]), sans horloge.
  group('coût, compté en octets : ≤ 2 × main', () {
    const traits = 2200000; // environ 30 Mo décodés, sous le plafond de 32 Mio

    test(
        'glyphe non dessiné de 30 Mo, jugé : ni second décodage, une relecture',
        () {
      final (code, w) = _travail(_glypheNonDessine(traits, jugee: true));
      expect(code, startsWith('texte:$_phrase'));
      expect(w.measuredBytes, greaterThan(30000000));
      expect(w.ruleDecodedBytes, 0);
      _auPlusDeuxFoisMain(w);
    });

    test('même glyphe, non jugé : même mesure que jugé', () {
      final (_, jugee) = _travail(_glypheNonDessine(traits, jugee: true));
      final (code, w) = _travail(_glypheNonDessine(traits, jugee: false));
      expect(code, startsWith('texte:$_phrase'));
      expect(w.measuredBytes, jugee.measuredBytes);
      _auPlusDeuxFoisMain(w);
    });

    test('quatre pages, une Type3 distincte par page', () {
      final (code, w) = _travail(_quatrePagesType3Distinctes(traits ~/ 4));
      expect(code, startsWith('texte:$_phrase'));
      expect(w.ruleDecodedBytes, 0);
      _auPlusDeuxFoisMain(w);
    });

    test('Type3 mesurée par la marche prudente, puis nommée page suivante', () {
      final (code, w) = _travail(_mesureeAvantJugee(traits ~/ 2));
      expect(code, startsWith('texte:$_phrase'));
      expect(w.ruleDecodedBytes, 0);
      _auPlusDeuxFoisMain(w);
    });

    test('glyphe au-delà du plafond : refusé pendant le décodage, jamais relu',
        () {
      // environ 35 Mo décodés, au-delà des 32 Mio par page
      final (code, w) = _travail(_glypheNonDessine(2500000, jugee: true));
      expect(code, pdfRefusalTooLarge);
      expect(w.scannedBytes, lessThan(1000));
      expect(w.ruleDecodedBytes, 0);
    });
  });
}
