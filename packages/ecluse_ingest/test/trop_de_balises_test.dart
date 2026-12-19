import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/docx_xml.dart';
import 'package:ecluse_ingest/src/motif_refus.dart';
import 'package:test/test.dart';

import 'support/formats.dart';
import 'zip_test_utils.dart';

/// P2-755 (cause A de la mesure P2-748) : ni le plafond d'octets ni celui du
/// texte extrait ne bornaient le nombre de balises. Un `.docx` de 99 ko, un
/// million de paragraphes d'une lettre, gelait la démo 10 à 16 s.
///
/// Le défaut est montré sans horloge, par l'issue (texte rendu ou refus). Les
/// douze cas sont ceux de `bench/sonde_depots_hostiles.py`, mêmes corps, mêmes
/// nombres.
const _w = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/'
    'main"';

List<int> _docx(String corps) => buildZip([
      ZipTestEntry('word/document.xml',
          '<w:document $_w><w:body>$corps</w:body></w:document>',
          compression: ZipCompression.deflated),
    ]);

List<int> _odt(String corps) => buildZip([
      const ZipTestEntry('mimetype', 'application/vnd.oasis.opendocument.text'),
      ZipTestEntry(
          'content.xml',
          '<office:document-content '
              'xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0">'
              '<office:body><office:text>$corps</office:text></office:body>'
              '</office:document-content>',
          compression: ZipCompression.deflated),
    ]);

String _par(String t) => '<w:p><w:r><w:t>$t</w:t></w:r></w:p>';
const _tp = '<text:p>Bonjour</text:p>';

void _attendRefus(List<int> octets, String fichier, String message) {
  final refus = ingestFile(octets, filename: fichier, formats: tousLesFormats)
      as IngestRefused;
  expect(refus.reason, message);
  expect(refus.code, refusArchiveTropDense);
  expect(motifRefusIngestion(refus), 'too_large');
}

const _refusDocx = 'Fichier .docx refusé : « word/document.xml » contient trop '
    'de balises (document trop dense).';
const _refusOdt = 'Fichier .odt refusé : « content.xml » contient trop de '
    'balises (document trop dense).';

void main() {
  const million = 1000000;
  final docx = <String, String Function()>{
    'cellule-longue/1000000': () =>
        '<w:tr><w:tc>${_par('a') * million}</w:tc></w:tr>',
    'paragraphes/1000000': () => _par('a') * million,
    'tableaux-imbriques/1000000': () =>
        '${'<w:tc>' * million}${_par('a')}${'</w:tc>' * million}',
    'profond/1000000': () =>
        '${'<w:a>' * million}${_par('a')}${'</w:a>' * million}',
    'cellule-longue/300000': () =>
        '<w:tr><w:tc>${_par('a') * 300000}</w:tc></w:tr>',
    'paragraphes/300000': () => _par('a') * 300000,
    'commentaires/1000000': () => '${'<!---->' * million}${_par('a')}',
    'espaces-de-noms/1000000': () => '${_par('a')}${'<w:p $_w/>' * 500000}',
    'vides/1000000': () => '<w:p/>' * million,
  };
  final odt = <String, String Function()>{
    'liste-profonde/1000000': () => '${'<text:list-item>' * million}$_tp'
        '${'</text:list-item>' * million}',
    'profond/1000000': () =>
        '${'<text:section>' * million}$_tp${'</text:section>' * million}',
    'paragraphes/1000000': () => '<text:p>a</text:p>' * million,
  };

  for (final cas in docx.entries) {
    test('docx refusé : ${cas.key}', () {
      _attendRefus(_docx(cas.value()), 'a.docx', _refusDocx);
    });
  }
  for (final cas in odt.entries) {
    test('odt refusé : ${cas.key}', () {
      _attendRefus(_odt(cas.value()), 'a.odt', _refusOdt);
    });
  }

  // Le plafond compte toutes les balises, celles de l'enveloppe comprises.
  test('docx : lu au plafond, refusé une balise plus loin', () {
    final vides = maxSafeXmlTags - 4; // <w:document>, <w:body> et fermantes
    expect(
        ingestFile(_docx('<w:p/>' * vides),
            filename: 'a.docx', formats: tousLesFormats),
        isA<IngestedText>());
    _attendRefus(_docx('<w:p/>' * (vides + 1)), 'a.docx', _refusDocx);
  });

  test('odt : lu au plafond, refusé une balise plus loin', () {
    final vides = maxSafeXmlTags - 6;
    expect(
        ingestFile(_odt('<text:s/>' * vides),
            filename: 'a.odt', formats: tousLesFormats),
        isA<IngestedText>());
    _attendRefus(_odt('<text:s/>' * (vides + 1)), 'a.odt', _refusOdt);
  });

  test('un long document ordinaire reste lu en entier', () {
    // 500 pages de 40 lignes, une mise en forme par ligne : 240 000 balises.
    final ligne = '<w:p><w:pPr><w:jc w:val="both"/></w:pPr><w:r><w:rPr><w:b/>'
        '</w:rPr><w:t>${'mot ' * 12}</w:t></w:r></w:p>';
    final r = ingestFile(_docx(ligne * 20000),
        filename: 'a.docx', formats: tousLesFormats);
    expect('\n'.allMatches((r as IngestedText).text).length, 20000);
  });
}
