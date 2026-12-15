import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-617 (décision 134) : chaque `sh` et chaque peinture sous un motif
/// d'ombre pèsent **leur propre** ombre, et non l'ombre la plus lourde de
/// la page.
///
/// Sonde de #1014 (6 REFUS NOUVEAU) : P2-616 multipliait tous les `sh` de
/// la page par le poids de l'ombre la plus lourde de la page, et toutes les
/// peintures sous motif par le motif d'ombre le plus lourd. Une page qui
/// peint une fois un maillage de Coons de 100 carreaux, puis 200 dégradés
/// axiaux simples, se lisait en 6 ms sur la base de #1014 et était refusée
/// `plafond_operateurs` sur sa tête : chaque dégradé simple y pesait le
/// maillage.
///
/// Les formes hostiles restent refusées : un nom que la marche ne sait pas
/// résoudre comme la bibliothèque (nom échappé par `#`, premier opérande
/// qui n'est pas le nom relevé) pèse l'ombre la plus lourde de la page,
/// comme avant (« un de trop, jamais un de moins »).
///
/// Jugé sans horloge (P2-601, P2-603), comme les tests de P2-610 et de
/// P2-616 : l'issue, et le nombre de pages remises à `pdf_graphics`
/// ([PdfMeasureWork.pagesExtracted]).
///
/// Contenu synthétique : seul « Patient ZORGLUB Norbert », inventé.

const _motif = 'plafond_operateurs';
const _entete = 'BT /F1 12 Tf 72 720 Td (Patient ZORGLUB Norbert) Tj ET';
const _lu = 'texte:Patient ZORGLUB Norbert';

/// Constructeur minimal : le catalogue est l'objet 1.
final class _Pdf {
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

  late final int helvetica =
      ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
          '/Encoding /WinAnsiEncoding >>');

  /// Fonction PostScript (type 4) de 2 × [paires] opérations.
  int fonctionPs(int paires) {
    final corps = List.filled(paires, '0.5 mul 0.25 add').join(' ');
    return ajouteFlux(latin1.encode('{ $corps dup dup }'),
        dict: '/FunctionType 4 /Domain [0 1] /Range [0 1 0 1 0 1]');
  }

  /// Ombre axiale (type 2) à fonction exponentielle (type 2) : le dégradé
  /// simple des pages mixtes de la sonde de #1014.
  late final int axialeSimple =
      ajoute('<< /ShadingType 2 /ColorSpace /DeviceRGB '
          '/Coords [0 0 595 0] /Function << /FunctionType 2 /Domain [0 1] '
          '/C0 [1 0 0] /C1 [0 0 1] /N 1 >> /Extend [true true] >>');

  /// Ombre axiale de fonction [f].
  int axiale(int f) => ajoute('<< /ShadingType 2 /ColorSpace /DeviceRGB '
      '/Coords [0 0 595 0] /Function $f 0 R /Extend [true true] >>');

  int _graine = 42;
  int _octet() =>
      (_graine = (_graine * 1103515245 + 12345) & 0x7fffffff) >> 8 & 0xff;

  /// Maillage libre (type 4) de [triangles] triangles (8 octets par
  /// sommet), graine fixe.
  int maillage(int triangles) {
    final octets = <int>[];
    for (var i = 0; i < triangles * 3; i++) {
      octets.add(0);
      for (var j = 0; j < 7; j++) {
        octets.add(_octet());
      }
    }
    return ajouteFlux(octets,
        dict: '/ShadingType 4 /ColorSpace /DeviceRGB /BitsPerCoordinate 16 '
            '/BitsPerComponent 8 /BitsPerFlag 8 '
            '/Decode [0 595 0 842 0 1 0 1 0 1]');
  }

  /// Carreaux de Coons (type 6) : [carreaux] carreaux de 61 octets (drapeau,
  /// 12 points de 16 bits, 4 couleurs RVB de 8 bits), graine fixe.
  int coons(int carreaux) {
    final octets = <int>[];
    for (var i = 0; i < carreaux; i++) {
      octets.add(0);
      for (var j = 0; j < 60; j++) {
        octets.add(_octet());
      }
    }
    return ajouteFlux(octets,
        dict: '/ShadingType 6 /ColorSpace /DeviceRGB /BitsPerCoordinate 16 '
            '/BitsPerComponent 8 /BitsPerFlag 8 '
            '/Decode [0 595 0 842 0 1 0 1 0 1]');
  }

  /// [pages] pages qui citent toutes le contenu [contenu].
  Uint8List pages(int pages, String contenu, String ressources) {
    final c = ajouteFlux(latin1.encode('$_entete\n$contenu'));
    final helv = helvetica;
    final arbre = objets.length + pages + 1;
    final kids = <int>[];
    for (var i = 0; i < pages; i++) {
      kids.add(ajoute('<< /Type /Page /Parent $arbre 0 R '
          '/MediaBox [0 0 595 842] /Resources << '
          '/Font << /F1 $helv 0 R >> $ressources >> /Contents $c 0 R >>'));
    }
    ajoute('<< /Type /Pages /Kids [${kids.map((k) => '$k 0 R').join(' ')}] '
        '/Count $pages >>');
    objets[0] = '<< /Type /Catalog /Pages $arbre 0 R >>';
    return pdfObjets(objets, flux);
  }
}

/// Une ombre lourde peinte une fois par `sh` (sous un découpage), puis
/// [legers] `sh` d'un dégradé simple, sur [pages] pages.
Uint8List _shMeles(int Function(_Pdf) lourde, int legers, int pages) {
  final pdf = _Pdf();
  final l = lourde(pdf);
  final s = pdf.axialeSimple;
  return pdf.pages(pages, 'q 0 0 10 10 re W n /S1 sh Q ${'/S0 sh ' * legers}',
      '/Shading << /S0 $s 0 R /S1 $l 0 R >>');
}

/// Un motif d'ombre lourd peint une fois, sur [cote] pt de côté, puis
/// [legers] remplissages sous un motif d'ombre simple, sur [pages] pages.
Uint8List _motifsMeles(int Function(_Pdf) lourde, int legers, int pages,
    {int cote = 10}) {
  final pdf = _Pdf();
  final l = pdf.ajoute('<< /PatternType 2 /Shading ${lourde(pdf)} 0 R >>');
  final s = pdf.ajoute('<< /PatternType 2 /Shading ${pdf.axialeSimple} 0 R >>');
  return pdf.pages(
      pages,
      '/Pattern cs /P1 scn 0 0 $cote $cote re f '
          '/P0 scn ${'0 0 10 10 re f ' * legers}',
      '/Pattern << /P0 $s 0 R /P1 $l 0 R >>');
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
  group('pages mixtes de la sonde de #1014 : lues', () {
    test('motif Coons de 100 carreaux, puis 200 re f sous un motif simple', () {
      // Base de #1014 : lue en 6 ms ; tête de #1014 : refusée.
      final (code, w) = _ingere(_motifsMeles((p) => p.coons(100), 200, 1));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 1);
    });
    test('motif maillé de 500 triangles, puis 2 000 re f sous un motif simple',
        () {
      // Base de #1014 : lue en 16 ms.
      final (code, w) = _ingere(_motifsMeles((p) => p.maillage(500), 2000, 1));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 1);
    });
    test('10 pages : maillé de 5 000 triangles sur 1 pt, puis 2 000 re f', () {
      // Base de #1014 : lue en 195 ms.
      final (code, w) =
          _ingere(_motifsMeles((p) => p.maillage(5000), 2000, 10, cote: 1));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 10);
    });
    test('sh Coons de 100 carreaux, puis 200 sh simples', () {
      // Base de #1014 : lue en 6 ms.
      final (code, w) = _ingere(_shMeles((p) => p.coons(100), 200, 1));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 1);
    });
    test('10 pages : sh Coons de 100 carreaux, puis 50 sh simples', () {
      // Base de #1014 : lue en 33 ms.
      final (code, w) = _ingere(_shMeles((p) => p.coons(100), 50, 10));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 10);
    });
    test('5 pages : sh maillé de 500 triangles, puis 500 sh simples', () {
      // Base de #1014 : lue en 22 ms.
      final (code, w) = _ingere(_shMeles((p) => p.maillage(500), 500, 5));
      expect(code, startsWith(_lu));
      expect(w.pagesExtracted, 5);
    });
  });

  group('l\'ombre lourde, elle, pèse toujours son poids', () {
    test('1 000 sh lourds après un sh simple : refusés', () {
      final pdf = _Pdf();
      final l = pdf.axiale(pdf.fonctionPs(1500));
      final s = pdf.axialeSimple;
      final (code, w) = _ingere(pdf.pages(1, '/S0 sh ${'/S1 sh ' * 1000}',
          '/Shading << /S0 $s 0 R /S1 $l 0 R >>'));
      expect(code, _motif);
      expect(w.pagesExtracted, 0);
    });
    test(
        'premier opérande lourd, dernier simple : la bibliothèque prend le '
        'premier', () {
      // `_applyShading` lit `o[0]` : `/S1 /S0 sh` peint S1.
      final pdf = _Pdf();
      final l = pdf.axiale(pdf.fonctionPs(1500));
      final s = pdf.axialeSimple;
      final (code, w) = _ingere(pdf.pages(
          1, '/S1 /S0 sh ' * 1000, '/Shading << /S0 $s 0 R /S1 $l 0 R >>'));
      expect(code, _motif);
      expect(w.pagesExtracted, 0);
    });
    test('nom échappé (/S#31 = /S1) : pèse l\'ombre la plus lourde', () {
      // Le dictionnaire porte aussi une clé « S#31 » (écrite /S#2331) qui
      // désigne le dégradé simple, peint aussi une fois sous /S0 (son poids
      // est donc connu) : un relevé du nom brut se tromperait.
      final pdf = _Pdf();
      final l = pdf.axiale(pdf.fonctionPs(1500));
      final s = pdf.axialeSimple;
      final (code, w) = _ingere(pdf.pages(1, '/S0 sh ${'/S#31 sh ' * 1000}',
          '/Shading << /S0 $s 0 R /S#2331 $s 0 R /S1 $l 0 R >>'));
      expect(code, _motif);
      expect(w.pagesExtracted, 0);
    });
    test('motif lourd peint 1 000 fois après un motif simple : refusé', () {
      final pdf = _Pdf();
      final l = pdf.ajoute(
          '<< /PatternType 2 /Shading ${pdf.axiale(pdf.fonctionPs(1500))} 0 R >>');
      final s =
          pdf.ajoute('<< /PatternType 2 /Shading ${pdf.axialeSimple} 0 R >>');
      final (code, w) = _ingere(pdf.pages(
          1,
          '/Pattern cs /P0 scn 0 0 1 1 re f q /P1 scn '
              '${'0 0 10 10 re f ' * 1000} Q ${'0 0 10 10 re f ' * 10}',
          '/Pattern << /P0 $s 0 R /P1 $l 0 R >>'));
      expect(code, _motif);
      expect(w.pagesExtracted, 0);
    });
    test('motif lourd rétabli par Q : ses peintures pèsent le lourd', () {
      final pdf = _Pdf();
      final l = pdf.ajoute(
          '<< /PatternType 2 /Shading ${pdf.axiale(pdf.fonctionPs(1500))} 0 R >>');
      final s =
          pdf.ajoute('<< /PatternType 2 /Shading ${pdf.axialeSimple} 0 R >>');
      final (code, w) = _ingere(pdf.pages(
          1,
          '/Pattern cs /P1 scn q /P0 scn 0 0 1 1 re f Q '
              '${'0 0 10 10 re f ' * 1000}',
          '/Pattern << /P0 $s 0 R /P1 $l 0 R >>'));
      expect(code, _motif);
      expect(w.pagesExtracted, 0);
    });
    test('motif d\'ombre écrit en flux (/PatternType 2) : pesé aussi', () {
      // `pdf_graphics` ne traite en pavage qu'un flux de `/PatternType 1` :
      // ce flux-ci peint son `/Shading` à chaque remplissage.
      final pdf = _Pdf();
      final o = pdf.axiale(pdf.fonctionPs(1500));
      final p = pdf.ajouteFlux(latin1.encode('0 0 1 1 re f'),
          dict: '/PatternType 2 /Shading $o 0 R');
      final (code, w) = _ingere(pdf.pages(
          1,
          '/Pattern cs /P0 scn ${'0 0 10 10 re f ' * 1000}',
          '/Pattern << /P0 $p 0 R >>'));
      expect(code, _motif);
      expect(w.pagesExtracted, 0);
    });
    test('même nom, deux ressources : le formulaire hérite du motif lourd', () {
      // La page choisit /P0 (lourd chez elle) et dessine /X, qui a ses
      // propres ressources où /P0 est le motif simple, et peint 1 000 fois
      // avec le motif hérité ; puis un second formulaire /Y choisit /P0
      // dans ses ressources (simple) et dessine le même /X : la mémoire
      // des formulaires ne doit pas confondre les deux entrées. Un
      // formulaire vide /E, dessiné d'abord par la page et par /Y, rend les
      // deux états d'entrée de /X égaux en tout, sauf le motif.
      final pdf = _Pdf();
      final e = pdf.ajouteFlux(latin1.encode('n'),
          dict: '/Type /XObject /Subtype /Form /BBox [0 0 1 1]');
      final l = pdf.ajoute(
          '<< /PatternType 2 /Shading ${pdf.axiale(pdf.fonctionPs(1500))} 0 R >>');
      final s =
          pdf.ajoute('<< /PatternType 2 /Shading ${pdf.axialeSimple} 0 R >>');
      final x = pdf.ajouteFlux(latin1.encode('0 0 10 10 re f ' * 1000),
          dict: '/Type /XObject /Subtype /Form /BBox [0 0 595 842] '
              '/Resources << /Pattern << /P0 $s 0 R >> >>');
      final y = pdf.ajouteFlux(latin1.encode('/E Do /Pattern cs /P0 scn /X Do'),
          dict: '/Type /XObject /Subtype /Form /BBox [0 0 595 842] '
              '/Resources << /Pattern << /P0 $s 0 R >> '
              '/XObject << /X $x 0 R /E $e 0 R >> >>');
      final (code, w) = _ingere(pdf.pages(
          1,
          '/E Do /Y Do /Pattern cs /P0 scn /X Do',
          '/Pattern << /P0 $l 0 R >> '
              '/XObject << /X $x 0 R /Y $y 0 R /E $e 0 R >>'));
      expect(code, _motif);
      expect(w.pagesExtracted, 0);
    });
  });
}
