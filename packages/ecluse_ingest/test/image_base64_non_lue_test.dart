import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

import 'support/classeur_ods.dart';
import 'zip_test_utils.dart';

// P2-897 : le base64 d'une image incluse (`office:binary-data`) n'est pas du
// texte et ne part jamais au LLM. Données synthétiques : base64 factice.

const _b64 = 'iVBORw0KGgoFACTICEfacticeAAAA';

const _image = '<draw:frame><draw:image><office:binary-data>$_b64'
    '</office:binary-data></draw:image></draw:frame>';

IngestedText _odt(String corps, {String? styles}) {
  final result = ingestFile(
      buildStoredZip({
        'mimetype': 'application/vnd.oasis.opendocument.text',
        'content.xml': corps,
        if (styles != null) 'styles.xml': styles,
      }),
      filename: 'essai.odt',
      formats: formatsBureautiques);
  return result as IngestedText;
}

void main() {
  group('.odt', () {
    const cas = {
      'dans un paragraphe': (
        '<text:p>Avant ${_image}après.</text:p>',
        'Avant après.\n',
      ),
      'dans un titre': ('<text:h>Titre$_image</text:h>', 'Titre\n'),
      'dans une liste': (
        '<text:list><text:list-item><text:p>Point$_image</text:p>'
            '</text:list-item></text:list>',
        'Point\n',
      ),
      'dans une cellule': (
        '<table:table><table:table-row><table:table-cell><text:p>a$_image'
            '</text:p></table:table-cell><table:table-cell><text:p>b</text:p>'
            '</table:table-cell></table:table-row></table:table>',
        'a\tb\n',
      ),
      'objet incorporé, hors de draw:image': (
        '<text:p>Texte<draw:frame><draw:object-ole><office:binary-data>$_b64'
            '</office:binary-data></draw:object-ole></draw:frame></text:p>',
        'Texte\n',
      ),
    };

    for (final MapEntry(key: nom, value: (corps, attendu)) in cas.entries) {
      test(nom, () {
        final r = _odt(corps);
        expect(r.text, attendu);
        expect(r.warnings, ['images_non_traitees']);
      });
    }

    test('dans un en-tête : signalée, partie et image', () {
      final r = _odt('<text:p>Texte.</text:p>',
          styles: '<style:master-page><style:header><text:p>$_image</text:p>'
              '</style:header></style:master-page>');
      expect(r.text, 'Texte.\n');
      expect(r.warnings, ['ignored_parts', 'images_non_traitees']);
    });

    test('image seule -> texte vide, signalé', () {
      final r = _odt('<text:p>$_image</text:p>');
      expect(r.text.trim(), isEmpty);
      expect(r.warnings, ['empty', 'images_non_traitees']);
    });

    test('sans image : texte et avertissements inchangés', () {
      final r = _odt('<text:p>Texte <text:span>fictif</text:span>.</text:p>',
          styles: '<style:master-page><style:header><text:p/></style:header>'
              '</style:master-page>');
      expect(r.text, 'Texte fictif.\n');
      expect(r.warnings, isEmpty);
    });
  });

  group('.ods', () {
    for (final corps in [
      '<text:p>a$_image</text:p>',
      '<text:p>a</text:p>$_image',
      '<text:p><text:span>a$_image</text:span></text:p>',
    ]) {
      test('case : $corps', () {
        final r = ingestFile(classeurOds(ligneOds([caseOds(corps)])),
            filename: 'essai.ods', formats: {IngestFormat.ods});
        expect((r as IngestedText).text, 'Feuille 1\na\n');
        expect(r.warnings, contains('ignored_parts'));
      });
    }
  });
}
