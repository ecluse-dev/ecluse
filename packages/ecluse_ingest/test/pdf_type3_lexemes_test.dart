import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-555 (décision 110) : les lexèmes des procédures de glyphe d'une police
/// Type3 nommée par `Tf` comptent dans le budget de la page (P2-503).
///
/// Sonde de #910, 2e passage : un glyphe Type3 de 15 000 000 × `q`, affiché
/// une fois, était refusé `malforme` après 13 s et 3 Go (« Exhausted heap
/// space ») sur `main` : la bibliothèque exécute la procédure comme un
/// contenu, et le budget de lexèmes ne la voyait pas. Un glyphe de
/// 1,1 million de lexèmes était lu, au-delà du budget.
///
/// Ce que la bibliothèque n'exécute pas ne compte pas : une Type3 choisie
/// par un état graphique (`/Font` d'un `gs`, que `pdf_graphics` 16.2.0
/// n'applique pas) reste lue comme sur `main` (P2-535, pièges de #896 dans
/// `pdf_type3_gs_cout_test.dart`), un glyphe dont le code n'est jamais
/// affiché aussi. Un glyphe affiché plusieurs fois dans le même état compte
/// une fois : la bibliothèque le réimprime (sonde de #910, 1er passage, le
/// même glyphe dessiné 1 et 20 fois coûtait autant). Non couvert : la
/// ré-exécution d'un glyphe pour un autre état (voir la PR).
///
/// Contenu synthétique : textes inventés.

/// Sans « a » ni « b » : les codes des glyphes Type3 des témoins, comptés
/// dans toutes les chaînes de la page.
const _phrase = 'Ligne de texte synthetique pour une feuille';
const _motif = 'plafond_operateurs';

/// Constructeur : le catalogue est l'objet 1.
final class _Pdf {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];

  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  int ajouteFlux(String contenu) {
    final z = zlibOctets(latin1.encode(contenu));
    return ajoute('<< /Filter /FlateDecode /Length ${z.length} >>', z);
  }

  late final int helvetica =
      ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
          '/Encoding /WinAnsiEncoding >>');

  /// Police Type3 dont le glyphe `a` a pour procédure `1000 0 d0` puis
  /// [motif] répété [n] fois.
  int type3(String motif, int n) {
    final g = ajouteFlux('1000 0 d0\n${motif * n}');
    return ajoute('<< /Type /Font /Subtype /Type3 '
        '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
        '/CharProcs << /a $g 0 R >> '
        '/Encoding << /Type /Encoding /Differences [97 /a] >> '
        '/FirstChar 97 /LastChar 97 /Widths [1000] >>');
  }

  final _pages = <int>[];

  /// Page qui affiche [_phrase] puis [contenu], avec les polices
  /// [polices] et les ressources [ressources] en plus de /F1.
  void page(String contenu, {String polices = '', String ressources = ''}) {
    final c = ajouteFlux('BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n$contenu\n');
    _pages.add(ajoute('<< /Type /Page /Parent PAGES /MediaBox [0 0 600 850] '
        '/Resources << /Font << /F1 $helvetica 0 R $polices >> $ressources >> '
        '/Contents $c 0 R >>'));
  }

  Uint8List fin() {
    final pages = objets.length + 1;
    for (final p in _pages) {
      objets[p - 1] = objets[p - 1].replaceFirst('PAGES', '$pages 0 R');
    }
    ajoute('<< /Type /Pages /Kids [${_pages.map((p) => '$p 0 R').join(' ')}] '
        '/Count ${_pages.length} >>');
    objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
    return pdfObjets(objets, flux);
  }
}

/// Affiche le glyphe `a` de /T3 [fois] fois.
String _affiche(int fois) => 'BT /T3 12 Tf 40 600 Td (${'a' * fois}) Tj ET';

/// Une page qui affiche [fois] fois le glyphe d'une Type3 de [n] × [motif].
Uint8List _glypheParTf(String motif, int n, {int fois = 1}) {
  final pdf = _Pdf();
  final t3 = pdf.type3(motif, n);
  pdf.page(_affiche(fois), polices: '/T3 $t3 0 R');
  return pdf.fin();
}

String _lire(Uint8List pdf) => switch (ingestPdf(pdf)) {
      IngestRefused(:final code) => code ?? 'refus sans motif',
      IngestedText(:final text) => 'texte:$text',
    };

void main() {
  group('témoin de la sonde de #910 : refusé avec motif', () {
    test('glyphe de 15 000 000 × q, affiché une fois', () async {
      final (code, duree) = await ingestionSousDelai(
          _glypheParTf('q\n', 15000000),
          delai: const Duration(seconds: 20));
      expect(code, _motif);
      // Indicatif : le refus est pris avant toute exécution par la
      // bibliothèque (13 s et 3 Go sur `main`). Borne large pour la CI.
      expect(duree, lessThan(const Duration(seconds: 5)));
    });
  });

  group('au-delà du budget : refusés', () {
    test('glyphe de 1 100 000 × q', () {
      expect(_lire(_glypheParTf('q\n', 1100000)), _motif);
    });

    for (final (nom, chaine) in const [
      ('échappement octal', r'(\141)'),
      ('chaîne hexadécimale', '<61>'),
      ('tableau TJ', '[(x) -10 <61>] TJ'),
      ('apostrophe', "(a) '"),
    ]) {
      test('glyphe de 1 100 000 × q affiché par $nom', () {
        final pdf = _Pdf();
        final t3 = pdf.type3('q\n', 1100000);
        final op = chaine.endsWith('TJ') || chaine.endsWith("'") ? '' : ' Tj';
        pdf.page('BT /T3 12 Tf 40 600 Td 12 TL $chaine$op ET',
            polices: '/T3 $t3 0 R');
        expect(_lire(pdf.fin()), _motif);
      });
    }

    test('police posée par la page, chaîne affichée par un formulaire', () {
      // Un formulaire hérite de l'état graphique de son appelant, police
      // comprise.
      final pdf = _Pdf();
      final t3 = pdf.type3('q\n', 1100000);
      final x = pdf.ajoute(
          '<< /Type /XObject /Subtype /Form '
          '/BBox [0 0 600 850] /Length 20 >>',
          latin1.encode('BT (a) Tj ET'.padRight(20)));
      pdf.page('BT /T3 12 Tf ET /X Do',
          polices: '/T3 $t3 0 R', ressources: '/XObject << /X $x 0 R >>');
      expect(_lire(pdf.fin()), _motif);
    });

    test('glyphe de 600 000 × (A) Tj (1,2 million de lexèmes)', () {
      expect(_lire(_glypheParTf('(A) Tj\n', 600000)), _motif);
    });

    test('page et glyphe de 600 000 lexèmes chacun', () {
      final pdf = _Pdf();
      final t3 = pdf.type3('q\n', 600000);
      pdf.page('${'q Q\n' * 300000}${_affiche(1)}', polices: '/T3 $t3 0 R');
      expect(_lire(pdf.fin()), _motif);
    });

    test('deux Type3 de 600 000 lexèmes chacune', () {
      final pdf = _Pdf();
      final t3 = pdf.type3('q\n', 600000);
      final t4 = pdf.type3('Q\n', 600000);
      pdf.page('${_affiche(1)} BT /T4 12 Tf 40 500 Td (a) Tj ET',
          polices: '/T3 $t3 0 R /T4 $t4 0 R');
      expect(_lire(pdf.fin()), _motif);
    });

    test('même Type3 sur deux pages : comptée pour chacune', () {
      // Page 1 : glyphe de 600 000 lexèmes, lu. Page 2 : le même glyphe
      // (mesuré pour le document sur la page 1) et 500 000 lexèmes de page.
      final pdf = _Pdf();
      final t3 = pdf.type3('q\n', 600000);
      pdf.page(_affiche(1), polices: '/T3 $t3 0 R');
      pdf.page('${'q Q\n' * 250000}${_affiche(1)}', polices: '/T3 $t3 0 R');
      expect(_lire(pdf.fin()), _motif);
    });

    test('Type3 vue par gs sur la page 1, nommée par Tf sur la page 2', () {
      final pdf = _Pdf();
      final t3 = pdf.type3('q\n', 1100000);
      final g0 = pdf.ajoute('<< /Type /ExtGState /Font [$t3 0 R 12] >>');
      pdf.page('/G0 gs BT 40 600 Td (a) Tj ET',
          ressources: '/ExtGState << /G0 $g0 0 R >>');
      pdf.page(_affiche(1), polices: '/T3 $t3 0 R');
      expect(_lire(pdf.fin()), _motif);
    });
  });

  group('sous le budget : lus comme sur main', () {
    test('glyphe de 900 000 × q', () {
      expect(_lire(_glypheParTf('q\n', 900000)), startsWith('texte:$_phrase'));
    });

    test('glyphe de 600 000 × q affiché 20 fois dans le même état', () {
      // Exécuté une fois puis réimprimé par la bibliothèque : compté une
      // fois.
      expect(_lire(_glypheParTf('q\n', 600000, fois: 20)),
          startsWith('texte:$_phrase'));
    });

    test('glyphe de 1 100 000 × q, code jamais affiché', () {
      final pdf = _Pdf();
      final t3 = pdf.type3('q\n', 1100000);
      pdf.page('BT /T3 12 Tf 40 600 Td (xyz) Tj ET', polices: '/T3 $t3 0 R');
      expect(_lire(pdf.fin()), startsWith('texte:$_phrase'));
    });

    test('glyphe de 900 000 × q hors de /Differences : jamais exécuté', () {
      // Le code 98 (b) est affiché, mais seul 97 (a) mène à une procédure.
      final pdf = _Pdf();
      final t3 = pdf.type3('q\n', 900000);
      final g = pdf.ajouteFlux('1000 0 d0\n${'q\n' * 900000}');
      pdf.objets[t3 - 1] = pdf.objets[t3 - 1]
          .replaceFirst('/CharProcs << ', '/CharProcs << /b $g 0 R ');
      pdf.page('BT /T3 12 Tf 40 600 Td (abbb) Tj ET', polices: '/T3 $t3 0 R');
      expect(_lire(pdf.fin()), startsWith('texte:$_phrase'));
    });

    test('Type3 saine de 50 glyphes, sur 3 pages', () {
      final pdf = _Pdf();
      final procs = StringBuffer();
      final noms = StringBuffer();
      for (var i = 0; i < 50; i++) {
        final g = pdf.ajouteFlux('1000 0 0 0 1000 1000 d1\n'
            '${'0 0 m 500 1000 l 1000 0 l h f\n' * 20}');
        procs.write('/g$i $g 0 R ');
        noms.write('/g$i ');
      }
      final t3 = pdf.ajoute('<< /Type /Font /Subtype /Type3 '
          '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
          '/CharProcs << $procs>> '
          '/Encoding << /Type /Encoding /Differences [40 $noms] >> '
          '/FirstChar 40 /LastChar 89 /Widths [${'1000 ' * 50}] >>');
      for (var p = 0; p < 3; p++) {
        pdf.page(
            'BT /T3 12 Tf 40 600 Td '
            '(${String.fromCharCodes([
                  for (var c = 40; c < 90; c++) c
                ]).replaceAll('(', r'\(').replaceAll(')', r'\)')}) '
            'Tj ET',
            polices: '/T3 $t3 0 R');
      }
      expect(_lire(pdf.fin()), startsWith('texte:$_phrase'));
    });

    test('Type3 de 1 100 000 lexèmes choisie par gs : non exécutée, lue', () {
      final pdf = _Pdf();
      final t3 = pdf.type3('q\n', 1100000);
      final g0 = pdf.ajoute('<< /Type /ExtGState /Font [$t3 0 R 12] >>');
      pdf.page('/G0 gs BT 40 600 Td (a) Tj ET',
          ressources: '/ExtGState << /G0 $g0 0 R >>');
      expect(_lire(pdf.fin()), startsWith('texte:$_phrase'));
    });

    test('Type3 de 1 100 000 lexèmes déclarée, jamais nommée : lue', () {
      final pdf = _Pdf();
      final t3 = pdf.type3('q\n', 1100000);
      pdf.page('', polices: '/T3 $t3 0 R');
      expect(_lire(pdf.fin()), startsWith('texte:$_phrase'));
    });
  });

  group('stringByteCounts : octets affichables', () {
    Map<int, int> releve(String contenu) {
      final c = List<int>.filled(256, 0);
      stringByteCounts(Uint8List.fromList(latin1.encode(contenu)), c);
      return {
        for (var k = 0; k < 256; k++)
          if (c[k] > 0) k: c[k]
      };
    }

    test('chaîne littérale, parenthèses imbriquées et échappements', () {
      expect(releve(r'(a(b)\)\141\n) Tj'),
          {0x61: 2, 0x28: 1, 0x62: 1, 0x29: 2, 0x0A: 1});
    });
    test('fin de ligne échappée, octal sur un et trois chiffres', () {
      expect(releve('(a\\\r\nb\\7\\0618) Tj'),
          {0x61: 1, 0x62: 1, 0x07: 1, 0x31: 1, 0x38: 1});
    });
    test('chaîne hexadécimale, blancs, chiffre final seul', () {
      expect(releve('<61 62 6>Tj'), {0x61: 1, 0x62: 1, 0x60: 1});
    });
    test('dictionnaire et opérateurs : rien', () {
      expect(releve('<< /W 1 >> BDC 0 0 m 1 1 l S EMC'), isEmpty);
    });
    test('hexadécimale interrompue : la chaîne qui suit est relevée', () {
      expect(releve('<6 (ab) Tj'), {0x60: 1, 0x61: 1, 0x62: 1});
    });
  });

  test('budget levé : le glyphe de 1 100 000 × q est lu', () {
    final r = ingestPdf(_glypheParTf('q\n', 1100000),
        source: const PdfGraphicsTextSource(maxTokensPerPage: 2000000));
    expect(r, isA<IngestedText>());
  });

  test('le motif est celui de P2-503', () {
    expect(pdfRefusalTooManyOperators, _motif);
  });
}
