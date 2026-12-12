import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-588 (décision 121) : texte rempli par un motif dont la cellule affiche
/// du texte.
///
/// Sonde de #966 : depuis P2-580, chaque chaîne d'un texte en police
/// incorporée rempli par un tel motif était comptée sur 4 096 carreaux
/// (boîte inconnue dans `_paint(s, null)`), d'où un refus
/// `plafond_operateurs` dès environ 245 chaînes par page. Familles S6 (texte
/// crénelé en `TJ`, 6 sur 10 refusés à tort) et S3 (`Tj`, 2 sur 10).
/// `pdf_graphics` 16.2.0 ne remplit pourtant que la boîte des contours des
/// glyphes de la chaîne (`_showText`, `_glyphOutlinePath`) : quelques
/// dizaines de carreaux pour une ligne en corps 9. La boîte est désormais
/// calculée comme la bibliothèque (avances, `Tc`, `Tw`, contours de la
/// police), et seule la borne haute du nombre de carreaux est retenue.
///
/// Même sonde, variante ancienne : une cellule de longues chaînes rejouée
/// sur 3 969 carreaux était lue en 1,8 à 2,9 s (230 à 384 millions de
/// caractères extraits) ; les caractères rejoués comptent désormais.
///
/// Contenu synthétique : textes inventés.

const _motif = 'plafond_operateurs';
const _entete = 'BT /F1 12 Tf 72 720 Td (Patient ZORGLUB Norbert) Tj ET';

/// Page : en-tête en Helvetica, puis [contenu] ; `/F2` : police Type0
/// incorporée (carré de 1 000 unités, code `<0001>`), `/P` : motif de pas
/// [pas] dont la cellule est [cellule] (polices `/F1` et `/F2`).
Uint8List _page(String contenu, String cellule, {int pas = 20}) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  final helv = ajoute('<< /Type /Font /Subtype /Type1 '
      '/BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');
  final f = _ttfCarre();
  final programme = ajoute('<< /Length ${f.length} >>', f);
  final descripteur = ajoute('<< /Type /FontDescriptor /FontName /Carre '
      '/Flags 4 /FontBBox [0 0 1000 1000] /ItalicAngle 0 /Ascent 1000 '
      '/Descent 0 /CapHeight 1000 /StemV 80 /FontFile2 $programme 0 R >>');
  final cid = ajoute('<< /Type /Font /Subtype /CIDFontType2 '
      '/BaseFont /Carre /CIDSystemInfo << /Registry (Adobe) '
      '/Ordering (Identity) /Supplement 0 >> '
      '/FontDescriptor $descripteur 0 R /CIDToGIDMap /Identity /DW 1000 >>');
  final carre = ajoute('<< /Type /Font /Subtype /Type0 /BaseFont /Carre '
      '/Encoding /Identity-H /DescendantFonts [$cid 0 R] >>');
  final polices = '/Font << /F1 $helv 0 R /F2 $carre 0 R >>';
  final c = latin1.encode(cellule);
  final motif = ajoute(
      '<< /Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 '
      '/BBox [0 0 $pas $pas] /XStep $pas /YStep $pas '
      '/Resources << $polices >> /Length ${c.length} >>',
      c);
  final p = latin1.encode('$_entete\n$contenu');
  final contenuId = ajoute('<< /Length ${p.length} >>', p);
  final pages = objets.length + 2;
  final page = ajoute('<< /Type /Page /Parent $pages 0 R '
      '/MediaBox [0 0 612 792] /Resources << $polices '
      '/Pattern << /P $motif 0 R >> >> /Contents $contenuId 0 R >>');
  ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
  objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
  return pdfObjets(objets, flux);
}

/// [n] glyphes carrés en hexadécimal.
String _carres(int n) => '<${'0001' * n}>';

/// [lignes] lignes en `TJ` de [chaines] chaînes de 4 carrés (crénage de
/// -20 entre elles), corps 9, texte rempli par `/P` (famille S6).
String _tj(int lignes, int chaines) => 'BT /F2 9 Tf /Pattern cs /P scn '
    '40 700 Td 11 TL '
    '${List.filled(lignes, '[${List.filled(chaines, _carres(4)).join(' -20 ')}] TJ T*').join('\n')}'
    ' ET';

/// [lignes] lignes d'un `Tj` de [n] carrés, corps 9 (famille S3).
String _tjSimples(int lignes, {int n = 30}) =>
    'BT /F2 9 Tf /Pattern cs /P scn 40 700 Td 11 TL '
    '${List.filled(lignes, '${_carres(n)} Tj T*').join('\n')} ET';

const _celluleX = 'BT /F1 9 Tf 2 2 Td (x) Tj ET';

Future<void> _lu(Uint8List pdf) async {
  final (code, duree) = await ingestionSousDelai(pdf);
  expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
  expect(duree, lessThan(const Duration(seconds: 1)));
}

Future<void> _refuse(Uint8List pdf) async {
  final (code, duree) =
      await ingestionSousDelai(pdf, delai: const Duration(seconds: 30));
  expect(code, _motif);
  expect(duree, lessThan(const Duration(seconds: 1)));
}

void main() {
  group('familles S6 et S3 de la sonde de #966 : lues', () {
    for (final (lignes, chaines, pas) in const [
      (50, 6, 20),
      (60, 5, 20),
      (40, 8, 20),
      (55, 5, 50),
      (50, 6, 100),
      (45, 6, 10),
    ]) {
      test('S6 : $lignes lignes en TJ de $chaines chaînes, pas $pas',
          () => _lu(_page(_tj(lignes, chaines), _celluleX, pas: pas)));
    }

    for (final lignes in const [250, 300]) {
      test('S3 : $lignes Tj', () => _lu(_page(_tjSimples(lignes), _celluleX)));
    }

    test('Tc et Tw positifs suivis : 300 Tj', () {
      return _lu(_page(
          _tjSimples(300).replaceFirst('11 TL', '11 TL 0.5 Tc 1 Tw'),
          _celluleX));
    });
  });

  group('texte rempli : toujours refusé quand il couvre beaucoup de carreaux',
      () {
    test('300 Tj de 60 carrés en corps 9, cellule de 10 Tj au pas 2', () {
      // Chaque chaîne couvre 540 × 9 points : environ 1 900 carreaux au pas
      // 2, chacun rejoue 10 passages de texte.
      final cellule = 'BT /F1 1 Tf ${List.filled(10, '(x) Tj').join(' ')} ET';
      return _refuse(_page(_tjSimples(300, n: 60), cellule, pas: 2));
    });

    test('espacement Tc qui étale la chaîne', () {
      // 60 carrés de 9 points espacés de 40 : la chaîne couvre 2 900 points,
      // environ 900 carreaux au pas 10.
      final cellule = 'BT /F1 1 Tf ${List.filled(10, '(x) Tj').join(' ')} ET';
      return _refuse(_page(
          _tjSimples(300, n: 60).replaceFirst('11 TL', '11 TL 40 Tc'), cellule,
          pas: 10));
    });

    test('corps agrandi par Tm', () {
      final cellule = 'BT /F1 1 Tf ${List.filled(10, '(x) Tj').join(' ')} ET';
      return _refuse(_page(
          _tjSimples(300, n: 3)
              .replaceFirst('40 700 Td', '20 0 0 20 40 700 Tm'),
          cellule,
          pas: 10));
    });
  });

  group('cellule de longues chaînes rejouée sur 3 969 carreaux : refusée', () {
    // 600 × 600 au pas de 10 (63 × 63 carreaux), un remplissage.
    test('A05 : 20 Tj de 3 000 caractères', () {
      final cellule =
          'BT /F1 9 Tf ${List.filled(20, '(${'a' * 3000}) Tj').join(' ')} ET';
      return _refuse(
          _page('/Pattern cs /P scn 0 0 600 600 re f', cellule, pas: 10));
    });

    test('A06 : 5 Tj de 20 000 caractères', () {
      final cellule =
          'BT /F1 9 Tf ${List.filled(5, '(${'a' * 20000}) Tj').join(' ')} ET';
      return _refuse(
          _page('/Pattern cs /P scn 0 0 600 600 re f', cellule, pas: 10));
    });
  });

  group('cellule de texte court : lue', () {
    test('filigrane de 10 (COPIE CONFORME) sur 3 969 carreaux', () {
      final cellule =
          'BT /F1 1 Tf ${List.filled(10, '(COPIE CONFORME) Tj').join(' ')} ET';
      return _lu(
          _page('/Pattern cs /P scn 0 0 600 600 re f', cellule, pas: 10));
    });
  });
}

/// Programme TrueType minimal (synthétique), copié de
/// `pdf_executions_contournements_test.dart` : `.notdef` vide et un carré de
/// 1 000 unités en glyphe 1.
Uint8List _ttfCarre() {
  void u16(BytesBuilder o, int v) => o.add([(v >> 8) & 255, v & 255]);
  void u32(BytesBuilder o, int v) {
    u16(o, (v >> 16) & 0xFFFF);
    u16(o, v & 0xFFFF);
  }

  final head = Uint8List(54);
  head[18] = 0x03; // unitsPerEm = 1 000
  head[19] = 0xE8;
  head[51] = 1; // indexToLocFormat : loca longue
  final maxp = BytesBuilder();
  u32(maxp, 0x00005000);
  u16(maxp, 2);
  final hhea = Uint8List(36)..[35] = 2; // numberOfHMetrics
  final hmtx = BytesBuilder();
  for (var i = 0; i < 2; i++) {
    u16(hmtx, 1000);
    u16(hmtx, 0);
  }
  final g = BytesBuilder();
  for (final v in [1, 0, 0, 1000, 1000, 3, 0]) {
    u16(g, v); // contours, boîte, fin du contour, instructions
  }
  g.add([1, 1, 1, 1]); // quatre points sur la courbe, deltas sur 16 bits
  for (final d in [0, 1000, 0, -1000, 0, 0, 1000, 0]) {
    u16(g, d & 0xFFFF);
  }
  final glyf = g.takeBytes();
  final loca = BytesBuilder();
  for (final v in [0, 0, glyf.length]) {
    u32(loca, v);
  }
  final tables = <String, Uint8List>{
    'glyf': glyf,
    'head': head,
    'hhea': hhea,
    'hmtx': hmtx.takeBytes(),
    'loca': loca.takeBytes(),
    'maxp': maxp.takeBytes(),
  };
  final out = BytesBuilder();
  u32(out, 0x00010000);
  u16(out, tables.length);
  out.add(Uint8List(6));
  var position = 12 + 16 * tables.length;
  final corps = BytesBuilder();
  for (final MapEntry(key: tag, value: octets) in tables.entries) {
    out.add(ascii.encode(tag));
    u32(out, 0);
    u32(out, position);
    u32(out, octets.length);
    final bourrage = (4 - octets.length % 4) % 4;
    corps
      ..add(octets)
      ..add(Uint8List(bourrage));
    position += octets.length + bourrage;
  }
  out.add(corps.takeBytes());
  return out.takeBytes();
}
