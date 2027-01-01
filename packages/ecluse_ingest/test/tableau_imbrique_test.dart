import 'package:ecluse_ingest/src/docx_xml.dart';
import 'package:ecluse_ingest/src/odt_xml.dart';
import 'package:ecluse_ingest/src/zip_guard.dart';
import 'package:test/test.dart';

// P2-1750 : une liste placée dans la cellule d'un autre tableau sortait sur une
// seule ligne, ses en-têtes ne valaient plus. Valeurs inventées.

String _p(String t) => '<w:p><w:r><w:t>$t</w:t></w:r></w:p>';
String _tc(String c) => '<w:tc>$c</w:tc>';
String _tr(List<String> c) => '<w:tr>${c.map(_tc).join()}</w:tr>';
String _tbl(List<String> r) => '<w:tbl>${r.join()}</w:tbl>';

String _op(String t) => '<text:p>$t</text:p>';
String _oc(String c) => '<table:table-cell>$c</table:table-cell>';
String _or(List<String> c) =>
    '<table:table-row>${c.map(_oc).join()}</table:table-row>';
String _ot(List<String> r) => '<table:table>${r.join()}</table:table>';

final _liste = _tbl([
  _tr([_p('Nom'), _p('Date de naissance')]),
  _tr([_p('Bamiquel'), _p('13/01/1933')]),
]);
final _oliste = _ot([
  _or([_op('Nom'), _op('Date de naissance')]),
  _or([_op('Bamiquel'), _op('13/01/1933')]),
]);
const _rangees = 'Nom\tDate de naissance\nBamiquel\t13/01/1933\n';

void main() {
  group('tableau imbriqué (P2-1750)', () {
    String encadre(String cellule) => _tbl([
          _tr([cellule])
        ]);

    test('docx : la liste d’un encadré sort en rangées et en cellules', () {
      expect(extractDocxPlainText(encadre('$_liste<w:p/>')), _rangees);
    });

    test('odt : la liste d’un encadré sort en rangées et en cellules', () {
      final xml = _ot([
        _or([_oliste])
      ]);
      expect(extractOdtPlainText(xml), _rangees);
    });

    test('deux listes dans l’encadré : une ligne vide entre elles', () {
      expect(extractDocxPlainText(encadre('$_liste<w:p/>$_liste<w:p/>')),
          '$_rangees\n$_rangees');
    });

    // Sorties de leur cellule, ces listes perdaient le contexte qui masquait
    // leurs noms : la sortie reste celle d'avant P2-1750.
    const aplati = 'Nom Date de naissance Bamiquel 13/01/1933';

    test('une rangée à plusieurs cellules reste sur sa ligne', () {
      expect(
          extractDocxPlainText(_tbl([
            _tr([_p('Aile A'), '$_liste<w:p/>'])
          ])),
          'Aile A\t$aplati\n');
      expect(
          extractDocxPlainText(_tbl([
            _tr(['$_liste<w:p/>', _p('Aile A')])
          ])),
          '$aplati\tAile A\n');
      expect(
          extractOdtPlainText(_ot([
            _or([_oliste, _op('Aile A')])
          ])),
          '$aplati\tAile A\n');
    });

    test('du texte dans la cellule garde la liste avec lui', () {
      expect(extractDocxPlainText(encadre('${_p('Patient :')}$_liste<w:p/>')),
          'Patient : $aplati\n');
      expect(extractDocxPlainText(encadre('$_liste${_p('Fin')}')),
          '$aplati Fin\n');
    });

    test('une rangée ou une colonne seule reste dans la cellule', () {
      final rangee = _tbl([
        _tr([_p('Mme'), _p('Bamiquel')])
      ]);
      expect(extractDocxPlainText(encadre('$rangee<w:p/>')), 'Mme Bamiquel\n');
      final colonne = _tbl([
        _tr([_p('Bamiquel')]),
        _tr([_p('Vortan')])
      ]);
      expect(
          extractDocxPlainText(encadre('$colonne<w:p/>')), 'Bamiquel Vortan\n');
    });

    // Formes de la sonde : sans colonne de naissance, l’encadré reste aplati.
    // En rangées, ces noms redevenaient lisibles.
    final sansNaissance = <String, List<List<String>>>{
      for (final e in [
        'Usager :',
        'Usagère :',
        'Personne de confiance :',
        'Personne à prévenir :',
        'Médecin traitant :',
      ])
        e: [
          [e, 'Zorvor'],
          ['Chambre', '12'],
        ],
      'prénoms puis noms': [
        ['Julie', 'Hugo'],
        ['Zorvor', 'Quelda'],
      ],
      'Signataire sans deux-points': [
        ['Signataire', 'ZORVOR'],
        ['Chambre', '12'],
      ],
      'fiche avec naissance en étiquette': [
        ['Usager :', 'Zorvor'],
        ['Date de naissance', '13/01/1933'],
      ],
      'étiquette de naissance en tête de fiche': [
        ['Date de naissance', '13/01/1933'],
        ['Usager', 'Zorvor'],
      ],
      'étiquette de naissance à valeur non datée': [
        ['Date de naissance', 'inconnue'],
        ['Usager', 'Zorvor'],
      ],
      'en-tête inconnu': [
        ['Titulaire', 'DDN'],
        ['Zorvor', '13/01/1933'],
      ],
      'nom nu sous Médecin': [
        ['Médecin', 'DDN'],
        ['Zorvor', '13/01/1933'],
      ],
      'nom sous Matricule': [
        ['Matricule', 'DDN'],
        ['Zorvor', '13/01/1933'],
      ],
      'nom de naissance n’est pas une date': [
        ['Nom de naissance', 'Zorvor'],
        ['Chambre', '12'],
      ],
    };

    for (final MapEntry(:key, value: table) in sansNaissance.entries) {
      test('sonde, $key : docx et odt restent aplatis', () {
        final attendu = '${table.expand((r) => r).join(' ')}\n';
        final docx = _tbl([for (final r in table) _tr(r.map(_p).toList())]);
        expect(extractDocxPlainText(encadre('$docx<w:p/>')), attendu);
        final odt = _ot([for (final r in table) _or(r.map(_op).toList())]);
        expect(
            extractOdtPlainText(_ot([
              _or([odt])
            ])),
            attendu);
      });
    }

    test('rangée vide avant l’en-tête de naissance : la liste sort', () {
      final liste = _tbl([
        _tr(['<w:p/>', '<w:p/>']),
        _tr([_p('Nom'), _p('Né(e) le')]),
        _tr([_p('Bamiquel'), _p('13/01/1933')]),
      ]);
      expect(extractDocxPlainText(encadre('$liste<w:p/>')),
          '\t\nNom\tNé(e) le\nBamiquel\t13/01/1933\n');
    });

    // Seconde sonde de #2432 : rangées au-dessus de l’en-tête, ou sous la
    // liste sans suivre ses colonnes.
    const tete = ['Nom', 'Date de naissance'];
    const ligne = ['Bamiquel', '13/01/1933'];
    final secondeSonde = <String, List<List<String>>>{
      for (final e in [
        'Usager :',
        'Usagère :',
        'Personne de confiance :',
        'Personne à prévenir :',
        'Médecin traitant :',
      ]) ...{
        '$e au-dessus': [
          ['$e Zorvor'],
          tete,
          ligne,
        ],
        '$e au-dessus, case vide après': [
          ['$e Zorvor', ''],
          tete,
          ligne,
        ],
        '$e au-dessus, case vide avant': [
          ['', '$e Zorvor'],
          tete,
          ligne,
        ],
        '$e au-dessous': [
          tete,
          ligne,
          ['$e Zorvor', ''],
        ],
      },
      'titre': [
        ['Liste 2026', ''],
        tete,
        ligne,
      ],
      'nom dans la colonne date': [
        tete,
        ligne,
        ['Gromaux', 'MINVO'],
      ],
      'Signataire sous la liste': [
        tete,
        ligne,
        ['Signataire', 'MINVO'],
      ],
      'code postal sous la colonne des noms': [
        tete,
        ligne,
        ['Code postal 39100', ''],
      ],
      'rangée plus large': [
        tete,
        ligne,
        ['Gromaux', '02/05/1948', 'Zorvor'],
      ],
      'rangée plus courte': [
        ['Nom', 'Prénom', 'DDN'],
        ['Bamiquel', 'Julie', '13/01/1933'],
        ['Personne de confiance', 'Zorvor'],
      ],
    };

    for (final MapEntry(:key, value: table) in secondeSonde.entries) {
      test('seconde sonde, $key : docx et odt restent aplatis', () {
        final ligneAplatie = table
            .expand((r) => r)
            .join(' ')
            .replaceAll(RegExp(' +'), ' ')
            .trim();
        final attendu = '$ligneAplatie\n';
        final docx = _tbl([
          for (final r in table)
            _tr([for (final c in r) c.isEmpty ? '<w:p/>' : _p(c)])
        ]);
        expect(extractDocxPlainText(encadre('$docx<w:p/>')), attendu);
        final odt = _ot([for (final r in table) _or(r.map(_op).toList())]);
        expect(
            extractOdtPlainText(_ot([
              _or([odt])
            ])),
            attendu);
      });
    }

    test('dates écrites autrement : la liste sort', () {
      for (final date in [
        '13 janvier 1933',
        '1er août 1933',
        '1933-01-13',
        '13.01.33',
      ]) {
        final liste = _tbl([
          _tr([_p('Nom'), _p('DDN')]),
          _tr([_p('Bamiquel'), _p(date)]),
        ]);
        expect(extractDocxPlainText(encadre('$liste<w:p/>')),
            'Nom\tDDN\nBamiquel\t$date\n');
      }
    });

    test('cellules vides et fusionnées gardent leur colonne', () {
      final liste = _tbl([
        _tr([_p('Nom'), _p('Prénom'), _p('DDN')]),
        '<w:tr><w:tc><w:tcPr><w:gridSpan w:val="2"/></w:tcPr>${_p('x')}'
            '</w:tc><w:tc>${_p('1933')}</w:tc></w:tr>',
        '<w:tr><w:tc/><w:tc>${_p('y')}</w:tc><w:tc/></w:tr>',
      ]);
      expect(extractDocxPlainText(encadre('$liste<w:p/>')),
          'Nom\tPrénom\tDDN\nx\t\t1933\n\ty\t\n');
    });

    test('imbrication profonde : aucun texte perdu', () {
      var xml = _p('fond');
      for (var i = 0; i < 40; i++) {
        xml = _tbl([
          _tr([xml]),
          _tr([_p('r$i')])
        ]);
      }
      final lu = extractDocxPlainText(xml);
      for (var i = 0; i < 40; i++) {
        expect(lu, contains('r$i'));
      }
      expect(lu, contains('fond'));
    });

    test('rangée extérieure jamais fermée : le texte est gardé', () {
      final xml = '<w:tbl><w:tr><w:tc>$_liste</w:tc>';
      expect(extractDocxPlainText(xml), _rangees.trimRight());
    });

    test('le plafond de longueur compte la liste gardée en réserve', () {
      expect(
          () => extractDocxPlainText(encadre('$_liste$_liste<w:p/>'),
              maxChars: 60),
          throwsA(isA<ExtractedTextTooLong>()));
    });
  });
}
