/// P2-1708 : quand la colonne de naissance reste vide sur plusieurs rangées au
/// changement de page, la case disparaît du texte extrait, les deux pages ne
/// sont plus recollées et les dates de la suivante partaient en clair.
/// Données inventées.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

typedef _Ligne = List<(double, String)>;

Uint8List _pdf(List<List<_Ligne>> pages) {
  final objets = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [${[
      for (var i = 0; i < pages.length; i++) '${4 + 2 * i} 0 R'
    ].join(' ')}] /Count ${pages.length} >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
        '/Encoding /WinAnsiEncoding >>',
  ];
  final flux = <List<int>?>[null, null, null];
  for (var i = 0; i < pages.length; i++) {
    final c = StringBuffer();
    var y = 760.0;
    for (final ligne in pages[i]) {
      for (final (x, t) in ligne) {
        c.write('BT /F1 10 Tf $x $y Td ($t) Tj ET\n');
      }
      y -= 16;
    }
    final octets = latin1.encode(c.toString());
    objets
      ..add('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
          '/Resources << /Font << /F1 3 0 R >> >> '
          '/Contents ${5 + 2 * i} 0 R >>')
      ..add('<< /Length ${octets.length} >>');
    flux
      ..add(null)
      ..add(octets);
  }
  return pdfObjets(objets, flux);
}

IngestResult _lire(List<List<_Ligne>> pages) =>
    ingestFile(_pdf(pages), filename: 'a.pdf');

_Ligne _rang(List<String> cellules) => [
      for (var i = 0; i < cellules.length; i++)
        if (cellules[i].isNotEmpty) (40.0 + 105 * i, cellules[i]),
    ];

const _enTete = ['Nom', 'Prenom', 'DDN', 'Chambre', 'Medecin'];
const _noms = ['Tassvaux', 'Gauvoni', 'Quorvaux', 'Zavrillec', 'Pellomard'];
const _prenoms = ['Julie', 'Karim', 'Sophie', 'Marc', 'Nadia'];

String _date(int i) => '${(i % 27 + 1).toString().padLeft(2, '0')}/'
    '${(i % 12 + 1).toString().padLeft(2, '0')}/${1931 + i % 40}';

_Ligne _personne(int i, {bool datee = true}) => _rang([
      _noms[i % 5],
      _prenoms[i % 5],
      datee ? _date(i) : '',
      '${100 + i}',
      'Dr ${_noms[(i + 2) % 5]}',
    ]);

/// Page 1 : en-tête, quatre rangées datées, puis [vides] rangées sans date.
List<_Ligne> _page1(int vides) => [
      _rang(_enTete),
      for (var i = 0; i < 4; i++) _personne(i),
      for (var i = 4; i < 4 + vides; i++) _personne(i, datee: false),
    ];

final _page2 = [
  _personne(20, datee: false),
  _personne(21),
  _personne(22),
];

/// Aucune des [dates] ne reste lisible : le document est refusé, ou masqué.
Future<void> _rienEnClair(IngestResult lu, List<int> dates) async {
  if (lu is IngestRefused) return;
  final masque = (await Ecluse.redact((lu as IngestedText).text)).maskedText;
  expect([
    for (final i in dates)
      if (masque.contains(_date(i))) _date(i)
  ], isEmpty);
}

void main() {
  group('aucune date en clair après des cases vides en bas de page', () {
    for (final vides in [3, 5, 8, 12]) {
      test('$vides rangées vides', () async {
        await _rienEnClair(_lire([_page1(vides), _page2]), [21, 22]);
      });
    }

    test('sous un pied de page', () async {
      await _rienEnClair(
          _lire([
            [
              ..._page1(8),
              [(280.0, 'Page 1')]
            ],
            _page2,
          ]),
          [21, 22]);
    });

    test('la suite commence par des rangées sans date', () async {
      await _rienEnClair(
          _lire([
            _page1(8),
            [
              for (var i = 12; i < 20; i++) _personne(i, datee: false),
              ..._page2,
            ],
          ]),
          [21, 22]);
    });
  });

  // La détection suit la colonne tant que les rangées gardent leur largeur :
  // refuser perdrait un document lu sans rien laisser en clair.
  test('des cases vides qui gardent leur place : lu et masqué', () async {
    final lu = _lire([_page1(2), _page2]);
    expect(lu, isA<IngestedText>());
    await _rienEnClair(lu, [0, 1, 2, 3, 21, 22]);
  });

  group('rien de plus refusé', () {
    void lu(String cas, List<_Ligne> suite) => test(cas, () {
          expect(_lire([_page1(8), suite]), isA<IngestedText>());
        });

    lu('un en-tête répété', [_rang(_enTete), ..._page2]);
    lu('un second tableau à en-tête', [
      _rang(['Activite', 'Referent', 'Jour', 'Salle', 'Groupe']),
      _rang(['Loto', 'Gauvoni', '14/03/2026', '4', 'Nord']),
      _rang(['Chant', 'Quorvaux', '15/03/2026', '5', 'Sud']),
    ]);
    lu('un tableau d’une autre largeur', [
      _rang(['Loto', '14/03/2026', '4']),
      _rang(['Chant', '15/03/2026', '5']),
    ]);
    lu('une suite sans aucune date', [
      _personne(20, datee: false),
      _personne(21, datee: false),
    ]);
    lu('de la prose datée', [
      [(40, 'Compte rendu de la reunion du 14/03/2026.')],
    ]);
  });
}
