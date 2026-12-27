/// P2-1501 : des chiffres au milieu d'une empreinte étaient lus comme un RPPS
/// ou un FINESS. Empreintes et numéros inventés (graine 1501).
library;

import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

const _hex = '0123456789abcdef';

Future<List<DetectedEntity>> _lit(String texte) async => [
      ...const RppsDetector().detect(texte),
      for (final e in await const FinessDetector()
          .detect(NormalizedText.identity(texte)))
        if (e.type == EntityType.finess) e,
    ];

/// Numéro de [longueur] chiffres à clé de Luhn juste.
String _luhn(Random r, int longueur) {
  final base = List.generate(longueur - 1, (_) => r.nextInt(10)).join();
  for (var c = 0; c < 10; c++) {
    if (isLuhnValid('$base$c')) return '$base$c';
  }
  throw StateError('sans clé');
}

void main() {
  test('2 000 empreintes avec un numéro de clé juste au milieu : rien',
      () async {
    final r = Random(1501);
    String suite(int n) => List.generate(n, (_) => _hex[r.nextInt(16)]).join();
    var lus = 0;
    for (var i = 0; i < 2000; i++) {
      final taille = const [32, 40, 64, 128][i % 4];
      final numero = _luhn(r, i.isEven ? 9 : 11);
      final avant = r.nextInt(taille - numero.length - 1) + 1;
      final empreinte = '${suite(avant - 1)}a$numero'
          'f${suite(taille - avant - numero.length - 1)}';
      lus += (await _lit('Empreinte : $empreinte')).length;
      lus += (await _lit('Empreinte : ${empreinte.toUpperCase()}')).length;
    }
    expect(lus, 0);
  });

  test('un numéro collé à son libellé reste lu', () async {
    final r = Random(15010);
    for (var i = 0; i < 40; i++) {
      final rpps = _luhn(r, 11);
      final finess = _luhn(r, 9);
      for (final texte in ['RPPS$rpps', 'ADELI/RPPS$rpps', 'ref:a$rpps']) {
        expect(await _lit(texte), isNotEmpty, reason: texte);
      }
      for (final texte in ['FINESS$finess', 'n$finess', 'ABCDEF$finess']) {
        expect(await _lit(texte), isNotEmpty, reason: texte);
      }
    }
  });

  test('suite de moins de 32, ou sans lettre : comme avant', () async {
    final rpps = _luhn(Random(1), 11);
    expect(await _lit('${'ab' * 10}$rpps'), isNotEmpty); // 31
    expect(await _lit('${'ab' * 10}c$rpps'), isEmpty); // 32
    expect(await _lit('${'0' * 40} $rpps'), isNotEmpty);
  });

  test('coût linéaire sur une longue suite hexadécimale', () async {
    final texte = 'a123456782' * 20000;
    final chrono = Stopwatch()..start();
    await _lit(texte);
    expect(chrono.elapsed, lessThan(const Duration(seconds: 3)));
  });
}
