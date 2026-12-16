import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-620 (décision 135) : un remplissage sous un motif de pavage pèse
/// dans le budget, même si sa cellule ne dessine rien.
///
/// Sonde de #1020 (défaut ancien, 7 cas) : un pavage dont la cellule est
/// vide, peint 20 000 fois par page sur 20 pages, se lisait en 2,3 à 7 s,
/// avec ou sans `/Shading` dans le dictionnaire du motif. Depuis P2-617,
/// une peinture sous un motif de pavage pesait 0 : seules ses cellules
/// étaient comptées, et une cellule vide ne compte rien. Or
/// `pdf_graphics` 16.2.0 (`_fillWithTilingPattern`) paie chaque
/// remplissage : environ 5 µs pour une cellule sans opération, 8 µs pour
/// une cellule `n`, jusqu'à 20 µs quand la zone couvre près de 4 096
/// carreaux (mesures de la PR). Un remplissage uni coûte environ 1,2 µs.
///
/// Jugé sans horloge (P2-601, P2-603), comme les tests de P2-610 à P2-617 :
/// l'issue, et le nombre de pages remises à `pdf_graphics`
/// ([PdfMeasureWork.pagesExtracted]). Une page de 20 000 remplissages
/// coûte environ 170 ms : au plus 2 pages remises, c'est un refus en moins
/// de 2 s.
///
/// Contenu synthétique : seul « Patient ZORGLUB Norbert », inventé.

const _motif = 'plafond_operateurs';
const _entete = 'BT /F1 12 Tf 72 720 Td (Patient ZORGLUB Norbert) Tj ET';
const _lu = 'texte:Patient ZORGLUB Norbert';

int _graine = 42;
int _octet() =>
    (_graine = (_graine * 1103515245 + 12345) & 0x7fffffff) >> 8 & 0xff;

/// Pavage de cellule [cellule] (carreau de 4 pt), peint [remplissages]
/// fois par page sur [pages] pages, par `re f` de [cote] pt de côté.
///
/// [typeIndirect] : `/PatternType` est un objet indirect qui vaut 1.
/// [ombre] : une ombre de type 4 de [ombre] triangles (graine fixe), ou
/// [fonction] : une ombre axiale de cette fonction PostScript, citée par
/// `/Shading` dans le dictionnaire du motif, comme dans la sonde de #1020.
/// [choix] : ce qui précède les remplissages (le motif, ou une couleur
/// unie).
Uint8List _pavage(int remplissages, int pages,
    {String cellule = '',
    int cote = 10,
    bool typeIndirect = false,
    int ombre = 0,
    String fonction = '',
    String choix = '/Pattern cs /P0 scn'}) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  int ajouteFlux(List<int> contenu, {String dict = ''}) {
    final z = zlibOctets(contenu);
    return ajoute('<< $dict /Filter /FlateDecode /Length ${z.length} >>', z);
  }

  final helv = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  var shading = '';
  if (ombre > 0) {
    final octets = <int>[];
    for (var i = 0; i < ombre * 3; i++) {
      octets.add(0);
      for (var j = 0; j < 7; j++) {
        octets.add(_octet());
      }
    }
    final s = ajouteFlux(octets,
        dict: '/ShadingType 4 /ColorSpace /DeviceRGB /BitsPerCoordinate 16 '
            '/BitsPerComponent 8 /BitsPerFlag 8 '
            '/Decode [0 595 0 842 0 1 0 1 0 1]');
    shading = '/Shading $s 0 R';
  } else if (fonction.isNotEmpty) {
    final f = ajouteFlux(latin1.encode(fonction),
        dict: '/FunctionType 4 /Domain [0 1] /Range [0 1 0 1 0 1]');
    final s = ajoute('<< /ShadingType 2 /ColorSpace /DeviceRGB '
        '/Coords [0 0 595 0] /Function $f 0 R /Extend [true true] >>');
    shading = '/Shading $s 0 R';
  }
  final type = typeIndirect ? '${ajoute('1')} 0 R' : '1';
  final p = ajouteFlux(latin1.encode(cellule),
      dict: '/Type /Pattern /PatternType $type /PaintType 1 /TilingType 1 '
          '/BBox [0 0 4 4] /XStep 4 /YStep 4 /Resources << >> $shading');
  final c = ajouteFlux(latin1.encode('$_entete\n'
      '$choix ${'0 0 $cote $cote re f ' * remplissages}'));
  final arbre = objets.length + pages + 1;
  final kids = <int>[];
  for (var i = 0; i < pages; i++) {
    kids.add(ajoute('<< /Type /Page /Parent $arbre 0 R '
        '/MediaBox [0 0 595 842] /Resources << /Font << /F1 $helv 0 R >> '
        '/Pattern << /P0 $p 0 R >> >> /Contents $c 0 R >>'));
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
  group('pavages à cellule vide de la sonde de #1020 : refusés tôt', () {
    test('F1 : cellule sans opération, sans /Shading, 20 000 × 20 pages', () {
      // `main` : lu en 2,3 à 2,4 s (20 pages remises).
      final (code, w) = _ingere(_pavage(20000, 20));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(2));
    });
    test('cellule « n », 20 000 × 20 pages', () {
      // `main` : lu en 3,4 à 3,7 s.
      final (code, w) = _ingere(_pavage(20000, 20, cellule: 'n'));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(2));
    });
    test('C35 : /PatternType indirect, maillage de 5 000 triangles', () {
      // Sonde de #1020 : lu en 2,36 s sur la base de #1020.
      final (code, w) =
          _ingere(_pavage(20000, 20, typeIndirect: true, ombre: 5000));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(2));
    });
    test('E1 : /PatternType 1 direct, maillage de 5 000 triangles', () {
      final (code, w) = _ingere(_pavage(20000, 20, ombre: 5000));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(2));
    });
    test('E2 : comme C35, sur 60 pages', () {
      // Sonde de #1020 : lu en 6,99 s.
      final (code, w) =
          _ingere(_pavage(20000, 60, typeIndirect: true, ombre: 5000));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(2));
    });
    test('E5 : fonction PostScript de 3 000 opérations dans le motif', () {
      final ps = '{ ${List.filled(1500, '0.5 mul 0.25 add').join(' ')} '
          'dup dup }';
      final (code, w) = _ingere(_pavage(20000, 20, fonction: ps));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(2));
    });
    test('E3 : 100 000 × 5 pages, refusé dès la deuxième page', () {
      // Sonde de #1020 : refusé après 2,86 s. Une page de 100 000
      // remplissages se lit en 0,9 s : elle reste sous son propre budget.
      final (code, w) = _ingere(_pavage(100000, 5, cellule: 'n'));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(1));
    });
    test('zone de près de 4 096 carreaux, cellule « n », 5 000 × 20 pages', () {
      // `main` : lu en 2,0 à 2,3 s ; chaque carreau rejoué coûte.
      final (code, w) = _ingere(_pavage(5000, 20, cellule: 'n', cote: 244));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(4));
    });
  });

  group('pavages légers : toujours lus', () {
    test('E7 : 5 000 × 10 pages', () {
      // Sonde de #1020 : lu en 0,29 s sur la base et sur la tête.
      final (code, w) = _ingere(_pavage(5000, 10, cellule: 'n'));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 10);
    });
    test('100 000 remplissages sur une seule page', () {
      // `main` : lu en 0,9 s.
      final (code, w) = _ingere(_pavage(100000, 1, cellule: 'n'));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 1);
    });
    test('cellule qui remplit elle-même, 5 000 × 5 pages : motif non hérité',
        () {
      // `_runPatternCell` part d'un état neuf : le `re f` de la cellule
      // remplit en noir, pas avec le motif de l'appelant. Hérité, chacun
      // pesait un remplissage de pavage de plus : refusé dès la 2e page.
      final (code, w) =
          _ingere(_pavage(5000, 5, cellule: '0 0 2 2 re f', cote: 40));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 5);
    });
    test('hachures : 200 remplissages de 100 pt sur 50 pages', () {
      final (code, w) =
          _ingere(_pavage(200, 50, cellule: '0 0 1 4 re f', cote: 100));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 50);
    });
  });

  group('remplissages unis et motif absent : lus', () {
    test('20 000 re f unis × 20 pages : lus', () {
      // `main` : lu en 0,48 s.
      final (code, w) = _ingere(_pavage(20000, 20, choix: '0.5 g'));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 20);
    });
    test('20 000 re f sous un motif absent des ressources × 20 pages', () {
      // `main` : lu en 0,50 s ; la bibliothèque ne remplit rien.
      final (code, w) =
          _ingere(_pavage(20000, 20, choix: '/Pattern cs /P9 scn'));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 20);
    });
  });
}
