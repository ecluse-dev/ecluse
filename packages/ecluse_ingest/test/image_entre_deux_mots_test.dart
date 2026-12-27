import 'package:ecluse_ingest/src/docx_xml.dart';
import 'package:ecluse_ingest/src/odt_xml.dart';
import 'package:test/test.dart';

/// P2-1339 : une image entre deux mots, sans espace, ne les colle plus.
/// Sinon « SignatureMme X » part en clair. Contenus inventés.
String _odt(String avant, String apres,
    {String? ancre, String dans = '<draw:image/>', String balise = 'frame'}) {
  final a = ancre == null ? '' : ' text:anchor-type="$ancre"';
  return extractOdtPlainText(
      '<office:text><text:p>$avant<draw:$balise$a>$dans</draw:$balise>$apres'
      '</text:p></office:text>');
}

String _docx(String avant, String apres,
    {String conteneur = 'w:drawing', String dans = '<wp:inline/>'}) {
  String r(String t) => '<w:r><w:t xml:space="preserve">$t</w:t></w:r>';
  return extractDocxPlainText('<w:body><w:p>${r(avant)}'
      '<w:r><$conteneur>$dans</$conteneur></w:r>${r(apres)}</w:p></w:body>');
}

void main() {
  const suites = ['Mme Zelgoff', 'M. Zelgoff', 'Julie Zelgoff'];

  group('odt', () {
    for (final ancre in [null, 'as-char', 'char', 'paragraph', 'page']) {
      test('deux mots séparés, ancre $ancre', () {
        for (final s in suites) {
          expect(_odt('Signature', s, ancre: ancre), 'Signature $s\n');
        }
        // « NOM » en capitales devant un mot à majuscule.
        expect(_odt('ZELGOFF', 'Mme', ancre: ancre), 'ZELGOFF Mme\n');
        expect(_odt('Zelgoff', '12 rue', ancre: ancre), 'Zelgoff 12 rue\n');
      });

      test('inchangé quand une espace est déjà là, ancre $ancre', () {
        expect(_odt('Signature ', 'Mme X', ancre: ancre), 'Signature Mme X\n');
        expect(_odt('Signature', ' Mme X', ancre: ancre), 'Signature Mme X\n');
        expect(_odt('Signature<text:tab/>', 'Mme X', ancre: ancre),
            'Signature\tMme X\n');
      });
    }

    test('une image au milieu d’un mot ou d’un numéro ne le coupe pas', () {
      for (final ancre in [null, 'as-char', 'char', 'paragraph']) {
        for (final (a, b) in [
          ('Zel', 'goff'),
          ('ZEL', 'GOFF'),
          ('Zel-', 'Goff'),
          ('D’', 'Zelgoff'),
          ('06 12 3', '4 56 78'),
        ]) {
          expect(_odt(a, b, ancre: ancre), '$a$b\n');
        }
      }
    });

    test('forme dessinée, groupe et forme vide', () {
      for (final balise in ['custom-shape', 'g', 'rect', 'line']) {
        expect(_odt('Signature', 'Mme X', balise: balise, dans: ''),
            'Signature Mme X\n');
      }
      expect(extractOdtPlainText('<text:p>Signature<draw:line/>Mme X</text:p>'),
          'Signature Mme X\n');
    });

    test('texte de remplacement de l’image séparé des deux côtés', () {
      expect(
          _odt('Signature', 'Mme X',
              ancre: 'as-char', dans: '<svg:title>Logo</svg:title>'),
          'Signature Logo Mme X\n');
    });
  });

  group('docx', () {
    for (final cas in [
      ('w:drawing', '<wp:inline/>'),
      ('w:drawing', '<wp:anchor/>'),
      ('w:pict', '<v:shape/>'),
      ('w:object', '<v:shape/>'),
    ]) {
      test('deux mots séparés, ${cas.$1} ${cas.$2}', () {
        for (final s in suites) {
          expect(_docx('Signature', s, conteneur: cas.$1, dans: cas.$2),
              'Signature $s\n');
        }
        expect(_docx('Signature ', 'Mme X', conteneur: cas.$1, dans: cas.$2),
            'Signature Mme X\n');
        expect(_docx('Signature', ' Mme X', conteneur: cas.$1, dans: cas.$2),
            'Signature Mme X\n');
      });
    }

    test('une image au milieu d’un mot ne le coupe pas', () {
      for (final dans in ['<wp:inline/>', '<wp:anchor/>']) {
        expect(_docx('Zel', 'goff', dans: dans), 'Zelgoff\n');
        expect(_docx('ZEL', 'GOFF', dans: dans), 'ZELGOFF\n');
      }
    });

    test('pas d’espace en tête de paragraphe ni de cellule', () {
      expect(
          extractDocxPlainText('<w:p><w:r><w:t>Objet</w:t></w:r></w:p>'
              '<w:p><w:r><w:drawing><wp:inline/></w:drawing></w:r>'
              '<w:r><w:t>Mme X</w:t></w:r></w:p>'),
          'Objet\nMme X\n');
    });
  });
}
