import 'dart:math';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_releves_octets.dart';
import 'package:test/test.dart';

/// P2-766 : les relevés octet par octet répondent comme les expressions
/// régulières qu'ils remplacent, gardées ici comme référence.
final _invisible = RegExp(r'(^|[\s\]\)>])3\s+Tr(?![A-Za-z])');
final _texte = RegExp(r'(^|[\s\]\)>])(Tj|TJ)(?![A-Za-z])');
final _dessin = RegExp(r'/([^\s/<>\[\]()%]+)\s+Do(?![A-Za-z])');
final _nom = RegExp(r'/([^\x00\t\n\x0C\r ()<>\[\]{}/%]*)');

void _compare(Uint8List c) {
  final s = String.fromCharCodes(c);
  final raison = c.toString();
  expect(montreTexteInvisible(c), _invisible.hasMatch(s), reason: raison);
  expect(montreTexte(c), _texte.hasMatch(s), reason: raison);
  expect(nomsDessines(c).toList(),
      [for (final m in _dessin.allMatches(s)) m.group(1)],
      reason: raison);
  final noms = {for (final m in _nom.allMatches(s)) m.group(1)!};
  // Sans `#` : le décodage des échappements n'a pas changé. Une clé absente
  // du contenu ne doit pas être trouvée.
  expect(namesUsedIn([c], {...noms, 'absent'}), noms, reason: raison);
}

void main() {
  test('mêmes réponses que les motifs, chaque octet autour des opérateurs', () {
    for (var b = 0; b < 256; b++) {
      if (b == 0x23) continue;
      for (final modele in const [
        [null, 0x33, 0x20, 0x54, 0x72],
        [0x33, null, 0x54, 0x72],
        [0x33, 0x20, 0x54, 0x72, null],
        [null, 0x54, 0x6A],
        [0x54, 0x4A, null],
        [0x2F, null, 0x20, 0x44, 0x6F],
        [0x2F, 0x58, null, 0x44, 0x6F],
        [0x2F, 0x58, 0x20, 0x44, 0x6F, null],
      ]) {
        _compare(Uint8List.fromList([for (final o in modele) o ?? b]));
      }
    }
  });

  test('mêmes réponses que les motifs, contenus tirés au sort', () {
    const morceaux = [
      '3', '13', ' ', '  ', '\n', '\x00', '\x0B', '\xA0', 'Tr', 'Tj', 'TJ', //
      'T', 'r', 'Do', 'D', '/', '/X', '/Fm1', '(', ')', '[', ']', '<', '>',
      '%', '{', 'a', 'Z', '\xE9', '3 Tr', '/X Do', '(a)Tj',
    ];
    final alea = Random(766);
    var trouves = 0;
    for (var essai = 0; essai < 20000; essai++) {
      final c = Uint8List.fromList([
        for (var i = alea.nextInt(9); i > 0; i--)
          ...morceaux[alea.nextInt(morceaux.length)].codeUnits,
      ]);
      _compare(c);
      if (montreTexteInvisible(c) || nomsDessines(c).isNotEmpty) trouves++;
    }
    expect(trouves, greaterThan(1000), reason: 'tirage sans cas positif');
  });
}
