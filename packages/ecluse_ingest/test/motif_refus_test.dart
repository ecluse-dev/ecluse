import 'dart:io';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/docx_extractor.dart';
import 'package:ecluse_ingest/src/odt_extractor.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/formats.dart';
import 'zip_test_utils.dart';

/// P2-685 : le motif fermé d'un refus d'ingestion, pour le journal d'audit.
/// Fichiers synthétiques de `bench/pdf/`, aucun nom ni contenu réel.
IngestRefused _refus(List<int> octets, String nom) {
  final r = ingestFile(octets, filename: nom, formats: tousLesFormats);
  expect(r, isA<IngestRefused>());
  return r as IngestRefused;
}

List<int> _pdf(String nom) => File('../../bench/pdf/$nom').readAsBytesSync();

void main() {
  test('PDF image (scan pur) : pdf_image', () {
    expect(motifRefusIngestion(_refus(_pdf('scan_pur.pdf'), 'a.pdf')),
        'pdf_image');
  });

  test('PDF partiellement numérisé : pdf_image', () {
    expect(
        motifRefusIngestion(_refus(_pdf('mixte.pdf'), 'a.pdf')), 'pdf_image');
  });

  test('PDF chiffré : encrypted', () {
    expect(
        motifRefusIngestion(_refus(_pdf('chiffre.pdf'), 'a.pdf')), 'encrypted');
  });

  test('PDF trop gros : too_large', () {
    final gros = List<int>.filled(50 * 1024 * 1024 + 1, 0);
    expect(motifRefusIngestion(_refus(gros, 'a.pdf')), 'too_large');
  });

  test('format inconnu et fichier sans extension : unsupported_format', () {
    expect(
        motifRefusIngestion(_refus([1, 2, 3], 'a.png')), 'unsupported_format');
    expect(motifRefusIngestion(_refus([1, 2, 3], 'sansextension')),
        'unsupported_format');
  });

  test('refus sans code reconnu : other, jamais un motif deviné', () {
    expect(motifRefusIngestion(_refus(_pdf('tronque.pdf'), 'a.pdf')), 'other');
    expect(motifRefusIngestion(const IngestRefused('message libre')), 'other');
    expect(motifRefusIngestion(_refus([0, 1, 2], 'a.txt')), 'other');
  });

  // P2-693 : les refus qui restaient en `other`. Chaque cas est fabriqué avec
  // des octets synthétiques ; on vérifie le motif, jamais un contenu.
  group('P2-693 : too_large', () {
    test('PDF au-dessus du plafond de pages : too_large', () {
      // Le code vient du garde-fou lui-même (pdf_guard_test le déclenche avec
      // une source injectée) : ici on vérifie seulement l'association.
      expect(
          motifRefusIngestion(
              const IngestRefused('x', code: pdfRefusalTooManyPages)),
          'too_large');
    });

    test('docx : taille déclarée excessive (archive trop dense) : too_large',
        () {
      final octets = buildStoredZip({'word/document.xml': 'A' * 500});
      final r = ingestDocx(octets, maxEntryBytes: 100);
      expect(motifRefusIngestion(r as IngestRefused), 'too_large');
    });

    test('docx : en-tête mensonger, plafond atteint en décompression', () {
      final octets = buildDeflatedZip('word/document.xml', 'A' * 200000,
          declaredUncompressedSize: 10);
      final r = ingestDocx(octets, maxEntryBytes: 1000);
      expect(motifRefusIngestion(r as IngestRefused), 'too_large');
    });

    test('odt : taille déclarée excessive : too_large', () {
      final octets = buildStoredZip({
        'mimetype': 'application/vnd.oasis.opendocument.text',
        'content.xml': 'A' * 500,
      });
      final r = ingestOdt(octets, maxEntryBytes: 100);
      expect(motifRefusIngestion(r as IngestRefused), 'too_large');
    });

    test('odt : en-tête mensonger, plafond atteint en décompression', () {
      final octets = buildZip([
        ZipTestEntry('mimetype', 'application/vnd.oasis.opendocument.text'),
        ZipTestEntry('content.xml', 'A' * 200000,
            compression: ZipCompression.deflated, declaredUncompressedSize: 10),
      ]);
      final r = ingestOdt(octets, maxEntryBytes: 1000);
      expect(motifRefusIngestion(r as IngestRefused), 'too_large');
    });
  });

  group('P2-693 : unreadable', () {
    test('PDF dont le texte est illisible : unreadable', () {
      expect(
          motifRefusIngestion(
              const IngestRefused('x', code: pdfRefusalUnreadableText)),
          'unreadable');
    });

    test('docx : XML tronqué ou mal emboîté : unreadable', () {
      const entete = '<w:document xmlns:w="http://schemas.openxmlformats.org/'
          'wordprocessingml/2006/main"><w:body>';
      for (final xml in [
        '$entete<w:p><w:r><w:t>Texte',
        '$entete<w:p><w:r><w:t>Texte</w:r></w:t></w:p></w:body></w:document>',
      ]) {
        final r = ingestFile(buildStoredZip({'word/document.xml': xml}),
            filename: 'f.docx', formats: tousLesFormats);
        expect(motifRefusIngestion(r as IngestRefused), 'unreadable');
      }
    });
  });

  test('P2-693 : les refus sans motif cité restent other', () {
    // PDF mal formé, NUL, encodage, signature ZIP absente : non cités.
    expect(
        motifRefusIngestion(
            const IngestRefused('x', code: pdfRefusalMalformed)),
        'other');
    expect(motifRefusIngestion(_refus([0x50, 0x4B, 0x03, 0x04, 1], 'a.docx')),
        'other');
  });

  test('le motif ne dépend ni du nom ni du message', () {
    final a = IngestRefused('Dossier_Perrot.png', code: 'chiffre');
    expect(motifRefusIngestion(a), 'encrypted');
    expect(motifRefusIngestion(const IngestRefused('chiffre')), 'other');
  });
}
