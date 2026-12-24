/// P2-1100 (décision 296) : « le numéro de client est CL-863940 et MAT-75386 »
/// laissait la seconde valeur en clair. Valeurs fabriquées, graine fixe.
library;

import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  const libelles = [
    'numéro de client',
    'matricule',
    'numéro de salarié',
    'ID client',
    'identifiant client',
  ];
  final directe = <String Function(String, String)>[
    (l, v) => '$l : $v.',
    (l, v) => 'Le $l est $v.',
  ];
  final eloignee = <String Function(String, String)>[
    (l, v) => 'Le $l indiqué sur le formulaire reçu : $v.',
    (l, v) => 'Le $l de M. Quorvaux est $v.',
  ];
  const liens = [' et ', ' ou ', ', ', ' / '];

  for (final (lecture, tournures) in [
    ('directe', directe),
    ('éloignée', eloignee),
  ]) {
    for (final combien in [2, 3, 4]) {
      final cas = combien == 2 ? 200 : 100;
      test('$cas groupes de $combien valeurs, lecture $lecture : 0 en clair',
          () async {
        final alea = Random(1100 + combien);
        String chiffres(int n) => '${1 + alea.nextInt(8)}'
            '${List.generate(n - 1, (_) => alea.nextInt(10)).join()}';
        final formes = <String Function()>[
          () => 'CL-${chiffres(6)}',
          () => 'MAT-${chiffres(5)}',
          () => 'RH.${chiffres(5)}',
          () => chiffres(7),
        ];
        var enClair = 0, total = 0;
        for (var i = 0; i < cas; i++) {
          final forme = formes[i % formes.length];
          // Les préfixes changent d'une valeur à l'autre, la forme reste.
          final valeurs = [
            for (var k = 0; k < combien; k++)
              i % 4 < 2 ? formes[(i + k) % 2]() : forme(),
          ];
          final t = tournures[(i ~/ 2) % tournures.length](
              libelles[(i ~/ 4) % libelles.length],
              valeurs.join(liens[i % liens.length]));
          final r = await Ecluse.redact(t);
          expect(Ecluse.restore(r.maskedText, r.mapping), t);
          // La première valeur peut ne pas être lue : seules les suivantes
          // relèvent de cette règle.
          if (r.maskedText.contains(valeurs.first)) continue;
          total++;
          if (valeurs.skip(1).any(r.maskedText.contains)) enClair++;
        }
        expect(total, cas, reason: 'premières valeurs lues');
        expect(enClair, 0);
      });
    }
  }

  test('ce qui n’est pas une valeur de même forme reste lisible', () async {
    for (final (t, reste) in const [
      (
        'Le numéro de client est CL-863940 et 12 dossiers suivent.',
        'et 12 dossiers suivent.'
      ),
      ('Le numéro de client est CL-863940, 70000 Vesoul.', ', [ADRESSE_1].'),
      ('Le matricule est 882134, 70000 Vesoul.', ', [ADRESSE_1].'),
      (
        'Le matricule est 882134 et 125000 euros sont dus.',
        'et 125000 euros sont dus.'
      ),
      ('Le matricule est 882134, 3 agents présents.', ', 3 agents présents.'),
      ('Le matricule : 882134 et 12/03/2026.', 'et 12/03/2026.'),
      ('Le matricule : 4456, 2026 compris.', ', 2026 compris.'),
      ('Le numéro de client est CL-863940, bâtiment A-4.', ', bâtiment A-4.'),
      ('Le matricule est 882134, 125000 habitants.', ', 125000 habitants.'),
      ('Le matricule est 882134 et 450000 personnes.', 'et 450000 personnes.'),
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, endsWith(reste), reason: t);
    }
  });
}
