import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1749 : en « ; » et « , », une ligne vide au milieu d'une liste ne fait
/// plus perdre les colonnes de noms et de matricules. Données inventées,
/// graine 1749.
void main() {
  const syl = ['ba', 'ro', 'mi', 'quel', 'vor', 'tan', 'du', 'lin', 'pra'];
  const prenoms = ['Julie', 'Hugo', 'Emma', 'Louis', 'Claire', 'Paul'];
  const entetes = ['Nom', 'Prénom', 'Matricule', 'Téléphone', 'Adresse'];

  for (final sep in const [';', ',']) {
    for (final vides in const [false, true]) {
      test('séparateur « $sep »${vides ? ', cases vides' : ''}', () async {
        var noms = 0;
        var matricules = 0;
        for (var i = 0; i < 10; i++) {
          final r = Random(1749 + i);
          String mot() {
            final m = List.generate(2 + r.nextInt(2), (_) => syl[r.nextInt(9)])
                .join();
            return m[0].toUpperCase() + m.substring(1);
          }

          final rangees = [
            for (var l = 0; l < 20; l++)
              [
                mot(),
                prenoms[r.nextInt(prenoms.length)],
                'BK${10000 + r.nextInt(89999)}',
                '06 39 98 ${10 + r.nextInt(89)} ${10 + r.nextInt(89)}',
                '${1 + r.nextInt(89)} rue des Lilas 25000 Besançon',
              ]
          ];
          if (vides) {
            for (final c in rangees) {
              for (var k = 2; k < 5; k++) {
                if (r.nextInt(4) == 0) c[k] = '';
              }
            }
          }
          final texte = [
            entetes.join(sep),
            for (final c in rangees.take(10)) c.join(sep),
            '',
            for (final c in rangees.skip(10)) c.join(sep),
          ].join('\n');
          final masque = (await Ecluse.redact(texte)).maskedText;
          noms += rangees.where((c) => masque.contains(c[0])).length;
          matricules += rangees
              .where((c) => c[2].isNotEmpty && masque.contains(c[2]))
              .length;
        }
        expect((noms, matricules), (0, 0));
      });
    }
  }
}
