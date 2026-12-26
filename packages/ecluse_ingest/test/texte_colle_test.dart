/// P2-1315 : le texte lu ne colle ni ne perd un caractère affiché.
///
/// Un nom collé au mot qui le précède (« SignatureMme X ») partait en clair.
/// Tous les noms sont inventés.
library;

import 'package:ecluse_ingest/src/docx_xml.dart';
import 'package:ecluse_ingest/src/odt_xml.dart';
import 'package:test/test.dart';

String _run(String t) => '<w:r><w:t xml:space="preserve">$t</w:t></w:r>';
String _par(String contenu) => '<w:p>$contenu</w:p>';
String _docx(String corps) =>
    '<w:document><w:body>$corps</w:body></w:document>';
String _boite(String contenu) => '<w:txbxContent>$contenu</w:txbxContent>';
String _vml(String contenu) => '<w:r><w:pict><v:shape><v:textbox>'
    '${_boite(contenu)}</v:textbox></v:shape></w:pict></w:r>';
String _odt(String corps) =>
    '<office:document-content><office:body><office:text>$corps'
    '</office:text></office:body></office:document-content>';
String _cadre(String contenu) =>
    '<draw:frame><draw:text-box>$contenu</draw:text-box></draw:frame>';

void main() {
  final nom = _par(_run('Mme Valdorec'));

  group('docx', () {
    String lu(String corps) => extractDocxPlainText(_docx(corps));

    test('une tabulation de position sépare deux mots', () {
      expect(
          lu(_par('${_run('Signature')}<w:r><w:ptab w:relativeTo="margin" '
              'w:alignment="right"/></w:r>${_run('Mme Valdorec')}')),
          'Signature\tMme Valdorec\n');
    });

    test('une zone de texte ouverte après du texte est séparée', () {
      expect(lu(_par('${_run('Signature')}${_vml(nom)}')),
          'Signature\nMme Valdorec\n\n');
    });

    test('dans une cellule, la zone de texte pose une espace', () {
      expect(
          lu('<w:tbl><w:tr><w:tc>${_par('${_run('Signature')}${_vml(nom)}')}'
              '</w:tc></w:tr></w:tbl>'),
          'Signature Mme Valdorec\n');
    });

    test('une zone de texte qui commence par un tableau est séparée', () {
      expect(
          lu(_par('${_run('Signature')}'
              '${_vml('<w:tbl><w:tr><w:tc>$nom</w:tc></w:tr></w:tbl><w:p/>')}')),
          startsWith('Signature\nMme Valdorec'));
    });

    test('une zone de texte sans texte ne coupe pas un mot', () {
      expect(lu(_par('${_run('Valdo')}${_vml('<w:p/>')}${_run('rec')}')),
          'Valdorec\n');
      // Le drapeau d'une boîte vide ne passe pas au texte suivant.
      expect(
          lu(_par('${_run('Valdo')}'
              '${_vml('<w:tbl></w:tbl>')}${_run('rec')}')),
          'Valdorec\n');
    });

    test('le trait d’union insécable est lu', () {
      expect(
          lu(_par('${_run('M. Nadrel')}<w:r><w:noBreakHyphen/></w:r>'
              '${_run('Valmont')}')),
          'M. Nadrel-Valmont\n');
      expect(
          lu('<w:tbl><w:tr><w:tc>${_par('${_run('Nadrel')}'
                  '<w:r><w:noBreakHyphen/></w:r>${_run('Valmont')}')}'
              '</w:tc></w:tr></w:tbl>'),
          'Nadrel-Valmont\n');
    });

    test('un trait d’union insécable supprimé en suivi n’est pas lu', () {
      expect(
          lu(_par('${_run('Nadrel')}<w:del><w:r><w:noBreakHyphen/></w:r>'
              '</w:del>${_run('Valmont')}')),
          'NadrelValmont\n');
    });

    test('le tiret conditionnel reste invisible', () {
      expect(
          lu(_par('${_run('Valdo')}<w:r><w:softHyphen/></w:r>${_run('rec')}')),
          'Valdorec\n');
    });
  });

  group('odt', () {
    String lu(String corps) => extractOdtPlainText(_odt(corps));

    test('une zone de texte ouverte après du texte est séparée', () {
      expect(
          lu('<text:p>Signature${_cadre('<text:p>Mme Valdorec</text:p>')}'
              '</text:p>'),
          'Signature\nMme Valdorec\n\n');
    });

    test('dans une cellule, la zone de texte pose une espace', () {
      expect(
          lu('<table:table><table:table-row><table:table-cell><text:p>'
              'Signature${_cadre('<text:p>Mme Valdorec</text:p>')}</text:p>'
              '</table:table-cell></table:table-row></table:table>'),
          'Signature Mme Valdorec\n');
    });

    test('une zone de texte qui commence par un tableau est séparée', () {
      expect(
          lu('<text:p>Signature${_cadre('<table:table><table:table-row>'
              '<table:table-cell><text:p>Mme Valdorec</text:p>'
              '</table:table-cell></table:table-row></table:table>')}</text:p>'),
          startsWith('Signature\nMme Valdorec'));
    });

    test('hors zone de texte, les paragraphes sont lus comme avant', () {
      expect(
          lu('<text:p>Un</text:p><text:list><text:list-item><text:p>Deux'
              '</text:p></text:list-item></text:list>'),
          'Un\nDeux\n');
    });
  });
}
