import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1320 : « Y. Nom — D. Nom » sur une même ligne. Textes synthétiques ;
/// chemin mesuré : `Ecluse.redact`.
void main() {
  const syllabes = [
    'quor', 'vau', 'zel', 'tig', 'ouan', 'bre', 'dak', 'lim', //
    'gof', 'nar', 'vel', 'dri', 'pel', 'zav', 'rill',
  ];
  const courants = [
    'Martin', 'Bernard', 'Dubois', 'Thomas', 'Robert', 'Richard', 'Petit', //
    'Durand', 'Leroy', 'Moreau', 'Simon', 'Laurent', 'Lefebvre', 'Michel',
    'Garcia', 'David', 'Bertrand', 'Roux', 'Vincent', 'Fournier',
  ];
  const formes = [
    ('Signatures : ', ' — '),
    ('Signatures : ', ' - '),
    ('Signatures : ', ' / '),
    ('Signatures : ', ', '),
    ('', ' — '),
  ];

  String invente(Random r) {
    final s =
        List.generate(3, (_) => syllabes[r.nextInt(syllabes.length)]).join();
    return s[0].toUpperCase() + s.substring(1);
  }

  for (final (nature, inventes) in [('courants', false), ('inventés', true)]) {
    test('cinq formes, patronymes $nature : 5 % en clair au plus', () async {
      final r = Random(1320);
      var enClair = 0;
      var total = 0;
      for (final (debut, separateur) in formes) {
        for (var i = 0; i < 50; i++) {
          String nom() =>
              inventes ? invente(r) : courants[r.nextInt(courants.length)];
          final a = nom();
          var b = nom();
          while (b == a) {
            b = nom();
          }
          final texte = '${debut}Y. $a${separateur}D. $b\n';
          final rendu = await Ecluse.redact(texte);
          if (rendu.maskedText.contains(a)) enClair++;
          if (rendu.maskedText.contains(b)) enClair++;
          total += 2;
          expect(Ecluse.restore(rendu.maskedText, rendu.mapping), texte);
        }
      }
      expect(enClair / total, lessThanOrEqualTo(0.05), reason: '$enClair');
    });
  }

  for (final texte in [
    'Bât. A — Esc. B\n',
    'Vitamine B / C. Le patient va bien.\n',
    'A. Introduction — B. Contexte\n',
    'A. Matin, B. Soir\n',
    'A. Objet / B. Contexte\n',
    'C. Difficile / E. Coli recherchés ce jour.\n',
  ]) {
    test('pas des signataires : ${texte.trim()}', () async {
      final r = await Ecluse.redact(texte);
      expect(r.entities.where((e) => e.type == EntityType.nom), isEmpty);
    });
  }

  test('une énumération dans l’ordre de l’alphabet reste lisible', () async {
    for (final t in [
      'A. Lundi, B. Mardi',
      'C. Méthode / D. Résultats',
      'A. Rouge, B. Vert, C. Orange',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t);
    }
    final signe = await Ecluse.redact('Signatures : A. Quorvaux — B. Zelgof');
    expect(signe.maskedText, 'Signatures : [NOM_1] — [NOM_2]');
  });
}
