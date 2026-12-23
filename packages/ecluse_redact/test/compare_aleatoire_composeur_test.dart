import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../tool/compare_aleatoire.dart' as composeur;

/// Composeur de `bench/compare_aleatoire.sh` (P2-924, P2-965) : sans reprise du
/// nom en seconde pièce, le mode dossier ne prouverait plus rien.
void main() {
  late Directory tmp;
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('composeur'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  Future<List<Map<String, dynamic>>> compose(String mode, String nom) async {
    final chemin = '${tmp.path}/$nom.jsonl';
    await composeur.main([mode, '600', '7', chemin]);
    return [
      for (final l in File(chemin).readAsLinesSync())
        jsonDecode(l) as Map<String, dynamic>
    ];
  }

  test('dossiers : la seconde pièce reprend un mot de la première', () async {
    final pieces = await compose('genere-dossiers', 'd');
    expect(pieces, hasLength(1200));
    var reprises = 0;
    for (var i = 0; i < pieces.length; i += 2) {
      expect(pieces[i]['dossier'], i ~/ 2);
      expect(pieces[i + 1]['dossier'], i ~/ 2);
      expect([pieces[i]['id'], pieces[i + 1]['id']], [i, i + 1]);
      // Un nom peut être coupé par la mise en page dans la première pièce.
      final un = (pieces[i]['text'] as String)
          .toLowerCase()
          .replaceAll(RegExp(r'\s'), ' ');
      final mots = (pieces[i + 1]['text'] as String)
          .split(RegExp(r'[ .?]'))
          .where((m) => m.length > 3);
      if (mots.any((m) => un.contains(m.toLowerCase()))) reprises++;
    }
    expect(reprises, 600);
  });

  test('toutes les formes de P2-965 sont composées, à graine fixe', () async {
    final textes = await compose('genere', 'a');
    final composition = textes.map((t) => t['composition']).join(' ');
    for (final forme in const [
      'tableau',
      'adresse coupée',
      'courriel coupé',
      'courriel dicté',
      'salutation',
      'titre',
    ]) {
      expect(composition, contains(forme));
    }
    expect(await compose('genere', 'b'), textes);
  });
}
