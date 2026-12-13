import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-616 (décision 133) : le coût d'une ombre dépend de sa taille.
///
/// Sonde de #1009 (défaut ancien, vu aussi sur `main`) : P2-610 pèse
/// chaque `sh` 128 unités, quel que soit l'objet qu'il peint. Or
/// `pdf_graphics` 16.2.0 évalue la fonction de l'ombre à chaque `sh` (33
/// à 61 fois pour une ombre axiale ou radiale, 625 fois pour une ombre de
/// type 1) et redécode le maillage d'une ombre de types 4 à 7 à chaque
/// `sh`. Mesures de la sonde : une page de 1 000 `sh` à fonction
/// PostScript de 3 000 opérations lue en 6,5 s ; 20 pages de 200 `sh` sur
/// un maillage de 5 000 triangles en 18,4 s ; un motif d'ombre peint par
/// `scn … f`, sans aucun `sh`, 20 000 fois sur 20 pages, en 13 s.
///
/// Jugé sans horloge (P2-601, P2-603), comme les tests de P2-610 :
/// l'issue, et le nombre de pages remises à `pdf_graphics`
/// ([PdfMeasureWork.pagesExtracted]). Une page refusée par la marche n'est
/// jamais exécutée.
///
/// Contenu synthétique : seul « Patient ZORGLUB Norbert », inventé.

const _motif = 'plafond_operateurs';
const _entete = 'BT /F1 12 Tf 72 720 Td (Patient ZORGLUB Norbert) Tj ET';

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

  /// Fonction PostScript (type 4) de [paires] couples `0.5 mul 0.25 add`,
  /// soit 2 × [paires] opérations, à [entrees] entrées et 3 sorties.
  int fonctionPs(int paires, {int entrees = 1}) {
    final corps = List.filled(paires, '0.5 mul 0.25 add').join(' ');
    final code =
        entrees == 2 ? '{ add 0.5 mul $corps dup dup }' : '{ $corps dup dup }';
    final domaine = entrees == 2 ? '[0 1 0 1]' : '[0 1]';
    return ajouteFlux(latin1.encode(code),
        dict: '/FunctionType 4 /Domain $domaine /Range [0 1 0 1 0 1]');
  }

  /// Ombre axiale (type 2) de fonction [f].
  int axiale(int f) => ajoute('<< /ShadingType 2 /ColorSpace /DeviceRGB '
      '/Coords [0 0 595 0] /Function $f 0 R /Extend [true true] >>');

  /// Ombre de type 1 (fonction à deux entrées) de fonction [f].
  int typeUn(int f) => ajoute('<< /ShadingType 1 /ColorSpace /DeviceRGB '
      '/Domain [0 1 0 1] /Matrix [595 0 0 842 0 0] /Function $f 0 R >>');

  /// Maillage libre (type 4) de [triangles] triangles, sommets à
  /// coordonnées de 16 bits et couleur RVB de 8 bits (8 octets par sommet),
  /// tirés d'un générateur à congruence de graine fixe.
  int maillage(int triangles) {
    final octets = <int>[];
    var x = 42;
    int suivant() => x = (x * 1103515245 + 12345) & 0x7fffffff;
    for (var i = 0; i < triangles * 3; i++) {
      octets
        ..add(0)
        ..add(suivant() & 0xff)
        ..add(suivant() & 0xff)
        ..add(suivant() & 0xff)
        ..add(suivant() & 0xff)
        ..add(suivant() & 0xff)
        ..add(suivant() & 0xff)
        ..add(suivant() & 0xff);
    }
    return ajouteFlux(octets,
        dict: '/ShadingType 4 /ColorSpace /DeviceRGB /BitsPerCoordinate 16 '
            '/BitsPerComponent 8 /BitsPerFlag 8 '
            '/Decode [0 595 0 842 0 1 0 1 0 1]');
  }

  /// [pages] pages qui citent toutes le contenu [contenu], avec la police
  /// et les ressources [ressources].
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

/// [sh] `/S0 sh` par page, sur [pages] pages, l'ombre étant fabriquée par
/// [ombre].
Uint8List _sh(int Function(_Pdf) ombre, int sh, int pages) {
  final pdf = _Pdf();
  final o = ombre(pdf);
  return pdf.pages(pages, '/S0 sh ' * sh, '/Shading << /S0 $o 0 R >>');
}

/// Motif d'ombre (`/PatternType 2`) peint par [f] remplissages par page,
/// sans aucun `sh`.
Uint8List _motifPeint(int Function(_Pdf) ombre, int f, int pages,
    {String peinture = '0 0 10 10 re f '}) {
  final pdf = _Pdf();
  final o = ombre(pdf);
  final p = pdf.ajoute('<< /PatternType 2 /Shading $o 0 R >>');
  return pdf.pages(pages, '/Pattern cs /P0 scn ${peinture * f}',
      '/Pattern << /P0 $p 0 R >>');
}

/// Le même motif peint [f] fois dans un formulaire `/X` dessiné [dessins]
/// fois sur une page : compté par l'exécution à blanc, pas par le lexique
/// des contenus de la page.
Uint8List _motifFormulaire(int f, int dessins) {
  final pdf = _Pdf();
  final o = pdf.axiale(pdf.fonctionPs(10));
  final p = pdf.ajoute('<< /PatternType 2 /Shading $o 0 R >>');
  final x = pdf.ajouteFlux(
      latin1.encode('/Pattern cs /P0 scn ${'0 0 10 10 re f ' * f}'),
      dict: '/Type /XObject /Subtype /Form /BBox [0 0 595 842] '
          '/Resources << /Pattern << /P0 $p 0 R >> >>');
  return pdf.pages(
      1, List.filled(dessins, '/X Do').join(' '), '/XObject << /X $x 0 R >>');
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
  group('formes de la sonde de #1009 : refusées tôt', () {
    test('1 page de 1 000 sh, fonction PostScript de 3 000 opérations', () {
      // Sur `main` : lue en 6,5 s.
      final (code, w) =
          _ingere(_sh((p) => p.axiale(p.fonctionPs(1500)), 1000, 1));
      expect(code, _motif);
      expect(w.pagesExtracted, 0);
    });
    test('20 pages de 200 sh sur un maillage de 5 000 triangles', () {
      // Sur `main` : lues en 18,4 s.
      final (code, w) = _ingere(_sh((p) => p.maillage(5000), 200, 20));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(1));
    });
    test('motif d\'ombre peint par scn f, 20 000 fois sur 20 pages', () {
      // Sur `main` : lues en 13 s.
      final (code, w) =
          _ingere(_motifPeint((p) => p.axiale(p.fonctionPs(10)), 20000, 20));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(2));
    });
    test('motif d\'ombre peint 100 000 fois sur 1 page : refusé par la marche',
        () {
      // Sonde de #1009, 2e passage, H20 : lue en 3,3 s.
      final (code, w) =
          _ingere(_motifPeint((p) => p.axiale(p.fonctionPs(10)), 100000, 1));
      expect(code, _motif);
      expect(w.pagesExtracted, 0);
    });
    test('motif d\'ombre à fonction longue peint 1 000 fois', () {
      final (code, w) =
          _ingere(_motifPeint((p) => p.axiale(p.fonctionPs(1500)), 1000, 1));
      expect(code, _motif);
      expect(w.pagesExtracted, 0);
    });
    test('motif d\'ombre peint 1 000 fois dans un formulaire dessiné 100 fois',
        () {
      final (code, w) = _ingere(_motifFormulaire(1000, 100));
      expect(code, _motif);
      expect(w.pagesExtracted, 0);
    });
    test('2 000 sh d\'une ombre de type 1', () {
      // Sonde de #1009, 2e passage, H45/H15 : 625 évaluations par `sh`.
      final (code, w) =
          _ingere(_sh((p) => p.typeUn(p.fonctionPs(1, entrees: 2)), 2000, 1));
      expect(code, _motif);
      expect(w.pagesExtracted, 0);
    });
  });

  group('ombres saines : lues', () {
    test('1 page de 20 sh sur un maillage de 1 000 triangles', () {
      final (code, w) = _ingere(_sh((p) => p.maillage(1000), 20, 1));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 1);
    });
    test('30 pages de 3 sh sur un maillage de 200 triangles', () {
      final (code, w) = _ingere(_sh((p) => p.maillage(200), 3, 30));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 30);
    });
    test('20 pages de 100 sh à fonction PostScript de 100 opérations', () {
      final (code, w) =
          _ingere(_sh((p) => p.axiale(p.fonctionPs(50)), 100, 20));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 20);
    });
    test('50 pages d\'un motif d\'ombre peint 5 fois', () {
      final (code, w) =
          _ingere(_motifPeint((p) => p.axiale(p.fonctionPs(10)), 5, 50));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 50);
    });
    test('1 page d\'un motif d\'ombre peint 2 000 fois', () {
      final (code, w) =
          _ingere(_motifPeint((p) => p.axiale(p.fonctionPs(10)), 2000, 1));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 1);
    });
    test('motif d\'ombre peint 10 fois dans un formulaire dessiné 20 fois', () {
      final (code, w) = _ingere(_motifFormulaire(10, 20));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 1);
    });
    test('1 page de 20 sh d\'une ombre de type 1', () {
      final (code, w) =
          _ingere(_sh((p) => p.typeUn(p.fonctionPs(1, entrees: 2)), 20, 1));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 1);
    });
  });
}
