/// P2-1316 : SmartArt, graphique, contenu importé et équation s'affichent dans
/// Word mais ne sont pas lus. Ils étaient perdus sans avertissement (règle 4).
library;

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

import 'support/formats.dart';
import 'zip_test_utils.dart';

const _ns = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';

List<String> _avertissements(String corps,
    [Map<String, String> extra = const {}]) {
  final xml = '<w:document xmlns:w="$_ns"><w:body>'
      '<w:p><w:r><w:t>Corps lu.</w:t></w:r></w:p>$corps</w:body></w:document>';
  final r = ingestFile(buildStoredZip({'word/document.xml': xml, ...extra}),
      filename: 'a.docx', formats: tousLesFormats) as IngestedText;
  return r.warnings;
}

void main() {
  test('SmartArt', () {
    expect(
        _avertissements('', {
          'word/diagrams/data1.xml':
              '<dgm:dataModel><a:t>Mme Valdorec</a:t></dgm:dataModel>'
        }),
        contains('ignored_parts'));
  });

  test('graphique, ancien et nouveau format', () {
    for (final parties in [
      {'word/charts/chart1.xml': '<c:pt><c:v>Valdorec</c:v></c:pt>'},
      {'word/charts/chart1.xml': '<c:rich><a:t>Valdorec</a:t></c:rich>'},
      {'word/charts/chartEx1.xml': '<cx:pt idx="0">Valdorec</cx:pt>'},
    ]) {
      expect(_avertissements('', parties), contains('ignored_parts'),
          reason: parties.values.first);
    }
  });

  test('contenu importé', () {
    expect(
        _avertissements('<w:altChunk r:id="r1"/>',
            {'word/afchunk.htm': '<html>Mme Valdorec</html>'}),
        contains('ignored_parts'));
  });

  test('équation', () {
    expect(
        _avertissements('<w:p><m:oMath><m:r><m:t>Valdorec</m:t></m:r>'
            '</m:oMath></w:p>'),
        contains('ignored_parts'));
  });

  test('aucun avertissement de plus sans texte dans ces parties', () {
    expect(_avertissements(''), isEmpty);
    expect(
        _avertissements(
            '<w:p><m:oMath><m:r><m:t> </m:t></m:r></m:oMath></w:p>', {
          'word/diagrams/data1.xml': '<dgm:dataModel><a:t> </a:t>'
              '<a:tabLst/></dgm:dataModel>',
          'word/diagrams/colors1.xml': '<a:t>palette</a:t>',
          'word/charts/chart1.xml': '<c:chart><c:v></c:v></c:chart>',
          'word/charts/style1.xml': '<a:t>style</a:t>',
        }),
        isEmpty);
  });
}
