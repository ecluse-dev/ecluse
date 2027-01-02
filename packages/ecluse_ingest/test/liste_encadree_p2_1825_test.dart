// P2-1825 : formes que le refus des listes encadrées (P2-1806) ne voyait pas,
// et fiches sans date de naissance qu'il refusait à tort. Données inventées.
import 'package:ecluse_ingest/src/docx_extractor.dart';
import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/odt_extractor.dart';
import 'package:test/test.dart';

import 'zip_test_utils.dart';

String _tableau(List<List<String>> rangees, bool odt) {
  String cellule(String c) {
    // « ² » en tête : la cellule couvre deux colonnes.
    if (c.startsWith('²')) {
      final t = c.substring(1);
      return odt
          ? '<table:table-cell table:number-columns-spanned="2">'
              '<text:p>$t</text:p></table:table-cell>'
              '<table:covered-table-cell/>'
          : '<w:tc><w:tcPr><w:gridSpan w:val="2"/></w:tcPr>'
              '<w:p><w:r><w:t>$t</w:t></w:r></w:p></w:tc>';
    }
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

    // Cas de la sonde de #2539.
    group('$format : sonde, toujours refusées', () {
      final formes = <String, String>{
        for (final e in [
          'Nom de naissance et né le',
          'Nom de naissance / Né(e) le',
          'Nom de naissance, né le',
          'Nom de naissance (DOB)',
          'Nom de naissance, D.D.N.',
          'Nom de naissance et naissance',
          'Sexe à la naissance / Né(e) le',
          'Terme à la naissance / née le',
          'Né(e) le (acte de naissance)',
          'Né le, sexe à la naissance',
          'Naissance (nom de naissance)',
          'Lieu de naissance et né le',
          'Birth',
          // Une date sous ces intitulés peut être la naissance.
          'Acte de naissance',
          'Nom de naissance',
        ])
          e: encadre(t([
            ['Nom', e, 'Chambre'],
            ['Zelgof', '13/01/1933', '12']
          ])),
        for (final voisine in ['Date', '(suite)', 'Birth', 'Séjour'])
          for (final v in ['', '-', 'NC', 'inconnue', '1933'])
            'naissance « $v », date sous « $voisine »': encadre(t([
              ['Nom', 'Date de naissance', voisine],
              ['Zelgof', v, '13/01/1933']
            ])),
      };
      formes.forEach((nom, corps) {
        test(nom, () => expect(_lit(corps, odt), isA<IngestRefused>()));
      });
    });

    group('$format : sonde, en-têtes de largeurs différentes', () {
      final formes = <String, List<List<String>>>{
        'seconde rangée d’en-tête plus courte': [
          _entetes('Date de naissance'),
          ['Naissance', 'x'],
          ['Zelgof', '12']
        ],
        'rappel en bas': [
          _entetes('Date de naissance'),
          ['Né le', 'inconnu'],
          ['Zelgof', '12']
        ],
        'référence à deux blancs': [
          ['Nom', 'Date de naissance', 'Référence'],
          ['Zelgof', 'NR', 'v 3 .  4 .  12']
        ],
      };
      formes.forEach((nom, rangees) {
        test(nom,
            () => expect(_lit(encadre(t(rangees)), odt), isA<IngestedText>()));
      });
    });

    // Cas des deux sondes sur `01d5bfc6` et arbitrage du pilote : refusé sur
    // `main`, toujours refusé.
    group('$format : date peut-être de naissance, toujours refusée', () {
      final formes = <String, List<List<String>>>{
        for (final e in [
          'Nom de naissance',
          'Acte de naissance',
          'Extrait de naissance',
          'Certificat de naissance',
          'Prénom de naissance',
          'Sexe à la naissance',
          'Terme à la naissance',
        ]) ...{
          '$e à côté de « Date », après': [
            [e, 'Date', 'Chambre'],
            ['Zelgof', '13/01/1933', '12']
          ],
          '$e à côté de « Date », avant': [
            ['Nom', e, 'Date'],
            ['Zelgof', 'oui', '13/01/1933']
          ],
        },
        for (final e in [
          'Nom de naissance',
          'Acte de naissance',
          'Nom de naissance + DN',
          'Nom de naissance - Née',
        ]) ...{
          'cellule fusionnée avant « $e »': [
            ['Nom', 'Prénom', e, 'Chambre'],
            ['²Zelgof Ouandrine', '13/01/1933', '12']
          ],
          'rangée plus courte sous « $e »': [
            ['Nom', 'Prénom', e, 'Chambre'],
            ['Zelgof Ouandrine', '13/01/1933', '12']
          ],
        },
        'fusion : la date glisse sous « Entrée le »': [
          ['Nom', 'Date de naissance', 'Entrée le'],
          ['²Zelgof', '13/01/1933']
        ],
        'en-tête fusionné, date sous « Reçu le »': [
          ['²Identité', 'Acte de naissance', 'Reçu le'],
          ['Zelgof', 'Ouandrine', '13/01/1933']
        ],
        for (final e in [
          'Entrée / DN',
          'Visite (DN)',
          'Admission - D.N.',
          'Signature / DN',
          'Entrée (née)',
          'Fin de séjour et DN',
        ])
          'case de naissance vide, date sous « $e »': [
            ['Nom', 'Date de naissance', e],
            ['Zelgof', '', '13/01/1933']
          ],
      };
      formes.forEach((nom, rangees) {
        test(nom,
            () => expect(_lit(encadre(t(rangees)), odt), isA<IngestRefused>()));
      });

      test('« Nom de naissance » avec un nom, date sous « Reçu le » : lue', () {
        final corps = encadre(t([
          ['Dossier', 'Nom de naissance', 'Reçu le'],
          ['A-12', 'Zelgof', '02/05/2020']
        ]));
        expect(_lit(corps, odt), isA<IngestedText>());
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
