import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/docx_xml.dart';
import 'package:ecluse_ingest/src/motif_refus.dart';
import 'package:ecluse_ingest/src/odt_xml.dart';
import 'package:ecluse_ingest/src/zip_guard.dart';
import 'package:test/test.dart';

import 'support/formats.dart';
import 'zip_test_utils.dart';

/// P2-742 (constat 2 de la mesure P2-730) : seul le XML décompressé était
/// plafonné (50 Mio), pas le texte qu'on en tire. Une cellule fusionnée de 40
/// octets rend 64 tabulations : un `.docx` de 108 ko donnait 64 millions de
/// caractères en 12 à 15 s, dans l'isolat unique de la démo.
///
/// Le défaut est montré sans horloge, par l'issue (texte rendu ou refus) ;
/// l'arrêt en cours de route est montré par l'exception, levée avant la fin
/// du XML.
const _ns = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const _odtNs = 'urn:oasis:names:tc:opendocument:xmlns:text:1.0';
const _tableNs = 'urn:oasis:names:tc:opendocument:xmlns:table:1.0';

List<int> _docx(String corps) => buildZip([
      ZipTestEntry(
          'word/document.xml',
          '<w:document xmlns:w="$_ns"><w:body>$corps</w:body>'
              '</w:document>',
          compression: ZipCompression.deflated),
    ]);

List<int> _odt(String corps, {String? styles}) => buildZip([
      const ZipTestEntry('mimetype', 'application/vnd.oasis.opendocument.text'),
      ZipTestEntry(
          'content.xml',
          '<office:document-content xmlns:text="$_odtNs" '
              'xmlns:table="$_tableNs"><office:body><office:text>$corps'
              '</office:text></office:body></office:document-content>',
          compression: ZipCompression.deflated),
      if (styles != null)
        ZipTestEntry('styles.xml', styles,
            compression: ZipCompression.deflated),
    ]);

String _par(String t) => '<w:p><w:r><w:t>$t</w:t></w:r></w:p>';

void _attendRefus(IngestResult r, String message) {
  expect(r, isA<IngestRefused>());
  final refus = r as IngestRefused;
  expect(refus.reason, message);
  expect(refus.code, refusArchiveTropDense);
  expect(motifRefusIngestion(refus), 'too_large');
}

const _refusDocx = 'Fichier .docx refusé : le texte extrait dépasse la '
    'longueur maximale autorisée (document trop dense).';
const _refusOdt = 'Fichier .odt refusé : le texte extrait dépasse la '
    'longueur maximale autorisée (document trop dense).';

void main() {
  const max = maxSafeExtractedChars;

  group('docx : plafond du texte extrait (P2-742)', () {
    test('cellules fusionnées : 40 octets de XML -> 64 caractères, refusé', () {
      const cellule = '<w:tc><w:gridSpan w:val="64"/></w:tc>';
      _attendRefus(
          ingestFile(_docx('<w:tr>${cellule * (max ~/ 64 + 2)}</w:tr>'),
              filename: 'a.docx', formats: tousLesFormats),
          _refusDocx);
    });

    test('un seul long paragraphe : refusé', () {
      _attendRefus(
          ingestFile(_docx(_par('a' * max)),
              filename: 'a.docx', formats: tousLesFormats),
          _refusDocx);
    });

    test('texte long dans une cellule jamais vidée : refusé', () {
      _attendRefus(
          ingestFile(_docx('<w:tr><w:tc>${_par('a' * max)}</w:tc></w:tr>'),
              filename: 'a.docx', formats: tousLesFormats),
          _refusDocx);
    });

    test('exactement au plafond : lu en entier', () {
      final r = ingestFile(_docx(_par('a' * (max - 1))),
          filename: 'a.docx', formats: tousLesFormats);
      expect((r as IngestedText).text.length, max);
    });
  });

  // Une cellule fermée reste en mémoire jusqu'à la suivante : elle ne doit pas
  // être comptée deux fois.
  group('une seule cellule de plus de la moitié du plafond : lue', () {
    final t = 'a' * (max * 3 ~/ 4);
    test('docx', () {
      final r = ingestFile(
          _docx('<w:tr><w:tc>${_par(t)}</w:tc></w:tr>${_par('Fin')}'),
          filename: 'a.docx',
          formats: tousLesFormats);
      expect((r as IngestedText).text, '$t\nFin\n');
    });

    test('odt', () {
      final r = ingestFile(
          _odt('<table:table-row><table:table-cell><text:p>$t</text:p>'
              '</table:table-cell></table:table-row><text:p>Fin</text:p>'),
          filename: 'a.odt',
          formats: tousLesFormats);
      expect((r as IngestedText).text, '$t\nFin\n');
    });
  });

  group('odt : plafond du texte extrait (P2-742)', () {
    test('cellules répétées : refusé', () {
      const cellule = '<table:table-cell table:number-columns-repeated="64"/>';
      _attendRefus(
          ingestFile(_odt(cellule * (max ~/ 64 + 2)),
              filename: 'a.odt', formats: tousLesFormats),
          _refusOdt);
    });

    test('un seul long paragraphe : refusé', () {
      _attendRefus(
          ingestFile(_odt('<text:p>${'a' * max}</text:p>'),
              filename: 'a.odt', formats: tousLesFormats),
          _refusOdt);
    });

    test('exactement au plafond : lu en entier', () {
      final r = ingestFile(_odt('<text:p>${'a' * (max - 1)}</text:p>'),
          filename: 'a.odt', formats: tousLesFormats);
      expect((r as IngestedText).text.length, max);
    });

    test('en-tête non lu trop long : document lu, partie signalée', () {
      final r = ingestFile(
          _odt('<text:p>Corps</text:p>',
              styles: '<style:header><text:p>${'a' * max}</text:p>'
                  '</style:header>'),
          filename: 'a.odt',
          formats: tousLesFormats) as IngestedText;
      expect(r.text, 'Corps\n');
      expect(r.warnings, contains('ignored_parts'));
    });
  });

  group('l\'extraction s\'arrête au dépassement, sans lire la suite', () {
    // La référence &#99999999999; ferait échouer le décodage si elle était
    // atteinte : l'exception de plafond prouve qu'elle ne l'est pas.
    test('docx', () {
      expect(
          () => extractDocxPlainText(
              '${_par('a' * 20)}${_par('&#99999999999;')}',
              maxChars: 10),
          throwsA(isA<ExtractedTextTooLong>()));
    });

    test('odt', () {
      expect(
          () => extractOdtPlainText(
              '<text:p>${'a' * 20}</text:p><text:p>&#99999999999;</text:p>',
              maxChars: 10),
          throwsA(isA<ExtractedTextTooLong>()));
    });

    test('le texte de l\'exception ne porte aucune valeur du document', () {
      expect(const ExtractedTextTooLong().toString(),
          'texte extrait au-dessus de la longueur maximale');
    });
  });
}
