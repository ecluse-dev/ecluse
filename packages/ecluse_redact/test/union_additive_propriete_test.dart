import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/src/prolongation_particule.dart';
import 'package:test/test.dart';

/// Propriété de P2-906 (décision 251) : un caractère (lettre ou chiffre)
/// couvert par l'une des deux lectures reste couvert dans leur union.
void main() {
  /// Lecture composée au hasard : triée et sans chevauchement.
  List<DetectedEntity> lecture(Random g, String texte) {
    final res = <DetectedEntity>[];
    var i = g.nextInt(6);
    while (i < texte.length) {
      final fin = min(texte.length, i + 1 + g.nextInt(14));
      res.add(DetectedEntity(
        type: g.nextBool() ? EntityType.nom : EntityType.etablissement,
        start: i,
        end: fin,
        value: texte.substring(i, fin),
        confidence: 0.7,
      ));
      i = fin + g.nextInt(8);
    }
    return res;
  }

  test('sans texte, un établissement de main ne fait pas perdre un nom', () {
    DetectedEntity e(EntityType t, int a, int b) => DetectedEntity(
        type: t, start: a, end: b, value: 'x' * (b - a), confidence: 0.7);
    final union = unionAdditive([
      e(EntityType.etablissement, 0, 20)
    ], [
      e(EntityType.etablissement, 0, 12),
      e(EntityType.nom, 13, 28),
    ]);
    expect(union.map((x) => (x.start, x.end)), [(0, 20), (20, 28)]);
  });

  test('union de deux lectures composées au hasard (graine 906)', () {
    final g = Random(906);
    const alphabet = 'abcdeABé12  \u00A0.-';
    for (var n = 0; n < 20000; n++) {
      final texte = [
        for (var k = 0; k < 10 + g.nextInt(50); k++)
          alphabet[g.nextInt(alphabet.length)]
      ].join();
      final main = lecture(g, texte);
      final tete = lecture(g, texte);
      for (final avecTexte in [texte, null]) {
        final union = unionAdditive(main, tete, texteNoms: avecTexte);
        // Sans texte, seul un amas où main a un établissement est complété :
        // la tête n'est alors exigée que pour les tirages avec texte.
        final exiges = avecTexte == null ? main : [...main, ...tete];
        var finPrecedente = 0;
        for (final e in union) {
          expect(e.start, greaterThanOrEqualTo(finPrecedente));
          expect(e.value, texte.substring(e.start, e.end));
          finPrecedente = e.end;
        }
        for (final e in exiges) {
          for (var k = e.start; k < e.end; k++) {
            if (!RegExp(r'[abcdeABé12]').hasMatch(texte[k])) continue;
            expect(union.any((u) => u.start <= k && k < u.end), isTrue,
                reason: 'tirage $n, position $k');
          }
        }
      }
    }
  });
}
