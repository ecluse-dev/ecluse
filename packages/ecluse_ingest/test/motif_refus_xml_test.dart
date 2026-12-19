import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/motif_refus.dart';
import 'package:test/test.dart';

import 'support/formats.dart';
import 'zip_test_utils.dart';

/// P2-744 (suite de P2-733) : un `.docx` ou un `.odt` refusé parce que son
/// XML ne peut pas être lu (préfixe non géré, CDATA, entité déclarée) était
/// journalisé `other`. Le journal doit dire `unreadable`, comme pour un XML
/// malformé ; le message, lui, ne change pas.
///
/// Données synthétiques : nom inventé.
const _wNs = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const _tNs = 'urn:oasis:names:tc:opendocument:xmlns:text:1.0';

IngestResult _docx(String xml) =>
    ingestFile(buildStoredZip({'word/document.xml': xml}),
        filename: 'a.docx', formats: tousLesFormats);

IngestResult _odt(String xml) => ingestFile(
    buildStoredZip({
      'mimetype': 'application/vnd.oasis.opendocument.text',
      'content.xml': xml,
    }),
    filename: 'a.odt',
    formats: tousLesFormats);

void main() {
  final formats = [
    (
      '.docx',
      _docx,
      'w',
      '<w:document xmlns:w="$_wNs"><w:p><w:r><w:t>',
      '</w:t></w:r></w:p></w:document>',
      '<valcourbe:document xmlns:valcourbe="$_wNs"/>',
    ),
    (
      '.odt',
      _odt,
      'text',
      '<office:document-content xmlns:text="$_tNs"><text:p>',
      '</text:p></office:document-content>',
      '<office:document-content xmlns:valcourbe="$_tNs"/>',
    ),
  ];

  for (final (format, ingere, prefixe, debut, fin, autrePrefixe) in formats) {
    for (final (cas, xml, message) in [
      (
        'préfixe non géré',
        autrePrefixe,
        'Document $format refusé : espace de noms XML déclaré avec un autre '
            'préfixe au lieu du préfixe « $prefixe: » attendu (préfixe non '
            'géré, le texte ne serait pas lu).',
      ),
      (
        'section CDATA',
        '$debut<![CDATA[Mme Valcourbe]]>$fin',
        'Document $format refusé : section CDATA non gérée (le texte ne '
            'serait pas lu).',
      ),
      (
        'entité déclarée',
        '<!DOCTYPE d [<!ENTITY e "Mme Valcourbe">]>$debut&e;$fin',
        'Document $format refusé : entité XML déclarée dans le document (son '
            'contenu ne serait pas lu).',
      ),
    ]) {
      test('$format, $cas : unreadable, message inchangé', () {
        final r = ingere(xml);
        expect(r, isA<IngestRefused>());
        final refus = r as IngestRefused;
        expect(refus.reason, message);
        expect(refus.code, refusXmlMalforme);
        expect(motifRefusIngestion(refus), 'unreadable');
      });
    }
  }
}
