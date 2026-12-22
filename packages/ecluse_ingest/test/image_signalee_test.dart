import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

import 'zip_test_utils.dart';

// P2-866 : une image n'est ni lue ni masquée ; sa présence est signalée.
// Données synthétiques : les « images » sont des octets factices.

IngestedText _lire(String nom, Map<String, String> entrees) {
  final result = ingestFile(buildStoredZip(entrees),
      filename: nom, formats: formatsBureautiques);
  return result as IngestedText;
}

IngestedText _docx(String corps, [Map<String, String> plus = const {}]) =>
    _lire('essai.docx', {
      'word/document.xml': '<w:document><w:body>$corps</w:body></w:document>',
      ...plus,
    });

IngestedText _odt(String corps, [Map<String, String> plus = const {}]) =>
    _lire('essai.odt', {
      'mimetype': 'application/vnd.oasis.opendocument.text',
      'content.xml': corps,
      ...plus,
    });

const _w = '<w:p><w:r><w:t>Texte fictif.</w:t></w:r></w:p>';
const _o = '<text:p>Texte fictif.</text:p>';

void main() {
  group('.docx', () {
    test('texte et image -> images_non_traitees', () {
      final r = _docx(
          '$_w<w:p><w:r><w:drawing><a:blip r:embed="rId1"/>'
          '</w:drawing></w:r></w:p>',
          {'word/media/image1.png': 'factice'});
      expect(r.text, 'Texte fictif.\n\n');
      expect(r.warnings, ['images_non_traitees']);
    });

    test('image seule -> empty et images_non_traitees', () {
      final r = _docx('<w:p/>', {'word/media/image1.png': 'factice'});
      expect(r.warnings, ['empty', 'images_non_traitees']);
    });

    for (final balise in [
      '<a:blip r:link="rId9"/>',
      '<a:blip r:link="rId9"></a:blip>',
      '<v:imagedata r:id="rId9"/>',
    ]) {
      test('image liée, hors de l’archive : $balise', () {
        final r = _docx('$_w<w:p><w:r>$balise</w:r></w:p>');
        expect(r.warnings, ['images_non_traitees']);
      });
    }

    test('sans image (miniature seule) -> aucun avertissement', () {
      final r = _docx(_w, {
        'docProps/thumbnail.jpeg': 'factice',
        'word/media/': '',
      });
      expect(r.warnings, isEmpty);
    });
  });

  group('.odt', () {
    test('texte et image -> images_non_traitees', () {
      final r = _odt(
          '$_o<text:p><draw:frame><draw:image xlink:href="Pictures/1.png"/>'
          '</draw:frame></text:p>',
          {'Pictures/1.png': 'factice'});
      expect(r.warnings, ['images_non_traitees']);
    });

    test('image rangée hors du corps (en-tête) -> signalée', () {
      final r = _odt(_o, {'Pictures/1.png': 'factice'});
      expect(r.warnings, ['images_non_traitees']);
    });

    test('image incluse en base64 ou liée, sans entrée d’image -> signalée',
        () {
      final r = _odt('$_o<text:p><draw:frame><draw:image>'
          '<office:binary-data>AAAA</office:binary-data></draw:image>'
          '</draw:frame></text:p>');
      expect(r.text, 'Texte fictif.\n\n');
      expect(r.warnings, ['images_non_traitees']);
    });

    test('image seule -> empty et images_non_traitees', () {
      final r = _odt('<draw:frame><draw:image/></draw:frame>');
      expect(r.warnings, ['empty', 'images_non_traitees']);
    });

    test('sans image (miniature seule) -> aucun avertissement', () {
      final r = _odt(_o, {
        'Thumbnails/thumbnail.png': 'factice',
        'Pictures/': '',
      });
      expect(r.warnings, isEmpty);
    });
  });
}
