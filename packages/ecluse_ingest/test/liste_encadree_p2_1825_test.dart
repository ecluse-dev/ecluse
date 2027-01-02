// P2-1825 : formes que le refus des listes encadrées (P2-1806) ne voyait pas,
// et fiches sans date de naissance qu'il refusait à tort. Données inventées.
import 'package:ecluse_ingest/src/docx_extractor.dart';
import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/odt_extractor.dart';
import 'package:test/test.dart';

import 'zip_test_utils.dart';

String _tableau(List<List<String>> rangees, bool odt) {
  String cellule(String c) {
    // Un contenu qui commence par « < » est déjà du XML.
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

String _p(String c, bool odt) =>
    odt ? '<text:p>$c</text:p>' : '<w:p><w:r><w:t>$c</w:t></w:r></w:p>';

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

const _personne = ['Zelgof', 'Ouandrine', '13/01/1933', '12'];
List<String> _entetes(String date) => ['Nom', 'Prénom', date, 'Chambre'];

void main() {
  for (final odt in [false, true]) {
    final format = odt ? '.odt' : '.docx';
    String t(List<List<String>> r) => _tableau(r, odt);
    String encadre(String dedans) => t([
          [dedans]
        ]);

    group('$format : refusées', () {
      final formes = <String, String>{
        for (final e in [
          'Date nais.',
          'Date de naiss.',
          'Date naiss',
          'Date de nais.',
          'Birth date',
          'Date of birth',
        ])
          e: encadre(t([_entetes(e), _personne])),
        'date en deux paragraphes': encadre(t([
          _entetes('Date de naissance'),
          [
            'Zelgof',
            'Ouandrine',
            '${_p('13/01/', odt)}${_p('1933', odt)}',
            '12'
          ]
        ])),
        'en-tête et données dans deux tableaux': t([
          [
            '${t([_entetes('Date de naissance')])}${_p('', odt)}${t([
                  _personne
                ])}'
          ]
        ]),
        'en-tête et données dans deux cellules': t([
          [
            t([_entetes('Date de naissance')])
          ],
          [
            t([_personne])
          ]
        ]),
      };
      formes.forEach((nom, corps) {
        test(nom, () => expect(_lit(corps, odt), isA<IngestRefused>()));
      });
    });

    group('$format : acceptées', () {
      final formes = <String, String>{
        for (final v in [
          'inconnue',
          '',
          'à compléter',
          'non communiquée',
          '?',
          '-',
          'NC',
          'voir dossier',
          'XX/XX/XXXX',
          '1933',
        ])
          'date de naissance « $v »': encadre(t([
            ['Nom', 'Date de naissance', 'Entrée le', 'Sortie le'],
            ['Zelgof', v, '02/05/2020', '03/06/2021']
          ])),
        for (final l in [
          'Acte de naissance',
          'Extrait de naissance',
          'Certificat de naissance',
          'Nom de naissance',
          'Prénom de naissance',
          'Terme à la naissance',
          'Sexe à la naissance',
        ])
          l: encadre(t([
            ['Dossier', l, 'Reçu le'],
            ['A-12', 'oui', '02/05/2020']
          ])),
        'en-tête seul, puis un autre tableau sans rapport': t([
          [
            t([
              _entetes('Date de naissance'),
              ['x', 'y', 'NC', '1']
            ])
          ],
          [
            t([
              ['Réunion', '02/05/2020']
            ])
          ]
        ]),
      };
      formes.forEach((nom, corps) {
        test(nom, () => expect(_lit(corps, odt), isA<IngestedText>()));
      });
    });
  }
}
