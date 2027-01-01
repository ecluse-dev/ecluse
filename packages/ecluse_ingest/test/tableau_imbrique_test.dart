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

    test('cellules vides et fusionnées gardent leur colonne', () {
      final liste = _tbl([
        _tr([_p('A'), _p('B'), _p('C')]),
        '<w:tr><w:tc><w:tcPr><w:gridSpan w:val="2"/></w:tcPr>${_p('x')}'
            '</w:tc><w:tc>${_p('z')}</w:tc></w:tr>',
        '<w:tr><w:tc/><w:tc>${_p('y')}</w:tc><w:tc/></w:tr>',
      ]);
      expect(extractDocxPlainText(encadre('$liste<w:p/>')),
          'A\tB\tC\nx\t\tz\n\ty\t\n');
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
