import 'dart:io';
import 'dart:typed_data';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:ecluse_ingest/src/pdf/pdf_text_source.dart';
import 'package:test/test.dart';

/// P2-1396 : les refus de PDF les plus courants finissent par ce que la
/// personne peut faire.
final class _Illisible implements PdfTextSource, PdfOpenDocument {
  const _Illisible();

  @override
  PdfOpenDocument open(Uint8List bytes) => this;

  @override
  bool get isEncrypted => false;

  @override
  int get pageCount => 1;

  @override
  PdfPageInfo page(int index) => PdfPageInfo(
        text: String.fromCharCodes(List.filled(60, 0xE041)),
        hasContent: true,
        hasImage: false,
        hasInvisibleText: false,
        hasTextOperators: true,
      );

  @override
  PdfExtras extras(bool Function() expired) => const PdfExtras();
}

List<int> _corpus(String nom) =>
    File('../../bench/pdf/$nom.pdf').readAsBytesSync();

void main() {
  final cas = <String, (String, IngestResult Function(), String)>{
    'chiffré': (
      pdfRefusalEncrypted,
      () => ingestPdf(_corpus('chiffre')),
      'puis recommencez.'
    ),
    'malformé': (
      pdfRefusalMalformed,
      () => ingestPdf(_corpus('tronque')),
      'ou collez son texte.'
    ),
    'sans texte': (
      pdfRefusalNoText,
      () => ingestPdf(_corpus('scan_pur')),
      'ou saisissez son texte.'
    ),
    'texte illisible': (
      pdfRefusalUnreadableText,
      () => ingestPdf(_corpus('texte_simple'), source: const _Illisible()),
      'ou saisissez son texte.'
    ),
  };
  cas.forEach((nom, c) {
    final (code, lire, fin) = c;
    test('PDF $nom : le motif dit quoi faire, code inchangé', () {
      final r = lire();
      expect(r, isA<IngestRefused>());
      expect((r as IngestRefused).code, code);
      expect(r.reason, endsWith(fin));
    });
  });
}
