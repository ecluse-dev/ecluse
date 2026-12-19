import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

import 'support/formats.dart';
import 'zip_test_utils.dart';

/// P2-733 (constat 2 de l'audit P2-729, règle 4) : une entité déclarée dans
/// le DOCTYPE n'est pas remplacée par l'extracteur. Le document était accepté
/// avec « &e; » dans le texte : le nom porté par l'entité n'était ni lu, ni
/// masqué, ni signalé. Il est refusé, sans rien recopier du document.
///
/// Données synthétiques : nom inventé.
const String _w = 'xmlns:w="http://schemas.openxmlformats.org/'
    'wordprocessingml/2006/main"';
const String _o = 'xmlns:office="urn:oasis:names:tc:opendocument:xmlns:'
    'office:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"';

IngestResult _docx(String doctype, String texte) => ingestFile(
    buildStoredZip({
      'word/document.xml': '<?xml version="1.0"?>$doctype'
          '<w:document $_w><w:body><w:p><w:r><w:t>$texte</w:t></w:r></w:p>'
          '</w:body></w:document>',
    }),
    filename: 'f.docx',
    formats: tousLesFormats);

IngestResult _odt(String doctype, String texte) => ingestFile(
    buildStoredZip({
      'mimetype': 'application/vnd.oasis.opendocument.text',
      'content.xml': '<?xml version="1.0"?>$doctype'
          '<office:document-content $_o><office:body><office:text>'
          '<text:p>$texte</text:p>'
          '</office:text></office:body></office:document-content>',
    }),
    filename: 'f.odt',
    formats: tousLesFormats);

void main() {
  final formats = {'.docx': _docx, '.odt': _odt};

  const declarations = {
    'entité interne': '<!DOCTYPE d [<!ENTITY valcourbe "Mme Valcourbe">]>',
    'entité externe': '<!DOCTYPE d [<!ENTITY valcourbe SYSTEM "valcourbe">]>',
    'entité paramètre': '<!DOCTYPE d [<!ENTITY % valcourbe "x">]>',
    'entités en cascade': '<!DOCTYPE d [<!ENTITY a "Mme Valcourbe">\n'
        '<!ENTITY valcourbe "&a;&a;">]>',
  };

  for (final MapEntry(key: format, value: ingere) in formats.entries) {
    for (final MapEntry(key: nom, value: doctype) in declarations.entries) {
      test('$format refusé : $nom', () {
        final r = ingere(doctype, 'Suivi de &valcourbe; ce jour');
        expect(r, isA<IngestRefused>());
        expect(
            (r as IngestRefused).reason,
            'Document $format refusé : entité XML déclarée dans le document '
            '(son contenu ne serait pas lu).');
      });
    }

    test('$format lu : entités prédéfinies, DOCTYPE sans entité', () {
      final r = ingere('<!DOCTYPE d [<!ELEMENT d ANY>]>',
          'Suivi &amp; bilan, &lt;!ENTITY e&gt; &#233;crit');
      expect(r, isA<IngestedText>());
      expect((r as IngestedText).text, 'Suivi & bilan, <!ENTITY e> écrit\n');
    });
  }
}
