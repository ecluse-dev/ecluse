import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:ecluse_ingest/src/pdf/pdf_text_source.dart';
import 'package:test/test.dart';

/// P2-430 (audit de sécurité run-1) : les flux de contenu FlateDecode d'un
/// PDF étaient décodés sans plafond. Quelques centaines de Ko compressés
/// suffisent à produire des centaines de Mo décodés, recopiés ensuite en
/// `String` jusqu'à trois fois, dans l'isolate unique de la démo.
///
/// Les PDF sont construits ici, en mémoire (jamais versionnés en binaire) :
/// une page dont le flux de contenu est un commentaire `%` de [decodes]
/// octets, compressé par zlib. Le texte de la page reste vide : sans
/// plafond, le document finit refusé « sans texte », mais seulement après
/// avoir tout décodé.

/// Construit un PDF d'une page avec des objets numérotés dans l'ordre.
Uint8List _pdf(List<String Function(List<int> offsets)> objects,
    List<List<int>?> streams) {
  final out = BytesBuilder();
  final offsets = <int>[];
  out.add(latin1.encode('%PDF-1.7\n%\xe2\xe3\xcf\xd3\n'));
  for (var i = 0; i < objects.length; i++) {
    offsets.add(out.length);
    out.add(latin1.encode('${i + 1} 0 obj\n${objects[i](offsets)}'));
    final s = streams[i];
    if (s != null) {
      out.add(latin1.encode('\nstream\n'));
      out.add(s);
      out.add(latin1.encode('\nendstream'));
    }
    out.add(latin1.encode('\nendobj\n'));
  }
  final xref = out.length;
  final sb =
      StringBuffer('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
  for (final o in offsets) {
    sb.write('${o.toString().padLeft(10, '0')} 00000 n \n');
  }
  sb.write('trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
      'startxref\n$xref\n%%EOF\n');
  out.add(latin1.encode(sb.toString()));
  return out.takeBytes();
}

/// Flux zlib de [n] octets décodés : un commentaire `%aaaa…` sur une ligne.
List<int> _bombe(int n) {
  final sink = BytesBuilder(copy: false);
  final encoder = ZLibEncoder(level: 9)
      .startChunkedConversion(ByteConversionSink.withCallback(sink.add));
  encoder.add(latin1.encode('%'));
  final bloc = Uint8List(1 << 20)..fillRange(0, 1 << 20, 0x61);
  var reste = n - 1;
  while (reste > 0) {
    final k = reste < bloc.length ? reste : bloc.length;
    encoder.add(Uint8List.sublistView(bloc, 0, k));
    reste -= k;
  }
  encoder.close();
  return sink.takeBytes();
}

/// PDF d'une page dont le contenu décode à [decodes] octets, et, si
/// [formDecodes] est donné, dessine un XObject de formulaire qui décode à
/// [formDecodes] octets.
Uint8List _pdfBombe(int decodes, {int? formDecodes}) {
  final contenu = _bombe(decodes);
  final avecForm = formDecodes != null;
  final form = avecForm ? _bombe(formDecodes) : null;
  final pageContenu =
      avecForm ? zlib.encode(latin1.encode('q /F1 Do Q\n')) : contenu;
  return _pdf([
    (_) => '<< /Type /Catalog /Pages 2 0 R >>',
    (_) => '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    (_) => '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Contents 4 0 R '
        '${avecForm ? '/Resources << /XObject << /F1 5 0 R >> >>' : ''} >>',
    (_) => '<< /Length ${pageContenu.length} /Filter /FlateDecode >>',
    if (avecForm)
      (_) => '<< /Type /XObject /Subtype /Form /BBox [0 0 10 10] '
          '/Length ${form!.length} /Filter /FlateDecode >>',
  ], [
    null,
    null,
    null,
    pageContenu,
    if (avecForm) form,
  ]);
}

const _mio = 1 << 20;

/// Horloge virtuelle : 0 s pour les [lectures] premières lectures, puis
/// 60 s. Aucune dépendance à l'heure réelle.
final class _Horloge implements Stopwatch {
  _Horloge(this.lectures);

  int lectures;

  @override
  Duration get elapsed =>
      lectures-- > 0 ? Duration.zero : const Duration(seconds: 60);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Document factice : une page de texte, et des éléments hors texte qui
/// consultent le minuteur à chaque « page », comme l'implémentation réelle.
final class _DocLent implements PdfOpenDocument {
  int pagesExtrasLues = 0;

  @override
  bool get isEncrypted => false;

  @override
  int get pageCount => 1;

  @override
  PdfPageInfo page(int index) => const PdfPageInfo(
        text: 'Texte de page suffisamment long pour dépasser le seuil.',
        hasContent: true,
        hasImage: false,
        hasInvisibleText: false,
        hasTextOperators: true,
      );

  @override
  PdfExtras extras(bool Function() expired) {
    for (var i = 0; i < 1000; i++) {
      if (expired()) throw const PdfReadTooSlow();
      pagesExtrasLues++;
    }
    return const PdfExtras();
  }
}

final class _Source implements PdfTextSource {
  _Source(this.doc);

  final PdfOpenDocument doc;

  @override
  PdfOpenDocument open(Uint8List bytes) => doc;
}

void main() {
  test('témoin : petit flux, lu sans refus de taille', () {
    final r = ingestPdf(_pdfBombe(1000));
    expect(r, isA<IngestRefused>());
    expect((r as IngestRefused).code, pdfRefusalNoText);
  });

  test('flux de 64 Mio décodés : refus plafond_taille', () {
    final r = ingestPdf(_pdfBombe(64 * _mio));
    expect(r, isA<IngestRefused>());
    expect((r as IngestRefused).code, pdfRefusalTooLarge);
  });

  test('flux de 256 Mio décodés : refus plafond_taille, vite', () {
    final pdf = _pdfBombe(256 * _mio);
    expect(pdf.length, lessThan(2 * _mio), reason: 'quelques centaines de Ko');
    final chrono = Stopwatch()..start();
    final r = ingestPdf(pdf);
    chrono.stop();
    expect((r as IngestRefused).code, pdfRefusalTooLarge);
    expect(r.reason, isNot(contains('Exception')));
    // Le décodage s'arrête au plafond : bien moins que les 256 Mio.
    expect(chrono.elapsed, lessThan(const Duration(seconds: 20)));
  });

  test('XObject de formulaire de 256 Mio décodés : refus plafond_taille', () {
    final r = ingestPdf(_pdfBombe(10, formDecodes: 256 * _mio));
    expect((r as IngestRefused).code, pdfRefusalTooLarge);
  });

  test('plafond total : plusieurs pages sous le plafond par page', () {
    // Deux pages de 6 Mio chacune, plafond total de 10 Mio.
    final contenu = _bombe(6 * _mio);
    final pdf = _pdf([
      (_) => '<< /Type /Catalog /Pages 2 0 R >>',
      (_) => '<< /Type /Pages /Kids [3 0 R 4 0 R] /Count 2 >>',
      (_) => '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
          '/Contents 5 0 R >>',
      (_) => '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
          '/Contents 6 0 R >>',
      (_) => '<< /Length ${contenu.length} /Filter /FlateDecode >>',
      (_) => '<< /Length ${contenu.length} /Filter /FlateDecode >>',
    ], [
      null,
      null,
      null,
      null,
      contenu,
      contenu
    ]);
    const source = PdfGraphicsTextSource(
        maxDecodedBytesPerPage: 8 * _mio, maxDecodedBytesTotal: 10 * _mio);
    final r = ingestPdf(pdf, source: source);
    expect((r as IngestRefused).code, pdfRefusalTooLarge);
    // Même document, plafond total suffisant : on retombe sur « sans texte ».
    final r2 = ingestPdf(pdf,
        source: const PdfGraphicsTextSource(
            maxDecodedBytesPerPage: 8 * _mio, maxDecodedBytesTotal: 16 * _mio));
    expect((r2 as IngestRefused).code, pdfRefusalNoText);
  });

  test('minuteur vérifié pendant les éléments hors texte', () {
    final doc = _DocLent();
    // Lectures : boucle des pages (1), avant les éléments hors texte (1),
    // puis 3 « pages » d'éléments hors texte avant le dépassement.
    final r =
        ingestPdf(_pdfBombe(10), source: _Source(doc), clock: _Horloge(5));
    expect((r as IngestRefused).code, pdfRefusalTooSlow);
    expect(doc.pagesExtrasLues, 3);
  });

  test('minuteur dépassé avant les éléments hors texte : refus', () {
    final doc = _DocLent();
    final r =
        ingestPdf(_pdfBombe(10), source: _Source(doc), clock: _Horloge(1));
    expect((r as IngestRefused).code, pdfRefusalTooSlow);
    expect(doc.pagesExtrasLues, 0);
  });
}
