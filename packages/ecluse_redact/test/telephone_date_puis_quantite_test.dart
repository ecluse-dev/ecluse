import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1753 : dans un tableau, une date suivie d'une quantité n'est pas un
/// téléphone (mesure P2-1739). Valeurs inventées, graine 1753.
void main() {
  final alea = Random(1753);
  String deux(int max) => '${1 + alea.nextInt(max)}'.padLeft(2, '0');

  test('date⇥quantité : aucun jeton TELEPHONE', () async {
    for (final sep in ['/', '.', '-']) {
      for (var i = 0; i < 100; i++) {
        final date = '${deux(9)}$sep${deux(12)}${sep}20${20 + alea.nextInt(9)}';
        final texte = '$date\\t${alea.nextInt(1000)}';
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains('TELEPHONE')), reason: 'cas $i');
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
    }
  });

  test('les numéros restent masqués', () async {
    String paire() => alea.nextInt(100).toString().padLeft(2, '0');
    for (var i = 0; i < 100; i++) {
      final paires = ['06', '39', '98', paire(), paire()];
      for (final numero in [
        paires.join('/'),
        paires.join('\\t'),
        '07/09/20\\t24\\t${paire()}',
        '07/09/2024\\t13 ${paire()}',
        '07/09/2024\\t${paires.join(' ')}',
      ]) {
        final texte = 'Rappel\\t$numero\\tfin';
        final r = await Ecluse.redact(texte);
        final fin = texte.indexOf('\\tfin');
        expect(
          r.entities.any((e) => e.start < fin && e.end >= fin),
          isTrue,
          reason: 'cas $i : fin du numéro en clair',
        );
      }
    }
  });
}
