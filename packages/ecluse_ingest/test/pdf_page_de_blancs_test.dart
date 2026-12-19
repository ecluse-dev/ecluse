import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-766 (cause D de la mesure P2-759) : une page faite de 31 Mio de blancs
/// occupait 2,5 s l'isolat unique de la démo, et jusqu'à 4,9 s si elle déclare
/// toutes les familles de ressources.
///
/// Le temps partait dans des expressions régulières appliquées au contenu
/// entier, qui essaient un début de motif à chaque blanc.
const _mio = 1024 * 1024;
const _texte = 'BT /F1 12 Tf 50 700 Td (Mme Zorglub Odile est venue ce jour. ) '
    'Tj ET\n';

Uint8List _pdf(String debut, int blancs, {String fin = '', String res = ''}) {
  final contenu = zlibOctets((BytesBuilder()
        ..add(latin1.encode(debut))
        ..add(Uint8List(blancs)..fillRange(0, blancs, 0x20))
        ..add(latin1.encode(fin)))
      .takeBytes());
  return pdfObjets([
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Count 1 /Kids [5 0 R] >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
    '<< /Length ${contenu.length} /Filter /FlateDecode >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R '
        '/Resources << /Font << /F1 3 0 R >> $res >> >>',
  ], [
    null,
    null,
    null,
    contenu,
    null
  ]);
}

/// Toutes les familles dont la marche relève les noms dans le contenu.
const _familles = '/XObject << /X 3 0 R >> /Pattern << /P 3 0 R >> '
    '/ColorSpace << /C /DeviceRGB >> /Shading << /S 3 0 R >> '
    '/ExtGState << /G << /LW 1 >> >>';

/// Meilleure de trois lectures : un à-coup de la machine ne compte pas.
(IngestResult, Duration) _lire(Uint8List pdf) {
  late IngestResult r;
  Duration? best;
  for (var i = 0; i < 3; i++) {
    final chrono = Stopwatch()..start();
    r = ingestFile(pdf, filename: 'a.pdf');
    final t = chrono.elapsed;
    if (best == null || t < best) best = t;
  }
  return (r, best!);
}

void main() {
  // Seuil large (règle de `cout_sans_horloge_test.dart`) : avant la
  // correction, 4,8 s et 3,5 s sur la machine de la mesure.
  const seuil = Duration(seconds: 3);

  test('31 Mio de blancs, toutes les ressources déclarées : lue vite', () {
    final (r, duree) = _lire(_pdf(_texte, 31 * _mio, res: _familles));
    expect((r as IngestedText).text.trim(),
        'Mme Zorglub Odile est venue ce jour.');
    expect(duree, lessThan(seuil));
  });

  test('31 Mio de blancs sans texte : refusée vite, même motif', () {
    final (r, duree) =
        _lire(_pdf('', 31 * _mio, fin: '0 0 m 1 1 l S', res: _familles));
    expect((r as IngestRefused).code, 'sans_texte');
    expect(duree, lessThan(seuil));
  });
}
