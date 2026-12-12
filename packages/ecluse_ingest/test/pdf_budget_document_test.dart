import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-602 (décision 126) : budget de lexèmes exécutés par **document**.
///
/// Sonde de #982 : le budget de lexèmes est compté par page (P2-503,
/// P2-564), et rien ne borne la somme des pages. La page la plus lente
/// trouvée (formulaire de 100 000 `n` dessiné 72 fois, au bord du budget
/// d'une page grâce au rabais de P2-590) se lit en 656 ms ; 6 pages
/// identiques se lisaient en 2,4 s et 20 pages en 7,4 s, sans refus. Le
/// tracé ouvert redessiné (20 000 `re` sans peinture × 72) montait à
/// 198 Mo sur une page.
///
/// Jugé sans horloge (P2-601, P2-603) : l'issue, et le nombre de pages
/// remises à `pdf_graphics` ([PdfMeasureWork.pagesExtracted]), dont
/// l'exécution coûte les secondes. Une page refusée par la marche ne l'est
/// pas.
///
/// Contenu synthétique : coordonnées tirées d'une graine explicite.

const _motif = 'plafond_operateurs';
const _entete = 'BT /F1 12 Tf 72 720 Td (Patient ZORGLUB Norbert) Tj ET';

/// Document de [pages] pages, chacune avec l'en-tête puis [dessins]
/// dessins du formulaire `/X` de contenu [corps], partagé par les pages.
Uint8List _document(int pages, String corps, int dessins) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  final helv = ajoute('<< /Type /Font /Subtype /Type1 '
      '/BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');
  final x = zlibOctets(latin1.encode(corps));
  final form = ajoute(
      '<< /Type /XObject /Subtype /Form /BBox [0 0 595 842] '
      '/Filter /FlateDecode /Length ${x.length} >>',
      x);
  final p =
      latin1.encode('$_entete\n${List.filled(dessins, '/X Do').join(' ')}');
  final contenu = ajoute('<< /Length ${p.length} >>', p);
  // Objet de l'arbre des pages : après les [pages] objets page.
  final arbre = objets.length + pages + 1;
  final kids = <int>[];
  for (var i = 0; i < pages; i++) {
    kids.add(ajoute('<< /Type /Page /Parent $arbre 0 R '
        '/MediaBox [0 0 595 842] /Resources << /Font << /F1 $helv 0 R >> '
        '/XObject << /X $form 0 R >> >> /Contents $contenu 0 R >>'));
  }
  ajoute('<< /Type /Pages /Kids [${kids.map((k) => '$k 0 R').join(' ')}] '
      '/Count $pages >>');
  objets[0] = '<< /Type /Catalog /Pages $arbre 0 R >>';
  return pdfObjets(objets, flux);
}

/// Page la plus lente de la sonde de #982 : 100 000 `n`.
final String _fins = 'n ' * 100000;

/// Tracé ouvert de la sonde de #982 : 20 000 `x y 3 2 re` sans peinture.
String _ouvert({int graine = 42}) {
  final r = Random(graine);
  final b = StringBuffer();
  for (var i = 0; i < 20000; i++) {
    b.write('${r.nextInt(595)} ${r.nextInt(842)} 3 2 re ');
  }
  return b.toString();
}

/// Document de [pages] pages de texte courant : 45 lignes par page, sans
/// formulaire.
Uint8List _texte(int pages, {int graine = 42}) {
  final r = Random(graine);
  const mots = [
    'le',
    'patient',
    'présente',
    'une',
    'amélioration',
    'clinique',
    'depuis',
    'la',
    'dernière',
    'consultation',
    'traitement',
    'poursuivi',
  ];
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  final helv = ajoute('<< /Type /Font /Subtype /Type1 '
      '/BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');
  final arbre = objets.length + 2 * pages + 1;
  final kids = <int>[];
  for (var i = 0; i < pages; i++) {
    final b = StringBuffer('BT /F1 10 Tf 12 TL 50 800 Td ');
    for (var l = 0; l < 45; l++) {
      final ligne =
          List.generate(12, (_) => mots[r.nextInt(mots.length)]).join(' ');
      b.write('($ligne) Tj T* ');
    }
    b.write('ET');
    final c = latin1.encode(b.toString());
    final contenu = ajoute('<< /Length ${c.length} >>', c);
    kids.add(ajoute('<< /Type /Page /Parent $arbre 0 R '
        '/MediaBox [0 0 595 842] /Resources << /Font << /F1 $helv 0 R >> >> '
        '/Contents $contenu 0 R >>'));
  }
  ajoute('<< /Type /Pages /Kids [${kids.map((k) => '$k 0 R').join(' ')}] '
      '/Count $pages >>');
  objets[0] = '<< /Type /Catalog /Pages $arbre 0 R >>';
  return pdfObjets(objets, flux);
}

/// Document de [pages] pages qui citent toutes le même flux de contenu
/// [contenu] (Helvetica en `/F1`) : la bibliothèque exécute ce contenu
/// pour chaque page (reprise 1 de #999).
Uint8List _pagesPartagees(int pages, String contenu) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  final helv = ajoute('<< /Type /Font /Subtype /Type1 '
      '/BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');
  final c = zlibOctets(latin1.encode(contenu));
  final ref = ajoute('<< /Filter /FlateDecode /Length ${c.length} >>', c);
  final arbre = objets.length + pages + 1;
  final kids = <int>[];
  for (var i = 0; i < pages; i++) {
    kids.add(ajoute('<< /Type /Page /Parent $arbre 0 R '
        '/MediaBox [0 0 595 842] /Resources << /Font << /F1 $helv 0 R >> >> '
        '/Contents $ref 0 R >>'));
  }
  ajoute('<< /Type /Pages /Kids [${kids.map((k) => '$k 0 R').join(' ')}] '
      '/Count $pages >>');
  objets[0] = '<< /Type /Catalog /Pages $arbre 0 R >>';
  return pdfObjets(objets, flux);
}

/// Page de 3 000 glyphes placés un à un (`1 0 0 1 x y Tm (c) Tj`), comme
/// un export qui positionne chaque caractère (sonde de #999, S2).
String _glyphesPlaces({int graine = 42}) {
  final r = Random(graine);
  final b = StringBuffer('$_entete\nBT /F1 9 Tf\n');
  for (var k = 0; k < 3000; k++) {
    b.write('1 0 0 1 ${40 + (k % 100) * 5} ${790 - (k ~/ 100) * 25} Tm '
        '(${String.fromCharCode(97 + r.nextInt(26))}) Tj\n');
  }
  b.write('ET');
  return b.toString();
}

/// Page de graphique : polyligne de [points] points et une légende (S4).
String _courbe(int points, {int graine = 42}) {
  final r = Random(graine);
  final b = StringBuffer('$_entete\n0.5 w 40 400 m\n');
  for (var k = 0; k < points; k++) {
    b.write('${(40 + k * 500 / points).toStringAsFixed(2)} '
        '${(200 + r.nextInt(40000) / 100).toStringAsFixed(2)} l\n');
  }
  b.write('S BT /F1 8 Tf 50 100 Td (Legende) Tj ET');
  return b.toString();
}

/// Page de texte vectorisé : 2 000 glyphes de 8 courbes, remplis (S5).
String _vectorise() {
  final b = StringBuffer('$_entete\n');
  for (var k = 0; k < 2000; k++) {
    final x = 40 + (k % 80) * 6, y = 780 - (k ~/ 80) * 28;
    b.write('$x $y m ');
    for (var j = 0; j < 8; j++) {
      b.write('${x + j} ${y + 2} ${x + j + 1} ${y + 4} ${x + j + 2} '
          '${y + j % 3} c ');
    }
    b.write('h f\n');
  }
  return b.toString();
}

/// Page de texte crénelé lettre à lettre (`TJ`), 60 lignes de 90 lettres.
String _crenage({int graine = 42}) {
  final r = Random(graine);
  final b = StringBuffer('$_entete\nBT /F1 9 Tf 11 TL 50 770 Td\n');
  for (var l = 0; l < 60; l++) {
    b.write('[');
    for (var k = 0; k < 90; k++) {
      b.write('(${String.fromCharCode(97 + r.nextInt(26))}) '
          '${r.nextInt(61) - 30} ');
    }
    b.write('] TJ T*\n');
  }
  b.write('ET');
  return b.toString();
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
  group('page seule de la sonde de #982 : toujours lue', () {
    test('100 000 n × 72', () {
      final (code, w) = _ingere(_document(1, _fins, 72));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 1);
    });
    test('tracé ouvert 20 000 re × 72', () {
      final (code, w) = _ingere(_document(1, _ouvert(), 72));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 1);
    });
  });

  group('document multipage hostile : refusé avant la 3e page', () {
    // Deux pages au plus remises à la bibliothèque : 2 × 656 ms sur la
    // machine de la sonde, sous les 2 s de la fiche.
    for (final pages in [3, 6, 20]) {
      test('$pages pages de 100 000 n × 72', () {
        final (code, w) = _ingere(_document(pages, _fins, 72));
        expect(code, _motif);
        expect(w.pagesExtracted, lessThanOrEqualTo(2));
      });
    }
    test('6 pages de tracé ouvert 20 000 re × 72', () {
      final (code, w) = _ingere(_document(6, _ouvert(), 72));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(2));
    });
  });

  test('deux pages de 100 000 n × 72 : refusé à la 2e (reprise 1)', () {
    // Sur la tête précédente, deux pages étaient lues (1 976 748 lexèmes,
    // sous les 2 000 000). Le redessin compte maintenant deux fois dans le
    // budget du document (environ 1 876 000 unités par page, 0,48 s) : la
    // deuxième page dépasse la part de deux pages (2 300 000).
    final (code, w) = _ingere(_document(2, _fins, 72));
    expect(code, _motif);
    expect(w.pagesExtracted, 1);
  });

  group('petit formulaire très redessiné (première sonde de #982)', () {
    // 4 rectangles pleins (24 lexèmes) : chaque dessin pèse dix lexèmes de
    // plus dans le budget du document ([_formRunTokens]).
    final r = Random(42);
    final petit =
        List.generate(4, (_) => '${r.nextInt(595)} ${r.nextInt(842)} 3 2 re f')
            .join(' ');
    test('198 700 dessins sur une page : lue (budgets de la page seuls)', () {
      final (code, w) = _ingere(_document(1, petit, 198700));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 1);
    });
    test('198 700 dessins sur 2 pages : refusé à la 2e', () {
      final (code, w) = _ingere(_document(2, petit, 198700));
      expect(code, _motif);
      expect(w.pagesExtracted, 1);
    });
    test('60 000 dessins : une page lue', () {
      final (code, w) = _ingere(_document(1, petit, 60000));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 1);
    });
    test('60 000 dessins sur 6 pages : refusé avant la 3e', () {
      final (code, w) = _ingere(_document(6, petit, 60000));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(2));
    });
  });

  group('documents sains : lus', () {
    test('200 pages de texte courant (plafond de pages)', () {
      final (code, w) = _ingere(_texte(200));
      expect(code, startsWith('texte:'));
      expect(w.pagesExtracted, 200);
      // Environ 29 000 lexèmes, et le poids de leurs chaînes (5 400 lignes
      // de 60 à 100 caractères) : environ 950 000 unités, loin du budget.
      expect(w.documentTokens, lessThan(2000000));
    });
    test('formulaire sain de #970 (100 000 traits × 10) sur 2 pages', () {
      final r = Random(42);
      final b = StringBuffer('0 0 m ');
      for (var i = 0; i < 100000 ~/ 3; i++) {
        b.write('${r.nextInt(595)} ${r.nextInt(842)} l ');
      }
      b.write('S');
      final (code, w) = _ingere(_document(2, b.toString(), 10));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 2);
    });
  });
  // Reprise 1 de #999 : sonde du 12 décembre, 17:50 UTC.
  group('documents sains longs (sonde de #999) : lus', () {
    // Sur la tête précédente (plafond fixe de 2 000 000), refusés
    // `plafond_operateurs` alors que `main` les lit en moins de 1,6 s.
    test('100 pages de 3 000 glyphes placés', () {
      final (code, w) = _ingere(_pagesPartagees(100, _glyphesPlaces()));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 100);
    });
    test('150 pages de graphique à 5 000 points', () {
      final (code, w) = _ingere(_pagesPartagees(150, _courbe(5000)));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 150);
    });
    test('40 pages de texte vectorisé', () {
      final (code, w) = _ingere(_pagesPartagees(40, _vectorise()));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 40);
    });
    test('200 pages de texte crénelé lettre à lettre', () {
      final (code, w) = _ingere(_pagesPartagees(200, _crenage()));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.pagesExtracted, 200);
    });
  });

  group('pages de texte court affiché (sonde de #999) : refus dès la 2e', () {
    // `(a) Tj` × 480 000 (960 000 lexèmes) : environ 0,85 à 1,2 s par page.
    // Sur la tête précédente, deux pages étaient lues (2,6 s) et la
    // troisième refusée après 2,5 à 2,9 s.
    final tj = '/F1 1 Tf ${'(a) Tj ' * 480000}';
    final tjBt = 'BT /F1 1 Tf ${'(a) Tj ' * 480000}ET';
    final tjTableau = 'BT /F1 1 Tf [${'(a) 1 ' * 320000}] TJ ET';
    test('H4 : 2 pages de (a) Tj', () {
      final (code, w) = _ingere(_pagesPartagees(2, tj));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(1));
    });
    test('H4b : 6 pages de (a) Tj dans BT … ET', () {
      final (code, w) = _ingere(_pagesPartagees(6, tjBt));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(1));
    });
    test('H6 : 3 pages d\'un TJ de 320 000 chaînes', () {
      final (code, w) = _ingere(_pagesPartagees(3, tjTableau));
      expect(code, _motif);
      expect(w.pagesExtracted, lessThanOrEqualTo(1));
    });
  });

  test('pages juste au-dessus de leur part : refusées au plafond', () {
    // 28 000 `(a) Tj` par page (environ 200 000 unités, 40 ms) : sous la
    // part de deux pages, au-dessus de celle d'une page. Le plafond du
    // document arrête la lecture avant la 60e page.
    final (code, w) =
        _ingere(_pagesPartagees(60, 'BT /F1 1 Tf ${'(a) Tj ' * 28000}ET'));
    expect(code, _motif);
    expect(w.pagesExtracted, lessThan(60));
    expect(w.documentTokens, lessThanOrEqualTo(8000000 + 200000));
  });
}
