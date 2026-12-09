import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';

/// Outils communs aux tests PDF construits en mémoire (contenu synthétique).

/// PDF dont les objets sont numérotés dans l'ordre à partir de 1 ; le
/// catalogue est l'objet 1.
Uint8List pdfObjets(List<String> objects, List<List<int>?> streams) {
  final out = BytesBuilder();
  final offsets = <int>[];
  out.add(latin1.encode('%PDF-1.7\n%\xe2\xe3\xcf\xd3\n'));
  for (var i = 0; i < objects.length; i++) {
    offsets.add(out.length);
    out.add(latin1.encode('${i + 1} 0 obj\n${objects[i]}'));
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

/// Compression zlib (FlateDecode).
Uint8List zlibOctets(List<int> data) => Uint8List.fromList(zlib.encode(data));

/// Exécute [ingestPdf] sur [pdf] dans un isolat tué après [delai]. Renvoie
/// le code de refus (ou `'texte:<texte lu>'`) et la durée de l'ingestion
/// mesurée dans l'isolat, ou `'délai dépassé'` : sur un PDF qui boucle, le
/// test échoue par dépassement, il ne bloque jamais la CI.
Future<(String, Duration)> ingestionSousDelai(Uint8List pdf,
    {int maxPerPage = 32 * 1024 * 1024,
    Duration delai = const Duration(seconds: 10)}) async {
  final port = ReceivePort();
  final isolat = await Isolate.spawn((List<Object> m) {
    final chrono = Stopwatch()..start();
    final r = ingestPdf(m[0] as Uint8List,
        source: PdfGraphicsTextSource(
            maxDecodedBytesPerPage: m[2] as int,
            maxDecodedBytesTotal: 4 * (m[2] as int)));
    chrono.stop();
    (m[1] as SendPort).send([
      switch (r) {
        IngestRefused(:final code) => code,
        IngestedText(:final text) => 'texte:$text',
      },
      chrono.elapsedMicroseconds,
    ]);
  }, [pdf, port.sendPort, maxPerPage]);
  try {
    final m = await port.first.timeout(delai) as List;
    return (m[0] as String, Duration(microseconds: m[1] as int));
  } on TimeoutException {
    return ('délai dépassé', delai);
  } finally {
    isolat.kill(priority: Isolate.immediate);
    port.close();
  }
}
