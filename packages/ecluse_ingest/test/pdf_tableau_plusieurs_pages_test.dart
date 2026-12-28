/// P2-1491 : un tableau PDF qui continue à la page suivante perdait son
/// en-tête — la jonction des pages écrivait une ligne vide, qui referme un
/// tableau — et des dates de naissance restaient en clair. Données inventées.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

typedef _Ligne = List<(double, String)>;

/// Un PDF d'une page par élément de [pages], en Helvetica 10. Une page sans
/// ligne est une page blanche.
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
          '${octets.isEmpty ? '' : '/Contents ${5 + 2 * i} 0 R '}>>')
      ..add('<< /Length ${octets.length} >>');
    flux
      ..add(null)
      ..add(octets);
  }
  return pdfObjets(objets, flux);
}

String _lu(List<List<_Ligne>> pages) =>
    (ingestFile(_pdf(pages), filename: 'a.pdf') as IngestedText).text;

_Ligne _rang(List<String> cellules) => [
      for (var i = 0; i < cellules.length; i++)
        if (cellules[i].isNotEmpty) (60.0 + 130 * i, cellules[i]),
    ];

const _enTete = ['Nom', 'Prenom', 'Date de naissance', 'Telephone'];
const _noms = ['Tassvaux', 'Gauvoni', 'Quorvaux', 'Zavrillec', 'Pellomard'];
const _prenoms = ['Julie', 'Karim', 'Sophie', 'Marc', 'Nadia'];

String _date(int i) => '${(i % 27 + 1).toString().padLeft(2, '0')}/'
    '${(i % 12 + 1).toString().padLeft(2, '0')}/${1931 + i % 40}';

List<String> _personne(int i) => [
      _noms[i % 5],
      _prenoms[i % 5],
      _date(i),
      '06 00 00 ${(i % 90 + 10)} 00',
    ];

void main() {
  test('les dates des pages 2 et 3 sont masquées', () async {
    final texte = _lu([
      [_rang(_enTete), for (var i = 0; i < 12; i++) _rang(_personne(i))],
      [for (var i = 12; i < 24; i++) _rang(_personne(i))],
      [for (var i = 24; i < 36; i++) _rang(_personne(i))],
    ]);
    expect(texte.contains('\n\n'), isFalse);
    final masque = (await Ecluse.redact(texte)).maskedText;
    expect([
      for (var i = 0; i < 36; i++)
        if (masque.contains(_date(i))) _date(i)
    ], isEmpty);
  });

  test('un en-tête répété à chaque page reste en tête de son tableau', () {
    final texte = _lu([
      [_rang(_enTete), _rang(_personne(0)), _rang(_personne(1))],
      [_rang(_enTete), _rang(_personne(2)), _rang(_personne(3))],
    ]);
    expect(texte, contains('\n\nNom\tPrenom\t'));
  });

  test('cellule vide au changement de page : le tableau continue', () {
    final texte = _lu([
      [
        _rang(_enTete),
        _rang(_personne(0)),
        _rang([..._personne(1).take(3), '']),
      ],
      [_rang(_personne(2)), _rang(_personne(3))],
    ]);
    expect(texte.contains('\n\n'), isFalse);
  });

  group('dans le doute, la ligne vide reste', () {
    final debut = [_rang(_enTete), _rang(_personne(0)), _rang(_personne(1))];
    void garde(String cas, List<List<_Ligne>> suite) => test(cas, () {
          expect(_lu([debut, ...suite]), contains('\n\n'));
        });

    garde('un autre tableau, même nombre de colonnes', [
      [
        _rang(['Article', 'Lot', 'Quantite', 'Prix']),
        _rang(['Gants', 'A', '12', '3']),
        _rang(['Masques', 'B', '40', '5']),
      ]
    ]);
    garde('des nombres courts là où la page précédente avait des dates', [
      [
        _rang(['Gants', 'Boite', '12', '3']),
        _rang(['Masques', 'Sachet', '40', '5']),
      ]
    ]);
    garde('de la prose', [
      [
        [(60, 'Compte rendu de la reunion du service.')],
        [(60, 'Rien a signaler cette semaine.')],
      ]
    ]);
  });

  // P2-1640 : la suite n'est pas recollée et porte des dates sans en-tête. La
  // ligne vide les laissait en clair : le document est refusé.
  group('suite datée sans en-tête : refusé', () {
    final debut = [_rang(_enTete), _rang(_personne(0)), _rang(_personne(1))];
    void refuse(String cas, List<List<_Ligne>> suite) => test(cas, () {
          final r = ingestFile(_pdf([debut, ...suite]), filename: 'a.pdf');
          expect(r, isA<IngestRefused>());
          expect((r as IngestRefused).reason, contains('naissance'));
        });

    refuse('un autre nombre de colonnes', [
      [
        _rang(['Gauvoni', 'Karim', _date(2)]),
        _rang(['Quorvaux', 'Sophie', _date(3)]),
      ]
    ]);
    refuse('une page blanche entre les deux', [
      [],
      [_rang(_personne(2)), _rang(_personne(3))],
    ]);
  });

  group('P2-1640 : cases de naissance vides à la jointure', () {
    // Une rangée sur quatre sans date, et des chambres trop courtes pour
    // prouver à elles seules que le tableau continue.
    const enTete = ['Nom', 'Prenom', 'Ne le', 'Chambre'];
    List<String> resident(int i, {bool vide = false}) => [
          _noms[i % 5],
          _prenoms[i % 5],
          if (vide) '' else _date(i),
          '${101 + i}',
        ];

    Future<void> aucuneDate(List<List<_Ligne>> pages, Set<int> vides) async {
      final texte = _lu(pages);
      final masque = (await Ecluse.redact(texte)).maskedText;
      expect([
        for (var i = 0; i < 12; i++)
          if (!vides.contains(i) && masque.contains(_date(i))) _date(i)
      ], isEmpty);
    }

    for (final (cas, vide) in [('dernière', 5), ('première', 6)]) {
      test('case vide sur la $cas rangée de la jointure', () async {
        await aucuneDate([
          [
            _rang(enTete),
            for (var i = 0; i < 6; i++) _rang(resident(i, vide: i == vide)),
          ],
          [for (var i = 6; i < 12; i++) _rang(resident(i, vide: i == vide))],
        ], {
          vide
        });
      });
    }

    void refuse(String cas, List<List<_Ligne>> pages) => test(cas, () {
          final r = ingestFile(_pdf(pages), filename: 'a.pdf');
          expect(r, isA<IngestRefused>());
          r as IngestRefused;
          expect(r.reason, contains('naissance'));
          expect(r.reason, isNot(contains(_noms[0])));
          expect(r.reason, isNot(contains('/19')));
        });

    test('date en dernière colonne, case vide à la jointure', () async {
      await aucuneDate([
        [
          _rang(['Nom', 'Prenom', 'Ne le']),
          _rang(_personne(0).sublist(0, 3)),
          _rang(_personne(1).sublist(0, 2)),
        ],
        [_rang(_personne(2).sublist(0, 3)), _rang(_personne(3).sublist(0, 3))],
      ], {
        1
      });
    });

    refuse('pied de page entre le tableau et sa suite', [
      [
        _rang(enTete),
        _rang(resident(0)),
        _rang(resident(1)),
        [(60, 'Page 1')],
      ],
      [_rang(resident(2)), _rang(resident(3))],
    ]);
    refuse('première rangée de la suite sans aucun chiffre', [
      [_rang(enTete), _rang(resident(0)), _rang(resident(1, vide: true))],
      [
        _rang(['Tassvaux', 'Julie']),
        _rang(resident(3)),
      ],
    ]);

    test('lu : un autre tableau daté, avec son en-tête, page suivante', () {
      final texte = _lu([
        [_rang(enTete), _rang(resident(0)), _rang(resident(1))],
        [
          _rang(['Visite', 'Lieu', 'Objet']),
          _rang(['12/03/2026', 'Salle', 'Bilan']),
        ],
      ]);
      expect(texte, contains('\n\nVisite\t'));
    });
  });
}
