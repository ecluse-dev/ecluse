// P2-1806 : une liste à colonne de naissance placée dans un autre tableau sort
// sur une seule ligne, et ses dates partaient en clair : le fichier est refusé.
// Données inventées.
import 'package:ecluse_ingest/src/docx_extractor.dart';
import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/odt_extractor.dart';
import 'package:test/test.dart';

import 'zip_test_utils.dart';

String _tableau(List<List<String>> rangees, bool odt) {
  String cellule(String c) {
    // Un contenu qui commence par « < » est déjà du XML (tableau imbriqué).
    if (odt) {
      return '<table:table-cell>${c.startsWith('<') ? c : '<text:p>$c</text:p>'}'
          '</table:table-cell>';
    }
    return '<w:tc>${c.startsWith('<') ? c : '<w:p><w:r><w:t>$c</w:t></w:r></w:p>'}'
        '</w:tc>';
  }

  final (t, r) = odt ? ('table:table', 'table:table-row') : ('w:tbl', 'w:tr');
  return '<$t>${rangees.map((l) => '<$r>${l.map(cellule).join()}</$r>').join()}</$t>';
}

IngestResult _lit(String corps, bool odt) {
  if (odt) {
    return ingestOdt(buildStoredZip({
      'mimetype': 'application/vnd.oasis.opendocument.text',
      'content.xml': '<?xml version="1.0"?><office:document-content '
          'xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" '
          'xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" '
          'xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0">'
          '<office:body><office:text>$corps</office:text></office:body>'
          '</office:document-content>',
    }));
  }
  return ingestDocx(buildStoredZip({
    'word/document.xml': '<?xml version="1.0"?><w:document '
        'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
        '<w:body>$corps</w:body></w:document>',
  }));
}

const _entetes = ['Nom', 'Prénom', 'Date de naissance', 'Chambre'];
const _personne = ['Bamiquel', 'Julie', '13/01/1933', '12'];

void main() {
  for (final odt in [false, true]) {
    String t(List<List<String>> rangees) => _tableau(rangees, odt);
    final liste = t([_entetes, _personne]);
    final format = odt ? '.odt' : '.docx';

    group('$format : refusées', () {
      final formes = <String, String>{
        'encadré simple': t([
          [liste]
        ]),
        'sous une colonne « Résidents »': t([
          ['Aile', 'Résidents'],
          ['A', liste]
        ]),
        'à côté d’une étiquette': t([
          ['Personne à prévenir :', liste]
        ]),
        'deux listes côte à côte': t([
          [liste, liste]
        ]),
        'texte dans la même cellule': t([
          [
            '${odt ? '<text:p>Liste du service</text:p>' : '<w:p><w:r><w:t>Liste du service</w:t></w:r></w:p>'}$liste'
          ]
        ]),
        'titre en première rangée': t([
          [
            t([
              ['Liste du service', '', '', ''],
              _entetes,
              _personne
            ])
          ]
        ]),
        'tableau déjà imbriqué': t([
          [
            t([
              [liste]
            ])
          ]
        ]),
        'en-tête inconnu en plus': t([
          [
            t([
              [..._entetes, 'Observations'],
              [..._personne, 'calme']
            ])
          ]
        ]),
        'rangée vide puis date en toutes lettres': t([
          [
            t([
              ['Nom', 'Né(e) le'],
              ['', ''],
              ['Bamiquel', '12 mars 1950']
            ])
          ]
        ]),
        'en-tête DDN': t([
          [
            t([
              ['Nom', 'DDN'],
              ['Bamiquel', '1950-03-12']
            ])
          ]
        ]),
      };
      for (final MapEntry(:key, :value) in formes.entries) {
        test(key, () {
          final r = _lit(value, odt);
          expect(r, isA<IngestRefused>());
          final motif = (r as IngestRefused).reason;
          expect(motif, contains('encadré'));
          // Aucune valeur du document dans le motif.
          for (final valeur in ['Bamiquel', 'Julie', '1933', '1950']) {
            expect(motif, isNot(contains(valeur)));
          }
        });
      }
    });

    group('$format : acceptées', () {
      final formes = <String, String>{
        'liste non imbriquée': liste,
        'liste imbriquée sans colonne de naissance': t([
          [
            t([
              ['Nom', 'Date d’entrée'],
              ['Bamiquel', '13/01/2020']
            ])
          ]
        ]),
        'liste imbriquée à naissance sans aucune date': t([
          [
            t([
              ['Nom', 'Date de naissance'],
              ['', '']
            ])
          ]
        ]),
        'fiche étiquette-valeur encadrée': t([
          [
            t([
              ['Date de naissance', '13/01/1933'],
              ['Entrée le', '02/05/2020']
            ])
          ]
        ]),
        'lieu de naissance': t([
          [
            t([
              ['Nom', 'Lieu de naissance', 'Entrée'],
              ['Bamiquel', 'Dole', '02/05/2020']
            ])
          ]
        ]),
        'dates hors de l’encadré': '${t([_entetes, _personne])}${t([
              [
                t([
                  ['Lundi', 'Gants']
                ])
              ]
            ])}',
      };
      for (final MapEntry(:key, :value) in formes.entries) {
        test(key, () => expect(_lit(value, odt), isA<IngestedText>()));
      }
    });
  }
}
