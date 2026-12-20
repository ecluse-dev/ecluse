import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';
import 'support/travail.dart';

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

// --- P2-813 : Type3 dont aucun glyphe ne cite de ressource ---------------
//
// Mesure P2-806 : une Type3 sans `/Resources`, jugée avec celles de la page,
// comptait pour un niveau, et y trouvait la Type3 suivante. Neuf polices côte
// à côte faisaient neuf niveaux, la page saine était refusée.

/// Glyphe tracé, et glyphe image (police bitmap).
const _glyphes = {
  'tracé': '1000 0 d0 0 0 m 1000 1000 l S',
  'image': '1000 0 0 0 1000 1000 d1 q 1000 0 0 1000 0 0 cm '
      'BI /W 8 /H 1 /IM true /BPC 1 ID \x55 EI Q',
};

/// Glyphes sains qui portent un nom : au plus un espace de couleur à ouvrir.
const _douteux = [
  '1000 0 d0 /DeviceRGB cs 1 0 0 sc 0 0 1 1 re f',
  '1000 0 d0 /Tag BMC 0 0 1 1 re f EMC',
  '1000 0 d0 BI /W 1 /H 1 /BPC 8 /CS [/I /G 1 <00FF>] ID a EI',
];

/// Police Type3 d'un glyphe `a`, de dictionnaire `/Resources` [ressources]
/// (absent si `null`).
int _t3(_Pdf pdf, String glyphe, {String? ressources}) {
  final g = pdf.ajouteFlux('', latin1.encode(glyphe));
  return pdf.ajoute('<< /Type /Font /Subtype /Type3 '
      '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
      '/CharProcs << /a $g 0 R >> '
      '/Encoding << /Type /Encoding /Differences [97 /a] >> '
      '/FirstChar 97 /LastChar 97 /Widths [1000] '
      '${ressources == null ? '' : '/Resources $ressources'} >>');
}

/// Vérifie qu'un objet reçoit bien le numéro réservé pour lui.
void _numero(int obtenu, int reserve) {
  if (obtenu != reserve) throw StateError('objet $obtenu, $reserve attendu');
}

/// Ligne [mot] en /F1, à la hauteur de rang [rang].
String _ligne(String mot, int rang) =>
    'BT /F1 8 Tf 40 ${830 - 9 * rang} Td ($mot) Tj ET\n';

/// Le glyphe `a` de la police [nom].
String _affiche(String nom) => 'BT /$nom 8 Tf 400 20 Td (a) Tj ET\n';

int _formulaire(_Pdf pdf, String contenu, String ressources) => pdf.ajouteFlux(
    '/Type /XObject /Subtype /Form /BBox [0 0 600 850] /Resources $ressources',
    latin1.encode(contenu));

/// Familles A et H : [polices] Type3 sans `/Resources` et [formulaires]
/// formulaires côte à côte.
(Uint8List, List<String>) _cote(String glyphe, int polices,
    {int formulaires = 0}) {
  final pdf = _nouveau();
  final f1 = pdf.police();
  final t = StringBuffer(), x = StringBuffer();
  final contenu = StringBuffer(_ligne('Motpage', 0));
  final mots = ['Motpage'];
  for (var i = 0; i < polices; i++) {
    t.write('/T$i ${_t3(pdf, glyphe)} 0 R ');
    contenu.write(_affiche('T$i'));
  }
  for (var i = 0; i < formulaires; i++) {
    mots.add('Motform${i}x');
    final f = _formulaire(
        pdf, _ligne(mots.last, 1 + i % 80), '<< /Font << /F1 $f1 0 R >> >>');
    x.write('/X$i $f 0 R ');
    contenu.write('q 1 0 0 1 ${100 * (i ~/ 80)} 0 cm /X$i Do Q\n');
  }
  return (
    _page(
        pdf, '$contenu', '<< /Font << /F1 $f1 0 R $t >> /XObject << $x >> >>'),
    mots
  );
}

/// [polices] Type3 sans `/Resources`, chacune choisie par un état graphique
/// (`/G0 gs`, P2-530) et non par `Tf`.
(Uint8List, List<String>) _parEtat(String glyphe, int polices) {
  final pdf = _nouveau();
  final f1 = pdf.police();
  final etats = [
    for (var i = 0; i < polices; i++)
      '/G$i << /Type /ExtGState /Font [${_t3(pdf, glyphe)} 0 R 8] >>'
  ];
  final contenu = [
    _ligne('Motpage', 0),
    for (var i = 0; i < polices; i++) 'q /G$i gs 0 0 1 1 re f Q\n',
  ].join();
  return (
    _page(pdf, contenu,
        '<< /Font << /F1 $f1 0 R >> /ExtGState << ${etats.join(' ')} >> >>'),
    ['Motpage']
  );
}

/// Famille C : les `/Resources` de chaque Type3 sont celles de la page.
(Uint8List, List<String>) _ressourcesDeLaPage(String glyphe, int polices) {
  final pdf = _nouveau();
  final f1 = pdf.police();
  // Chaque police prend deux objets ; les ressources suivent la dernière.
  final res = pdf.objets.length + 2 * polices + 1;
  final t = StringBuffer();
  final contenu = StringBuffer(_ligne('Motpage', 0));
  for (var i = 0; i < polices; i++) {
    t.write('/T$i ${_t3(pdf, glyphe, ressources: '$res 0 R')} 0 R ');
    contenu.write(_affiche('T$i'));
  }
  _numero(pdf.ajoute('<< /Font << /F1 $f1 0 R $t >> >>'), res);
  return (_page(pdf, '$contenu', '$res 0 R'), ['Motpage']);
}

/// Familles D, E et F : [niveaux] formulaires imbriqués ; une Type3 sans
/// `/Resources` à chaque niveau si [partout], [surPage] sur la page, et au
/// dernier niveau, si [declaree], une Type3 dont les `/Resources` citent une
/// police qu'aucun glyphe n'utilise.
(Uint8List, List<String>) _niveaux(String glyphe, int niveaux,
    {bool partout = false, int surPage = 0, bool declaree = false}) {
  final pdf = _nouveau();
  final f1 = pdf.police();
  final mots = <String>[];
  int? suivant;
  for (var n = niveaux; n >= 1; n--) {
    mots.add('Motniveau${n}x');
    var contenu = _ligne(mots.last, n);
    var t = '';
    if (partout || (declaree && n == niveaux)) {
      final p = _t3(pdf, glyphe,
          ressources: partout ? null : '<< /Font << /F1 $f1 0 R >> >>');
      t = '/T $p 0 R';
      contenu += _affiche('T');
    }
    var x = '';
    if (suivant != null) {
      x = '/XObject << /Fm $suivant 0 R >>';
      contenu += 'q /Fm Do Q\n';
    }
    suivant = _formulaire(pdf, contenu, '<< /Font << /F1 $f1 0 R $t >> $x >>');
  }
  mots.add('Motpage');
  var contenu = _ligne('Motpage', 0);
  final t = StringBuffer();
  for (var i = 0; i < surPage; i++) {
    t.write('/T$i ${_t3(pdf, glyphe)} 0 R ');
    contenu += _affiche('T$i');
  }
  contenu += 'q /Fm Do Q\n';
  return (
    _page(pdf, contenu,
        '<< /Font << /F1 $f1 0 R $t >> /XObject << /Fm $suivant 0 R >> >>'),
    mots
  );
}

/// Famille I : [pages] pages de [polices] Type3 sans `/Resources`, à 60
/// glyphes chacune.
(Uint8List, List<String>) _plusieursPages(
    String glyphe, int pages, int polices) {
  final pdf = _nouveau();
  final f1 = pdf.police();
  final parent = pdf.objets.length + pages * (2 * polices + 2) + 1;
  final kids = <int>[];
  final mots = <String>[];
  for (var p = 0; p < pages; p++) {
    mots.add('Motpage${p}x');
    final t = StringBuffer();
    final contenu = StringBuffer(_ligne(mots.last, 0));
    for (var i = 0; i < polices; i++) {
      final g = pdf.ajouteFlux('', latin1.encode(glyphe));
      final noms = [for (var k = 0; k < 60; k++) '/g$k'];
      final police = pdf.ajoute('<< /Type /Font /Subtype /Type3 '
          '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
          '/CharProcs << ${noms.map((n) => '$n $g 0 R').join(' ')} >> '
          '/Encoding << /Type /Encoding /Differences [40 ${noms.join(' ')}] >> '
          '/FirstChar 40 /LastChar 99 '
          '/Widths [${List.filled(60, 1000).join(' ')}] >>');
      t.write('/T$i $police 0 R ');
      contenu.write(_affiche('T$i'));
    }
    final c = pdf.ajouteFlux('', latin1.encode('$contenu'));
    kids.add(pdf.ajoute('<< /Type /Page /Parent $parent 0 R '
        '/MediaBox [0 0 600 850] /Resources << /Font << /F1 $f1 0 R $t >> >> '
        '/Contents $c 0 R >>'));
  }
  _numero(
      pdf.ajoute('<< /Type /Pages /Count $pages '
          '/Kids [${kids.map((k) => '$k 0 R').join(' ')}] >>'),
      parent);
  pdf.objets[0] = '<< /Type /Catalog /Pages $parent 0 R >>';
  return (pdfObjets(pdf.objets, pdf.flux), mots);
}

/// PDF tiré au hasard : jusqu'à 9 formulaires, 14 Type3 et 2 motifs de
/// pavage, en ordre mélangé. Chaque contenu affiche un mot unique ; un
/// contenu ne cite que des contenus d'indice supérieur (aucun cycle).
///
/// Renvoie aussi ce que la construction sait du document : les mots que la
/// page exécute, sa profondeur réelle (les Type3 ne comptent pas : leurs
/// glyphes n'ouvrent rien), et si une police affichée cite une ressource.
({Uint8List pdf, List<String> mots, int niveaux, bool cite}) _hasard(Random r,
    {required bool citations}) {
  final pdf = _nouveau();
  final f1 = pdf.police();
  final nForm = r.nextInt(10), nT3 = r.nextInt(15), nMotif = r.nextInt(3);
  // Contenus : 0 la page, puis formulaires et motifs mélangés.
  final genres = [...List.filled(nForm, false), ...List.filled(nMotif, true)]
    ..shuffle(r);
  final n = genres.length + 1;
  // Numéros d'objets réservés, pour que les ressources partagées citent tout.
  final base = pdf.objets.length;
  int objetContenu(int i) => base + i; // i ≥ 1
  int objetT3(int i) => base + n - 1 + 2 * i + 2;
  final partagees = base + n - 1 + 2 * nT3 + 1;
  const citantes = [
    '1000 0 d0 BT /F1 500 Tf (Motglyphe) Tj ET',
    '1000 0 d0 BT /F1 500 Tf (Motglyphe) 0Tj ET',
    '1000 0 d0 /X1 Do',
    '1000 0 d0 /X1 0Do',
    '1000 0 d0 BI /W 8 /H 1 /IM true /BPC 1 ID \xffEI '
        'BT /F1 500 Tf (Motglyphe) Tj ET',
  ];
  final t3Cite = <bool>[], t3Objets = <String>[];
  for (var i = 0; i < nT3; i++) {
    final cite = citations && r.nextInt(12) == 0;
    t3Cite.add(cite);
    final glyphe = cite
        ? citantes[r.nextInt(citantes.length)]
        : r.nextInt(4) == 0
            ? _douteux[r.nextInt(_douteux.length)]
            : _glyphes.values.elementAt(r.nextInt(2));
    t3Objets.add(glyphe);
  }
  // Ressources des Type3 : absentes, vides ou celles du document.
  final t3Ressources = [
    for (var i = 0; i < nT3; i++)
      const ['', '/Resources << >>', 'PARTAGEES'][r.nextInt(3)]
  ];
  // Une fois sur quatre, chaque contenu cite le suivant : longues chaînes.
  final chaine = r.nextInt(4) == 0;
  final cites = <List<int>>[], polices = <List<int>>[];
  final contenus = <String>[];
  for (var i = 0; i < n; i++) {
    final suivants = [for (var j = i + 1; j < n; j++) j]..shuffle(r);
    final c = chaine && i + 1 < n
        ? [i + 1]
        : suivants.take(i == 0 ? 1 + r.nextInt(3) : r.nextInt(3)).toList();
    final t = [
      for (var j = 0; j < nT3; j++)
        if (r.nextInt(3) == 0) j
    ];
    cites.add(c);
    polices.add(t);
    final morceaux = [
      _ligne('Mot${i}x', i),
      for (final j in t) _affiche('T$j'),
      for (final j in c)
        genres[j - 1]
            ? 'q /Pattern cs /X$j scn 0 0 600 300 re f Q\n'
            : 'q /X$j Do Q\n',
    ]..shuffle(r);
    contenus.add(morceaux.join());
  }
  for (var i = 1; i < n; i++) {
    final o = latin1.encode(contenus[i]);
    _numero(
        pdf.ajouteFlux(
            genres[i - 1]
                ? '/Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 '
                    '/BBox [0 0 600 850] /XStep 600 /YStep 850 '
                    '/Resources $partagees 0 R'
                : '/Type /XObject /Subtype /Form /BBox [0 0 600 850] '
                    '/Resources $partagees 0 R',
            o),
        objetContenu(i));
  }
  for (var i = 0; i < nT3; i++) {
    final res = t3Ressources[i];
    final g = pdf.ajouteFlux('', latin1.encode(t3Objets[i]));
    _numero(
        pdf.ajoute('<< /Type /Font /Subtype /Type3 '
            '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
            '/CharProcs << /a $g 0 R >> '
            '/Encoding << /Type /Encoding /Differences [97 /a] >> '
            '/FirstChar 97 /LastChar 97 /Widths [1000] '
            '${res == 'PARTAGEES' ? '/Resources $partagees 0 R' : res} >>'),
        objetT3(i));
  }
  final fonts = [for (var i = 0; i < nT3; i++) '/T$i ${objetT3(i)} 0 R'];
  final forms = <String>[], motifs = <String>[];
  for (var i = 1; i < n; i++) {
    (genres[i - 1] ? motifs : forms).add('/X$i ${objetContenu(i)} 0 R');
  }
  _numero(
      pdf.ajoute('<< /Font << /F1 $f1 0 R ${fonts.join(' ')} >> '
          '/XObject << ${forms.join(' ')} >> '
          '/Pattern << ${motifs.join(' ')} >> >>'),
      partagees);
  final atteints = <int>{};
  int marche(int i) {
    atteints.add(i);
    return cites[i].fold(0, (p, j) => max(p, 1 + marche(j)));
  }

  final niveaux = marche(0);
  return (
    pdf: _page(pdf, contenus[0], '$partagees 0 R'),
    mots: [for (final i in atteints) 'Mot${i}x'],
    niveaux: niveaux,
    cite: atteints.any((i) => polices[i].any((j) => t3Cite[j])),
  );
}

/// Verdict d'[ingestPdf] dans ce processus : code de refus, ou `null` et le
/// texte lu.
(String? refus, String texte) _ingere(Uint8List pdf) =>
    switch (ingestPdf(pdf, source: const PdfGraphicsTextSource())) {
      IngestRefused(:final code) => (code ?? 'refus sans motif', ''),
      IngestedText(:final text) => (null, text),
    };

void main() {
  test('le motif d\'imbrication est stable', () {
    expect(pdfRefusalTooDeep, _motifImbrication);
  });

  test('police Type3 qui se cite elle-même : lue, sans boucler', () async {
    final r = await ingestionComptee(_type3AutoCite());
    expect(r.verdict, startsWith('texte:$_phrase'));
    expectTravailBorne(r);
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
        final r =
            await ingestionComptee(pdf, delai: const Duration(seconds: 10));
        expect(r.verdict, motif);
        expectTravailBorne(r);
      });
    }
  });

  // Sur `main`, ces PDF étaient acceptés sans le texte du niveau le plus
  // profond (« Ligne de texte… » seul) : la bibliothèque ne lit pas le
  // texte au-delà de 8 niveaux. Le refus remplace une perte silencieuse.
  group('imbrication au-delà de 8 niveaux : refus voulu', () {
    for (final niveaux in [9, 10, 20]) {
      test('$niveaux niveaux de formulaires, sans P1', () async {
        final r = await ingestionComptee(_formulaires(niveaux));
        expect(r.verdict, _motifImbrication);
        expectTravailBorne(r);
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

  group('P2-813 : Type3 dont aucun glyphe ne cite rien, tous les mots lus', () {
    for (final MapEntry(key: genre, value: g) in _glyphes.entries) {
      for (final (nom, (pdf, mots)) in [
        for (final n in [8, 9, 12, 60])
          ('A. $n Type3 sans /Resources', _cote(g, n)),
        for (final n in [8, 9, 30])
          ('C. $n Type3 aux /Resources de la page', _ressourcesDeLaPage(g, n)),
        for (final n in [8, 9, 16, 300])
          ('$n Type3 choisies par gs', _parEtat(g, n)),
        for (final n in [4, 5, 8])
          ('D. $n niveaux, une Type3 à chacun', _niveaux(g, n, partout: true)),
        for (final n in [7, 8])
          ('E. $n niveaux, une Type3 sur la page', _niveaux(g, n, surPage: 1)),
        (
          'F. 8 niveaux, Type3 à police déclarée inutilisée',
          _niveaux(g, 8, declaree: true)
        ),
        ('H. 400 Type3 et 400 formulaires', _cote(g, 400, formulaires: 400)),
        ('I. 30 pages de 12 Type3', _plusieursPages(g, 30, 12)),
        ('I. 120 pages de 20 Type3', _plusieursPages(g, 120, 20)),
      ]) {
        test('$nom, glyphe $genre', () async {
          final r = await ingestionComptee(pdf);
          expect(r.verdict, startsWith('texte:'));
          expect(mots.where((m) => !r.verdict.contains(m)), isEmpty);
        });
      }
    }
  });

  group('P2-813 : neuf vrais niveaux et plus, toujours refusés', () {
    for (final MapEntry(key: genre, value: g) in _glyphes.entries) {
      for (final n in [9, 10, 12, 16, 20]) {
        for (final (nom, (pdf, _)) in [
          ('9 Type3 sur la page', _niveaux(g, n, surPage: 9)),
          ('une Type3 par niveau', _niveaux(g, n, partout: true)),
        ]) {
          test('$n niveaux, $nom, glyphe $genre', () async {
            final r = await ingestionComptee(pdf);
            expect(r.verdict, _motifImbrication);
            expectTravailBorne(r);
          });
        }
      }
    }
  });

  // Le verdict attendu est connu par construction : lu avec tous ses mots si
  // rien n'est cité par un glyphe et si la profondeur réelle est d'au plus
  // huit niveaux, refusé sinon.
  for (final (graine, citations) in [(42, false), (43, true)]) {
    test('P2-813 : 1 000 PDF au hasard, graine $graine, aucun mot perdu', () {
      final r = Random(graine);
      var lus = 0, refuses = 0;
      for (var i = 0; i < 1000; i++) {
        final d = _hasard(r, citations: citations);
        final (refus, texte) = _ingere(d.pdf);
        if (d.cite || d.niveaux > 8) {
          refuses++;
          expect(
              refus,
              anyOf([
                if (d.cite) pdfRefusalType3CitesResource,
                if (d.niveaux > 8 || d.cite) _motifImbrication,
              ]),
              reason: 'PDF $i, ${d.niveaux} niveaux, cite ${d.cite}');
        } else {
          lus++;
          expect(refus, isNull, reason: 'PDF $i, ${d.niveaux} niveaux');
          expect(d.mots.where((m) => !texte.contains(m)), isEmpty,
              reason: 'PDF $i');
        }
      }
      // Le tirage couvre les deux issues.
      expect(lus, greaterThan(300));
      expect(refuses, greaterThan(citations ? 100 : 10));
    });
  }
}
