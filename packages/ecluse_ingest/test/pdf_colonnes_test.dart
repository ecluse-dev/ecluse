/// P2-1260 : dans un PDF, la frontière entre deux colonnes d'un tableau était
/// rendue par une espace, et la détection ne reconnaissait plus le tableau.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// Une page dont chaque ligne est une liste de fragments `(abscisse, texte)`,
/// en Helvetica 10, texte inventé.
Uint8List _page(List<List<(double, String)>> lignes) {
  final c = StringBuffer();
  var y = 760.0;
  for (final ligne in lignes) {
    for (final (x, t) in ligne) {
      c.write('BT /F1 10 Tf $x $y Td ($t) Tj ET\n');
    }
    y -= 16;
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

String _lu(List<List<(double, String)>> lignes) =>
    (ingestFile(_page(lignes), filename: 'a.pdf') as IngestedText).text;

void main() {
  // P2-1308 : la suite d'une cellule à la ligne n'est pas une rangée.
  const enTete = [(72.0, 'Nom'), (160.0, 'Service'), (300.0, 'Observation')];

  test('dernière cellule sur deux lignes : la suite la rejoint', () {
    expect(
        _lu([
          enTete,
          [(72, 'Tassvaux'), (160, 'Cuisine'), (300, 'Visite ')],
          [(300, 'prevue lundi')],
          [(72, 'Gauvoni'), (160, 'Accueil'), (300, 'RAS')],
        ]),
        'Nom\tService\tObservation\nTassvaux\tCuisine\tVisite prevue lundi\n'
        'Gauvoni\tAccueil\tRAS');
  });

  test('suite sur deux lignes : les deux la rejoignent', () {
    expect(
        _lu([
          enTete,
          [(72, 'Tassvaux'), (160, 'Cuisine'), (300, 'Visite ')],
          [(300, 'prevue lundi ')],
          [(300, 'au matin')],
          [(72, 'Gauvoni'), (160, 'Accueil'), (300, 'RAS')],
        ]),
        'Nom\tService\tObservation\nTassvaux\tCuisine\t'
        'Visite prevue lundi au matin\nGauvoni\tAccueil\tRAS');
  });

  test('mot coupé sans espace : laissé à part', () {
    expect(
        _lu([
          enTete,
          [(72, 'Tassvaux'), (160, 'Cuisine'), (300, 'visite')],
          [(300, 'prevue')],
          [(72, 'Gauvoni'), (160, 'Accueil'), (300, 'RAS')],
        ]),
        contains('visite\nprevue\n'));
  });

  test('adresse de courriel coupée : recollée telle quelle', () {
    expect(
        _lu([
          enTete,
          [(72, 'Tassvaux'), (160, 'Cuisine'), (300, 'a.zavril')],
          [(300, 'lec@etablisse')],
          [(300, 'ment-')],
          [(300, 'exemple.fr')],
          [(72, 'Gauvoni'), (160, 'Accueil'), (300, 'RAS')],
        ]),
        contains('\ta.zavrillec@etablissement-exemple.fr\n'));
  });

  test('ligne à majuscule sous la dernière colonne : laissée à part', () {
    expect(
        _lu([
          enTete,
          [(72, 'Tassvaux'), (160, 'Cuisine'), (300, 'Visite')],
          [(300, 'Perrquin')],
          [(72, 'Gauvoni'), (160, 'Accueil'), (300, 'RAS')],
        ]),
        contains('Visite\nPerrquin\n'));
  });

  test('ligne en minuscules sous la première colonne : laissée à part', () {
    expect(
        _lu([
          enTete,
          [(72, 'Tassvaux'), (160, 'Cuisine'), (300, 'Visite')],
          [(72, 'perrquin')],
          // Plus large que « Tassvaux » : la ligne du dessous n'est pas la suite
          // d'un mot coupé (P2-1312), ce qui ferait refuser le document.
          [(72, 'Gauvonnier'), (160, 'Accueil'), (300, 'RAS')],
        ]),
        contains('Visite\nperrquin\n'));
  });

  test('tableau : la colonne devient une tabulation', () {
    expect(
        _lu([
          [(72, 'Chambre'), (160, 'Nom'), (300, 'Observation')],
          [(72, '101'), (160, 'Tassvaux'), (300, 'RAS')],
          [(72, '102'), (160, 'Gauvoni'), (300, 'Pansement')],
        ]),
        'Chambre\tNom\tObservation\n101\tTassvaux\tRAS\n'
        '102\tGauvoni\tPansement');
  });

  test('formulaire libellé / valeur', () {
    expect(
        _lu([
          [(72, 'Nom'), (200, 'Perrquin')],
          [(72, 'Date de naissance'), (200, '14/07/1941')],
        ]),
        'Nom\tPerrquin\nDate de naissance\t14/07/1941');
  });

  test('cellule vide, au milieu ou à la fin : la colonne reste comptée', () {
    expect(
        _lu([
          [(72, 'Chambre'), (160, 'Nom'), (300, 'Observation')],
          [(72, '101'), (300, 'RAS')],
          [(72, '102'), (160, 'Gauvoni')],
          [(72, '103'), (160, 'Tassvaux'), (300, 'RAS')],
        ]),
        'Chambre\tNom\tObservation\n101\t\tRAS\n102\tGauvoni\t\n'
        '103\tTassvaux\tRAS');
  });

  test('première cellule vide : la rangée garde ses colonnes', () {
    expect(
        _lu([
          [(72, 'Chambre'), (160, 'Nom'), (300, 'Observation')],
          [(160, 'Gauvoni'), (300, 'RAS')],
          [(72, '103'), (160, 'Tassvaux'), (300, 'RAS')],
        ]),
        'Chambre\tNom\tObservation\n\tGauvoni\tRAS\n103\tTassvaux\tRAS');
  });

  test('deux tableaux proches : aucun ne compte les colonnes de l’autre', () {
    expect(
        _lu([
          [(72, 'Nom'), (200, 'Perrquin')],
          [(72, 'Service'), (200, 'Accueil')],
          [(72, 'Chambre'), (140, 'Nom'), (300, 'Observation')],
          [(72, '101'), (140, 'Tassvaux'), (300, 'RAS')],
        ]),
        'Nom\tPerrquin\nService\tAccueil\n'
        'Chambre\tNom\tObservation\n101\tTassvaux\tRAS');
  });

  test('blancs tous égaux, comme en texte justifié : des espaces', () {
    // Deux lignes dont les blancs sont égaux, le second bord aligné.
    expect(
        _lu([
          [(72, 'soin'), (110, 'soin'), (148, 'soin')],
          [(72, 'soin'), (110, 'soin'), (148, 'soin')],
        ]),
        'soin soin soin\nsoin soin soin');
  });

  test('grands blancs non alignés : des espaces, comme avant', () {
    expect(
        _lu([
          [(72, 'Le soin du matin'), (190, 'reste calme')],
          [(72, 'La visite de la famille est'), (231, 'attendue')],
          [(72, 'Repas pris en'), (170, 'chambre')],
        ]),
        'Le soin du matin reste calme\nLa visite de la famille est attendue\n'
        'Repas pris en chambre');
  });

  test('une seule rangée : rien ne permet de parler de colonne', () {
    expect(
        _lu([
          [(72, 'Nom'), (200, 'Perrquin')],
        ]),
        'Nom Perrquin');
  });

  test('blanc ordinaire aligné d’une ligne à l’autre : une espace', () {
    expect(
        _lu([
          [(72, 'Repas'), (105, 'pris')],
          [(72, 'Repas'), (105, 'servi')],
        ]),
        'Repas pris\nRepas servi');
  });

  test('page très longue : coût borné', () {
    final chrono = Stopwatch()..start();
    _lu([
      for (var i = 0; i < 3000; i++) [(72, 'ligne'), (200.0 + i % 90, 'x')]
    ]);
    expect(chrono.elapsed, lessThan(const Duration(seconds: 10)));
  });
}
