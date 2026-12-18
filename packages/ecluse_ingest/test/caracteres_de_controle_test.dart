import 'dart:convert';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

/// P2-756 (cause C de la mesure P2-748) : un `.txt` de 14 Mio de caractères de
/// contrôle était lu comme du texte. Chacun s'écrit en six caractères dans une
/// réponse JSON (`\u0001`) : la démo y prenait 330 Mio de plus.
const _refus = 'Le fichier contient trop de caractères de contrôle : ce n\'est '
    'probablement pas du texte brut, fichier refusé.';

IngestResult _lit(String texte, [String nom = 'a.txt']) =>
    ingestFile(utf8.encode(texte), filename: nom);

void main() {
  test('14 Mio de caractères de contrôle : refusé, motif fixe', () {
    final r = _lit('\x01' * (14 * 1024 * 1024));
    expect((r as IngestRefused).reason, _refus);
  });

  // Tous les formats lus comme du texte brut passent par la même réponse.
  for (final ext in ['txt', 'md', 'csv', 'tsv', 'json', 'html', 'xml']) {
    test('.$ext : refusé de la même façon', () {
      expect(
          (_lit('a\x02\x03b' * 10, 'a.$ext') as IngestRefused).reason, _refus);
    });
  }

  test('le motif ne cite rien du fichier', () {
    final r = _lit('Quenelle${'\x1b' * 20}') as IngestRefused;
    expect(r.reason, _refus);
  });

  test('lu à 10 %, refusé au-delà', () {
    final texte = '${'a' * 900}${'\x01' * 100}';
    expect((_lit(texte) as IngestedText).text, texte);
    expect(_lit('$texte\x01'), isA<IngestRefused>());
  });

  test('un caractère de contrôle par phrase ne fait rien refuser', () {
    const texte = 'Bonjour à tous.\x0b';
    expect((_lit('$texte$texte') as IngestedText).text, '$texte$texte');
  });

  test('tabulations, fins de ligne et sauts de page : jamais comptés', () {
    final texte = '\t\r\n\f' * 1000;
    expect((_lit(texte) as IngestedText).text, texte);
  });

  test('un journal de terminal en couleur reste lu', () {
    final texte = '\x1b[32mService fermé ce jour\x1b[0m\n' * 50;
    expect((_lit(texte) as IngestedText).text, texte);
  });
}
