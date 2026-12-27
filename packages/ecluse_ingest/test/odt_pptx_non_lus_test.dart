import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/odt_xml.dart';
import 'package:test/test.dart';

import 'zip_test_utils.dart';

/// P2-1331, les trois fiches du § 4 de `agent/specs/P2-1317.md`. Contenus
/// inventés, fichiers fabriqués en mémoire.
const _odtNs =
    'xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" '
    'xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" '
    'xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0"';

String _contenu(String corps) =>
    '<office:document-content $_odtNs><office:body><office:text>$corps'
    '</office:text></office:body></office:document-content>';

IngestedText _odt(String corps, [Map<String, String> autres = const {}]) =>
    ingestFile(
        buildStoredZip({
          'mimetype': 'application/vnd.oasis.opendocument.text',
          'content.xml': _contenu(corps),
          ...autres,
        }),
        filename: 'a.odt',
        formats: formatsBureautiques) as IngestedText;

const _graphique = '<office:document-content><office:body><office:chart>'
    '<text:p>Absences de Zelgoff</text:p></office:chart></office:body>'
    '</office:document-content>';

const _equation = '<math:math xmlns:math="http://www.w3.org/1998/Math/MathML">'
    '<math:semantics><math:mi>Zelgoff</math:mi></math:semantics></math:math>';

const _r =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const _pptxNs =
    'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
    'xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" '
    'xmlns:r="$_r"';

String _rels(String id, String type, String cible) =>
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/'
    'relationships"><Relationship Id="$id" Type="$_r/$type" Target="$cible"/>'
    '</Relationships>';

IngestedText _pptx(String formes, [Map<String, String> autres = const {}]) =>
    ingestFile(
        buildStoredZip({
          '_rels/.rels':
              _rels('rId1', 'officeDocument', 'ppt/presentation.xml'),
          'ppt/presentation.xml': '<p:presentation $_pptxNs><p:sldIdLst>'
              '<p:sldId id="256" r:id="rId2"/></p:sldIdLst></p:presentation>',
          'ppt/_rels/presentation.xml.rels':
              _rels('rId2', 'slide', 'slides/slide1.xml'),
          'ppt/slides/slide1.xml': '<p:sld $_pptxNs><p:cSld><p:spTree>'
              '<p:nvGrpSpPr/><p:grpSpPr/>$formes</p:spTree></p:cSld></p:sld>',
          ...autres,
        }),
        filename: 'a.pptx',
        formats: formatsPresentations) as IngestedText;

String _forme(String paragraphe) =>
    '<p:sp><p:nvSpPr><p:cNvPr id="1" name="n"/><p:cNvSpPr/><p:nvPr/>'
    '</p:nvSpPr><p:spPr/><p:txBody><a:bodyPr/><a:p>$paragraphe</a:p>'
    '</p:txBody></p:sp>';

const _omml = '<a14:m><m:oMathPara><m:oMath><m:r><m:t>Zelgoff</m:t></m:r>'
    '</m:oMath></m:oMathPara></a14:m>';

void main() {
  group('.odt : objets incorporés', () {
    for (final (nom, objet) in [
      ('graphique', _graphique),
      ('équation', _equation),
    ]) {
      test('$nom porteur de texte -> signalé, non lu', () {
        final r =
            _odt('<text:p>Corps</text:p>', {'Object 1/content.xml': objet});
        expect(r.warnings, contains('ignored_parts'));
        expect(r.text, 'Corps\n');
      });
    }

    test('objet sans texte -> aucun avertissement', () {
      final r = _odt('<text:p>Corps</text:p>', {
        'Object 1/content.xml':
            '<?xml version="1.0"?>\n<math:math>\n  <math:semantics/>\n'
                '</math:math>\n',
      });
      expect(r.warnings, isEmpty);
    });

    test('sans objet -> aucun avertissement', () {
      final r = _odt('<text:p>Corps</text:p>', {
        'Configurations2/accelerator/current.xml': '<a>x</a>',
        'manifest.rdf': '<a>x</a>',
      });
      expect(r.warnings, isEmpty);
    });
  });

  group('.odt : text:s', () {
    String lu(String xml) => extractOdtPlainText('<text:p>$xml</text:p>');

    test('seule, elle sépare les deux mots', () {
      expect(lu('Signature<text:s/>Mme Vorbeck'), 'Signature Mme Vorbeck\n');
      expect(lu('Signature<text:s text:c="3"/>Mme'), 'Signature Mme\n');
      expect(
          lu('<text:span>Fait</text:span><text:s/><text:span>Zelgoff'
              '</text:span>'),
          'Fait Zelgoff\n');
    });

    test('après un blanc, elle n\'en ajoute pas (sortie d\'avant)', () {
      // Forme qu'écrit LibreOffice pour des espaces doublées.
      expect(lu('au 03 <text:s/>81 <text:s text:c="2"/>00'), 'au 03 81 00\n');
      expect(lu('<text:s text:c="4"/>En retrait'), 'En retrait\n');
      expect(lu('a<text:tab/><text:s/>b'), 'a\tb\n');
      expect(lu('a<text:line-break/><text:s/>b'), 'a\nb\n');
      expect(lu('a<text:s/><text:s/>b'), 'a b\n');
    });
  });

  group('.pptx : équation', () {
    test('dans un paragraphe -> signalée, le reste lu', () {
      final r = _pptx(_forme('<a:r><a:t>Corps</a:t></a:r>$_omml'));
      expect(r.warnings, contains('ignored_parts'));
      expect(r.text, 'Corps\n');
    });

    test('sous mc:AlternateContent -> signalée', () {
      final r = _pptx('${_forme('<a:r><a:t>Corps</a:t></a:r>')}'
          '<mc:AlternateContent><mc:Choice Requires="a14">${_forme(_omml)}'
          '</mc:Choice></mc:AlternateContent>');
      expect(r.warnings, contains('ignored_parts'));
    });

    test('sur un masque -> signalée', () {
      final r = _pptx(_forme('<a:r><a:t>Corps</a:t></a:r>'), {
        'ppt/slideMasters/slideMaster1.xml':
            '<p:sldMaster $_pptxNs><p:cSld><p:spTree>${_forme(_omml)}'
                '</p:spTree></p:cSld></p:sldMaster>',
      });
      expect(r.warnings, contains('ignored_parts'));
    });

    test('sans équation -> aucun avertissement', () {
      final r = _pptx(_forme('<a:r><a:t>Corps</a:t></a:r><a:endParaRPr/>'));
      expect(r.warnings, isEmpty);
    });
  });
}
