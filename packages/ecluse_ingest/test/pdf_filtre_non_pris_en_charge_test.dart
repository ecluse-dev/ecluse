import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

/// P2-460 : un paramètre de filtre que la mesure ne sait pas borner était
/// refusé sous `plafond_taille` (« trop volumineux une fois décompressé »),
/// ce qui est inexact : le flux n'a pas été décodé, il peut être minuscule
/// (sonde sur #803, 11 prédicteurs hors norme). Il porte désormais un motif
/// dédié, fixe, sans valeur ni nom de paramètre lu dans le fichier.
///
/// Les PDF sont construits en mémoire, contenu synthétique. Chaque cas
/// s'exécute dans un isolat tué après un délai explicite.

const _motif = 'filtre_non_pris_en_charge';

/// PDF dont les objets sont numérotés dans l'ordre à partir de 1.
Uint8List _pdf(List<String> objects, List<List<int>?> streams) {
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

Uint8List _zlib(List<int> data) => Uint8List.fromList(zlib.encode(data));

/// Contenu de texte synthétique d'au moins [octets] octets.
List<int> _texte(int octets) {
  final sb = StringBuffer('BT /F1 9 Tf 40 800 Td 11 TL\n');
  var i = 0;
  while (sb.length < octets) {
    sb.write('(Ligne de texte synthetique numero $i pour la page.) Tj T*\n');
    i++;
  }
  sb.write('ET\n');
  return latin1.encode(sb.toString());
}

/// [data] découpé en lignes PNG de [colonnes] octets, chacune préfixée de
/// l'octet de filtre 0 (aucun) : ce que lit un prédicteur PNG.
List<int> _png(List<int> data, int colonnes) {
  final out = <int>[];
  for (var i = 0; i < data.length; i += colonnes) {
    final fin = i + colonnes < data.length ? i + colonnes : data.length;
    out
      ..add(0)
      ..addAll(data.sublist(i, fin))
      ..addAll(List.filled(colonnes - (fin - i), 0x20));
  }
  return out;
}

/// Page de texte unique, contenu [brut] avec [dict] dans son dictionnaire.
Uint8List _page(List<int> brut, String dict) => _pdf([
      '<< /Type /Catalog /Pages 2 0 R >>',
      '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
          '/Contents 4 0 R /Resources << /Font << /F1 << /Type /Font '
          '/Subtype /Type1 /BaseFont /Helvetica >> >> >> >>',
      '<< /Length ${brut.length} $dict >>',
    ], [
      null,
      null,
      null,
      brut,
    ]);

/// Résultat de [ingestPdf] sur [pdf] dans un isolat tué après [delai] :
/// `[code ou 'texte', message de refus ou '']`.
Future<List<String>> _sousDelai(Uint8List pdf,
    {int maxPerPage = 32 * 1024 * 1024,
    Duration delai = const Duration(seconds: 10)}) async {
  final port = ReceivePort();
  final isolat = await Isolate.spawn((List<Object> m) {
    final r = ingestPdf(m[0] as Uint8List,
        source: PdfGraphicsTextSource(
            maxDecodedBytesPerPage: m[2] as int,
            maxDecodedBytesTotal: 4 * (m[2] as int)));
    (m[1] as SendPort).send(switch (r) {
      IngestRefused(:final code, :final reason) => [code ?? '', reason],
      IngestedText() => ['texte', ''],
    });
  }, [pdf, port.sendPort, maxPerPage]);
  try {
    return (await port.first.timeout(delai) as List).cast<String>();
  } on TimeoutException {
    return ['délai dépassé', ''];
  } finally {
    isolat.kill(priority: Isolate.immediate);
    port.close();
  }
}

void main() {
  group('P2-460 : motif dédié aux paramètres de filtre non pris en charge', () {
    // Les 11 prédicteurs hors norme de la sonde (ISO 32000-1, § 7.4.4.4 :
    // 1, 2 et 10 à 15 seulement), contenu encodé en PNG, /Columns 60.
    for (final predicteur in [3, 4, 5, 6, 7, 8, 9, 16, 17, 255, 1 << 40]) {
      test('/Predictor $predicteur : $_motif', () async {
        final r = await _sousDelai(_page(
            _zlib(_png(_texte(2000), 60)),
            '/Filter /FlateDecode '
            '/DecodeParms << /Predictor $predicteur /Columns 60 >>'));
        expect(r[0], _motif);
      }, timeout: const Timeout(Duration(seconds: 30)));
    }

    // Les autres paramètres que la mesure refuse (cas « refus à motif fixe »
    // de P2-455).
    for (final params in [
      '/Predictor 2 /Colors 0',
      '/Predictor 2 /Columns 0',
      '/Predictor 2 /Columns -5',
      '/Predictor 12 /Columns -5',
      '/Predictor 12 /BitsPerComponent 3',
      '/Predictor 2 /BitsPerComponent 4',
      '/Predictor 12 /Colors 33',
    ]) {
      test('$params : $_motif', () async {
        final r = await _sousDelai(_page(_zlib(_texte(2000)),
            '/Filter /FlateDecode /DecodeParms << $params >>'));
        expect(r[0], _motif);
      }, timeout: const Timeout(Duration(seconds: 30)));
    }

    test('le message ne cite ni le paramètre ni sa valeur', () async {
      final r = await _sousDelai(_page(
          _zlib(_texte(2000)),
          '/Filter /FlateDecode '
          '/DecodeParms << /Predictor 255 /Colors 7 /Columns 4242 >>'));
      expect(r[0], _motif);
      for (final fragment in [
        'Predictor',
        'Colors',
        'Columns',
        '255',
        '4242',
        'DecodeParms',
        'FlateDecode',
      ]) {
        expect(r[1], isNot(contains(fragment)));
      }
    }, timeout: const Timeout(Duration(seconds: 30)));
  });

  group('P2-460 : témoins inchangés', () {
    test('vraie bombe de décompression : toujours plafond_taille', () async {
      final r = await _sousDelai(
          _page(_zlib(List.filled(8 << 20, 0x20)), '/Filter /FlateDecode'),
          maxPerPage: 1 << 20);
      expect(r[0], pdfRefusalTooLarge);
    }, timeout: const Timeout(Duration(seconds: 30)));

    // Une ligne de prédicteur plus longue que le budget de la page : le
    // paramètre est pris en charge, c'est la taille qui dépasse.
    test('ligne de 2^40 colonnes : toujours plafond_taille', () async {
      final r = await _sousDelai(_page(
          _zlib(_texte(2000)),
          '/Filter /FlateDecode '
          '/DecodeParms << /Predictor 12 /Columns 1099511627776 >>'));
      expect(r[0], pdfRefusalTooLarge);
    }, timeout: const Timeout(Duration(seconds: 30)));

    test('prédicteurs de la norme : texte lu', () async {
      for (final (brut, params) in [
        (_zlib(_texte(2000)), '/Predictor 1'),
        (_zlib(_texte(2000)), '/Predictor 2 /Columns 1'),
        (_zlib(_png(_texte(2000), 60)), '/Predictor 12 /Columns 60'),
        (_zlib(_png(_texte(2000), 60)), '/Predictor 15 /Columns 60'),
      ]) {
        final r = await _sousDelai(
            _page(brut, '/Filter /FlateDecode /DecodeParms << $params >>'));
        expect(r[0], 'texte', reason: params);
      }
    }, timeout: const Timeout(Duration(seconds: 30)));
  });
}
