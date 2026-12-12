import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-589 (décision 122) : affichages répétés d'un glyphe Type3 dans un même
/// état.
///
/// Mesure de #971 (`bench/mesure_affichages_repetes.py`, graine 42) : un
/// glyphe Type3 affiché 10 000 000 de fois sous une seule taille et une
/// seule matrice était lu sur `main` en 5 à 6 s et 1,2 Go, sans refus. Le
/// modèle de #943 compte une exécution du glyphe par état ; or la
/// bibliothèque refait, pour chaque code affiché, le placement du glyphe
/// gardé et l'extraction de son caractère (environ 520 ns et 120 octets par
/// code, droite de la mesure). Les affichages de glyphes Type3 d'une page
/// sont désormais comptés, rejeux compris (ceux des carreaux au quart), et la
/// page est refusée `plafond_operateurs` au-delà de 2 000 000.
///
/// Contenu synthétique : textes inventés.

const _motif = 'plafond_operateurs';
const _phrase = 'Ligne de texte synthetique pour une feuille';

/// Constructeur minimal : le catalogue est l'objet 1.
final class _Pdf {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];

  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  int ajouteFlux(String contenu, {String dict = ''}) {
    final z = zlibOctets(latin1.encode(contenu));
    return ajoute('<< $dict /Filter /FlateDecode /Length ${z.length} >>', z);
  }

  late final int helvetica =
      ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
          '/Encoding /WinAnsiEncoding >>');

  /// Police Type3 dont le glyphe `A` (code 65) est un tracé court.
  late final int type3 = () {
    final g = ajouteFlux('1000 0 d0 0 0 m 500 0 l 500 700 l h f');
    return ajoute('<< /Type /Font /Subtype /Type3 '
        '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
        '/CharProcs << /A $g 0 R >> '
        '/Encoding << /Type /Encoding /Differences [65 /A] >> '
        '/FirstChar 65 /LastChar 65 /Widths [1000] >>');
  }();

  final _pages = <int>[];

  void page(String contenu, {String ressources = ''}) {
    final c = ajouteFlux('BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n$contenu\n');
    _pages.add(ajoute('<< /Type /Page /Parent PAGES /MediaBox [0 0 600 850] '
        '/Resources << /Font << /F1 $helvetica 0 R /T3 $type3 0 R >> '
        '$ressources >> /Contents $c 0 R >>'));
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

/// Page qui affiche [codes] fois `A` en Type3, en [chaines] chaînes `Tj`,
/// sous un seul état (témoins de `bench/mesure_affichages_repetes.py`).
Uint8List _affichages(int codes, {int chaines = 1}) {
  final pdf = _Pdf();
  final chaine = '(${'A' * (codes ~/ chaines)}) Tj';
  pdf.page('BT /T3 10 Tf ${List.filled(chaines, chaine).join(' ')} ET');
  return pdf.fin();
}

/// Page remplie (600 × 600) par un motif au pas de 10 dont la cellule
/// affiche [codes] fois `A` en Type3.
Uint8List _motifRejoue(int codes) {
  final pdf = _Pdf();
  final cellule = latin1.encode('BT /T3 10 Tf 0 0 Td (${'A' * codes}) Tj ET');
  final motif = pdf.ajoute(
      '<< /Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 '
      '/BBox [0 0 10 10] /XStep 10 /YStep 10 '
      '/Resources << /Font << /T3 ${pdf.type3} 0 R >> >> '
      '/Length ${cellule.length} >>',
      cellule);
  pdf.page('/Pattern cs /P scn 0 0 600 600 re f',
      ressources: '/Pattern << /P $motif 0 R >>');
  return pdf.fin();
}

Future<void> _refuse(Uint8List pdf) async {
  final (code, duree) =
      await ingestionSousDelai(pdf, delai: const Duration(seconds: 30));
  expect(code, _motif);
  // Fiche : refus en moins de 1 s (mesuré sur la machine de la PR, voir sa
  // description). Borne large pour une CI partagée ; `main` lisait ces
  // témoins en 1,5 à 6 s.
  expect(duree, lessThan(const Duration(seconds: 3)));
}

Future<void> _lu(Uint8List pdf) async {
  final (code, _) =
      await ingestionSousDelai(pdf, delai: const Duration(seconds: 30));
  expect(code, startsWith('texte:$_phrase'));
}

void main() {
  group('affichages répétés au-delà du plafond : refusés avec motif', () {
    test('témoin de #971 : 10 000 000 de codes en une chaîne',
        () => _refuse(_affichages(10000000)));

    test('10 000 000 de codes en 1 000 chaînes',
        () => _refuse(_affichages(10000000, chaines: 1000)));

    test('3 000 000 de codes en une chaîne',
        () => _refuse(_affichages(3000000)));

    test('2 000 001 codes en tableau TJ', () {
      final pdf = _Pdf();
      final moitie = 'A' * 1000000;
      pdf.page('BT /T3 10 Tf [($moitie) -10 ($moitie) (A)] TJ ET');
      return _refuse(pdf.fin());
    });

    test('formulaire de 1 000 codes dessiné 3 000 fois dans le même état', () {
      // Le formulaire est mémorisé (#943) : sa seconde exécution ne coûte
      // pas de lexème de glyphe, mais ses codes sont réaffichés.
      final pdf = _Pdf();
      final x = pdf.ajouteFlux('BT /T3 10 Tf (${'A' * 1000}) Tj ET',
          dict: '/Type /XObject /Subtype /Form /BBox [0 0 600 850]');
      pdf.page(List.filled(3000, '/X Do').join(' '),
          ressources: '/XObject << /X $x 0 R >>');
      return _refuse(pdf.fin());
    });

    test('cellule de motif de 3 000 codes rejouée sur 3 969 carreaux', () {
      // 600 × 600 au pas de 10 : 63 × 63 carreaux, chacun refait le texte
      // de la cellule (P2-580) : près de 12 millions de rejeux, comptés au
      // quart (lu en 1,8 s sur `main`).
      return _refuse(_motifRejoue(3000));
    });
  });

  group('sous le plafond : lus comme sur main', () {
    test('1 000 000 de codes en une chaîne', () => _lu(_affichages(1000000)));

    test('1 000 000 de codes en 1 000 chaînes',
        () => _lu(_affichages(1000000, chaines: 1000)));

    test('1 900 000 codes en une chaîne', () => _lu(_affichages(1900000)));

    test('cellule de motif de 1 000 codes rejouée sur 3 969 carreaux', () {
      // Près de 4 millions de rejeux, lus en 0,6 s et 24 Mo sur `main` :
      // comptés au quart, sous le plafond.
      return _lu(_motifRejoue(1000));
    });

    test('formulaire de 1 000 codes dessiné 100 fois', () {
      final pdf = _Pdf();
      final x = pdf.ajouteFlux('BT /T3 10 Tf (${'A' * 1000}) Tj ET',
          dict: '/Type /XObject /Subtype /Form /BBox [0 0 600 850]');
      pdf.page(List.filled(100, '/X Do').join(' '),
          ressources: '/XObject << /X $x 0 R >>');
      return _lu(pdf.fin());
    });

    // Le plafond de P2-589 reste par page : une page de 1 500 000 codes est
    // lue. Deux pages, lues sur `main` en 1,7 s, sont refusées par le budget
    // du document (P2-602, reprise 1 de #999 : 1 500 000 octets de chaîne
    // par page, au-delà de la part de deux pages), à la deuxième page.
    test('plafond par page : une page de 1 500 000 codes', () {
      final pdf = _Pdf()..page('BT /T3 10 Tf (${'A' * 1500000}) Tj ET');
      return _lu(pdf.fin());
    });

    test('deux pages de 1 500 000 codes : budget du document (P2-602)',
        () async {
      final pdf = _Pdf();
      final chaine = 'BT /T3 10 Tf (${'A' * 1500000}) Tj ET';
      pdf
        ..page(chaine)
        ..page(chaine);
      final (code, _) = await ingestionSousDelai(pdf.fin(),
          delai: const Duration(seconds: 30));
      expect(code, _motif);
    });
  });
}
