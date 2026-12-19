import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

import 'support/formats.dart';
import 'zip_test_utils.dart';

/// P2-743 (constat 3 de la mesure P2-730) : une archive peut porter deux
/// entrées du même nom. La bibliothèque ZIP garde la dernière et oublie
/// l'autre sans un mot ; un autre logiciel peut montrer la première. Le
/// contenu est ambigu : refus explicite (règle 4), jamais un choix en silence.
const _ns = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const _odtNs = 'urn:oasis:names:tc:opendocument:xmlns:text:1.0';

ZipTestEntry _corpsDocx(String t, {String nom = 'word/document.xml'}) =>
    ZipTestEntry(
        nom,
        '<w:document xmlns:w="$_ns"><w:body><w:p><w:r><w:t>$t</w:t></w:r></w:p>'
        '</w:body></w:document>');

ZipTestEntry _corpsOdt(String t) => ZipTestEntry(
    'content.xml',
    '<office:document-content xmlns:text="$_odtNs"><office:body>'
        '<office:text><text:p>$t</text:p></office:text></office:body>'
        '</office:document-content>');

const _mimetype =
    ZipTestEntry('mimetype', 'application/vnd.oasis.opendocument.text');

void main() {
  for (final (cas, nom, entrees, message) in [
    (
      'docx : deux word/document.xml',
      'a.docx',
      [_corpsDocx('PREMIER'), _corpsDocx('SECOND')],
      'Fichier .docx refusé : « word/document.xml » figure plusieurs fois '
          'dans l\'archive (contenu ambigu).',
    ),
    (
      'docx : deux entrées identiques',
      'a.docx',
      [_corpsDocx('PAREIL'), _corpsDocx('PAREIL')],
      'Fichier .docx refusé : « word/document.xml » figure plusieurs fois '
          'dans l\'archive (contenu ambigu).',
    ),
    (
      'docx : noms qui ne diffèrent que par la casse',
      'a.docx',
      [
        _corpsDocx('PREMIER'),
        _corpsDocx('SECOND', nom: 'word/Document.xml'),
      ],
      'Fichier .docx refusé : « word/document.xml » figure plusieurs fois '
          'dans l\'archive (contenu ambigu).',
    ),
    (
      'odt : deux content.xml',
      'a.odt',
      [_mimetype, _corpsOdt('PREMIER'), _corpsOdt('SECOND')],
      'Fichier .odt refusé : « content.xml » figure plusieurs fois dans '
          'l\'archive (contenu ambigu).',
    ),
  ]) {
    test('$cas : refusé par un message fixe', () {
      final r =
          ingestFile(buildZip(entrees), filename: nom, formats: tousLesFormats);
      expect(r, isA<IngestRefused>());
      expect((r as IngestRefused).reason, message);
    });
  }

  test('témoins : une seule entrée lue -> texte rendu', () {
    final docx = ingestFile(
        buildZip([
          _corpsDocx('SEUL'),
          // Même nom de fichier, autre dossier : ce n'est pas l'entrée lue.
          _corpsDocx('GLOSSAIRE', nom: 'word/glossary/document.xml'),
        ]),
        filename: 'a.docx',
        formats: tousLesFormats);
    expect((docx as IngestedText).text, 'SEUL\n');

    final odt = ingestFile(buildZip([_mimetype, _corpsOdt('SEUL')]),
        filename: 'a.odt', formats: tousLesFormats);
    expect((odt as IngestedText).text, 'SEUL\n');
  });
}
