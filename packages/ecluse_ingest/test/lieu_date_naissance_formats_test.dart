import 'dart:convert';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/classeur.dart';
import 'zip_test_utils.dart';

/// P2-1896 : 50 rangées par intitulé et par format, données inventées.
List<int> _docx(List<List<String>> rangees) {
  String c(String v) => '<w:tc><w:p><w:r><w:t>$v</w:t></w:r></w:p></w:tc>';
  return buildStoredZip({
    'word/document.xml': '<?xml version="1.0"?><w:document '
        'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
        '<w:body><w:tbl>'
        '${rangees.map((l) => '<w:tr>${l.map(c).join()}</w:tr>').join()}'
        '</w:tbl></w:body></w:document>',
  });
}

List<int> _odt(List<List<String>> rangees) {
  String c(String v) =>
      '<table:table-cell><text:p>$v</text:p></table:table-cell>';
  const ns = 'urn:oasis:names:tc:opendocument:xmlns';
  return buildStoredZip({
    'mimetype': 'application/vnd.oasis.opendocument.text',
    'content.xml': '<?xml version="1.0"?><office:document-content '
        'xmlns:office="$ns:office:1.0" xmlns:text="$ns:text:1.0" '
        'xmlns:table="$ns:table:1.0"><office:body><office:text><table:table>'
        '${rangees.map((l) => '<table:table-row>${l.map(c).join()}</table:table-row>').join()}'
        '</table:table></office:text></office:body></office:document-content>',
  });
}

List<int> _xlsx(List<List<String>> rangees) => classeur([
      for (var i = 0; i < rangees.length; i++)
        ligne(i + 1, [
          for (var j = 0; j < rangees[i].length; j++)
            texte('${'ABC'[j]}${i + 1}', rangees[i][j])
        ])
    ].join());

List<int> _csv(List<List<String>> rangees) => utf8.encode(rangees
    .map((l) => l.map((c) => c.contains(',') ? '"$c"' : c).join(';'))
    .join('\n'));

void main() {
  final formats = {
    'a.docx': _docx,
    'a.odt': _odt,
    'a.xlsx': _xlsx,
    'a.csv': _csv,
  };
  final dates = [
    for (var i = 0; i < 50; i++)
      '${(1 + i % 28).toString().padLeft(2, '0')}/'
          '${(1 + i % 12).toString().padLeft(2, '0')}/${1925 + i % 40}'
  ];

  for (final intitule in ['Lieu de naissance', 'Dt nais.', 'D. naiss.']) {
    for (final MapEntry(key: fichier, value: fabrique) in formats.entries) {
      test('$intitule, $fichier : 0 date en clair sur 50', () async {
        final octets = fabrique([
          ['Nom', intitule, 'Chambre'],
          for (final d in dates) ['Zelgof', 'Besançon, le $d', '12'],
        ]);
        final lu = ingestFile(octets,
            filename: fichier, formats: IngestFormat.values.toSet());
        expect(lu, isA<IngestedText>());
        final masque =
            (await Ecluse.redact((lu as IngestedText).text)).maskedText;
        expect(dates.where(masque.contains).length, 0);
        expect(masque, contains('Besançon, le '));
      });
    }
  }
}
