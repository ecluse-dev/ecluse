/// P2-1293 : dans une colonne étroite de PDF, un mot plus large que la cellule
/// est coupé en deux lignes (« FOURNI » puis « ER »). Ni l'un ni l'autre n'est
/// reconnu comme un nom : le document est refusé. Noms inventés.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/pdf/pdf_mots_coupes.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// Une page dont chaque fragment est `(abscisse, ordonnée, texte)`, en
/// Helvetica 10, dans l'ordre d'écriture.
Uint8List _page(List<(double, double, String)> fragments) {
  final c = StringBuffer();
  for (final (x, y, t) in fragments) {
    c.write('BT /F1 10 Tf $x $y Td ($t) Tj ET\n');
  }
  final flux = latin1.encode(c.toString());
  return pdfObjets([
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>',
    '<< /Length ${flux.length} >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
        '/Encoding /WinAnsiEncoding >>',
  ], [
    null,
    null,
    null,
    flux,
    null
  ]);
}

IngestResult _lire(List<(double, double, String)> fragments) =>
    ingestFile(_page(fragments), filename: 'a.pdf');

/// Trois colonnes de 54 points, comme un planning en portrait.
List<(double, double, String)> _grille(List<(double, double, String)> rangee) =>
    [
      (90, 700, 'NOM'),
      (144, 700, 'Prenom'),
      (198, 700, 'Service'),
      ...rangee,
    ];

void _refuse(List<(double, double, String)> fragments) {
  final r = _lire(fragments);
  expect(r, isA<IngestRefused>());
  expect((r as IngestRefused).code, 'texte_illisible');
  expect(r.reason, contains('coupe des mots'));
}

void _lu(List<(double, double, String)> fragments) =>
    expect(_lire(fragments), isA<IngestedText>());

void main() {
  test('nom en capitales coupé dans une cellule : refusé', () {
    _refuse(_grille([
      (90, 686, 'FOURNI'),
      (90, 674, 'ER'),
      (144, 686, 'Paul'),
      (198, 686, 'Accueil'),
    ]));
  });

  test('mot en minuscules coupé : refusé', () {
    _refuse(_grille([
      (90, 686, 'Quorvau'),
      (90, 674, 'x'),
      (144, 686, 'Paul'),
      (198, 686, 'Accueil'),
    ]));
  });

  test('coupure dans la dernière colonne : refusé', () {
    _refuse([
      (90, 700, 'Service'),
      (144, 700, 'NOM'),
      (90, 686, 'Accueil'),
      (144, 686, 'FOURNI'),
      (144, 674, 'ER'),
    ]);
  });

  test('cellule centrée : le reste, centré sous le début, est vu', () {
    _refuse(_grille([
      (90, 686, 'FOURNI'),
      (102.5, 674, 'ER'),
      (144, 686, 'Paul'),
    ]));
  });

  test('le message ne reprend aucun mot du document', () {
    final r = _lire(_grille([
      (90, 686, 'FOURNI'),
      (90, 674, 'ER'),
      (144, 686, 'Paul'),
    ])) as IngestRefused;
    expect(r.reason, isNot(contains('FOURNI')));
    expect(r.reason, isNot(contains('Paul')));
  });

  test('retour à la ligne entre deux mots (espace finale) : lu', () {
    _lu(_grille([
      (90, 686, 'Cadre de '),
      (90, 674, 'nuit'),
      (144, 686, 'Paul'),
    ]));
  });

  test('deux mots empilés dans une colonne large : lu', () {
    _lu([
      (90, 700, 'MARTIN'),
      (90, 686, 'SERVICE'),
      (250, 700, 'Paul'),
    ]);
  });

  test('deux patronymes sur deux rangées, chacun avec son prénom : lu', () {
    _lu(_grille([
      (90, 686, 'FOURNI'),
      (144, 686, 'Paul'),
      (90, 674, 'MARTIN'),
      (144, 674, 'Julie'),
    ]));
  });

  test('une césure à trait d\'union voisine ne cache pas la coupure', () {
    _refuse(_grille([
      (90, 686, 'FOURNI'),
      (90, 674, 'ER'),
      (144, 686, 'Paul'),
      (198, 686, 'Aide-'),
      (198, 674, 'nuit'),
    ]));
  });

  test('fragments empilés par centaines : le travail reste borné', () {
    final r = _lire([
      for (var i = 0; i < 300; i++)
        for (final y in [700.0, 688.0]) ...[
          (90.0, y, 'abcdefg'),
          (144.0, y, 'abcdefg'),
        ],
    ]);
    expect(r, isA<IngestResult>());
    expect(pdfComparaisonsDeMotsCoupes, lessThan(22000000));
  });

  test('bloc d\'adresse sans colonne voisine : lu', () {
    _lu([
      (90, 700, 'Madame'),
      (90, 688, 'Quorvaux'),
      (90, 676, 'Impasse'),
      (90, 664, 'courte du moulin'),
    ]);
  });

  // P2-1312 : colonnes centrées, alignées à droite ou en dernière place.
  // Liste de trois colonnes, sans trait, dont seule la colonne des noms coupe.
  List<(double, double, String)> liste(double Function(String) x,
          {double autre = 250}) =>
      [
        (x('NOM'), 700, 'NOM'),
        (autre, 700, 'Prenom'),
        (x('FOURNI'), 686, 'FOURNI'),
        (x('ER'), 674, 'ER'),
        (autre, 686, 'Paul'),
      ];

  double largeur(String t) =>
      {'NOM': 23.33, 'FOURNI': 38.33, 'ER': 13.89}[t] ?? 0;

  test('colonne centrée, voisine lointaine : refusé', () {
    _refuse(liste((t) => 117 - largeur(t) / 2));
  });

  test('colonne alignée à droite, voisine lointaine : refusé', () {
    _refuse(liste((t) => 140 - largeur(t)));
  });

  test('dernière colonne étroite, loin de sa voisine : refusé', () {
    _refuse(liste((_) => 300, autre: 90));
  });

  test('cellule voisine sur deux lignes : la coupure reste vue', () {
    _refuse(_grille([
      (90, 686, 'FOURNI'),
      (90, 674, 'ER'),
      (144, 686, 'Agent de'),
      (144, 674, 'service'),
    ]));
  });

  test('mot sans majuscule coupé au retour à la ligne : lu', () {
    // « médicale » puis « prévue » : un moteur HTML n'écrit pas l'espace.
    _lu(_grille([
      (90, 686, 'medicale'),
      (90, 674, 'prevue'),
      (144, 686, 'Paul'),
      (198, 686, 'Accueil'),
    ]));
  });

  test('prose justifiée : deux mots l\'un sous l\'autre en fin de ligne : lu',
      () {
    _lu([
      for (var i = 0; i < 3; i++) ...[
        (60.0, 700.0 - 12 * i, 'Les notes'),
        (125.0, 700.0 - 12 * i, 'Relues'),
        (200.0, 700.0 - 12 * i, 'Ensemble'),
      ],
    ]);
  });

  test('colonne très étroite : pile de morceaux de deux capitales, refusé', () {
    _refuse([
      (90, 700, 'GR'),
      (90, 688, 'AN'),
      (90, 676, 'DF'),
      (90, 664, 'RA'),
      (90, 652, 'NL'),
      (200, 700, 'Claire'),
    ]);
  });

  test('codes d\'une grille empilés, chaque rangée remplie : lu', () {
    _lu([
      for (var i = 0; i < 5; i++) ...[
        (90.0, 700.0 - 12 * i, 'RH'),
        (200.0, 700.0 - 12 * i, 'Claire'),
      ],
    ]);
  });
}
