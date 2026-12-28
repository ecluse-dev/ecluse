import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Noms inventés à initiale vocalique (élision) et non.
List<String> noms(int n, List<String> debuts) {
  const milieux = ['va', 'mi', 'lou', 'ba', 'ti', 'go', 'ran', 'po'];
  const fins = ['dic', 'mont', 'rix', 'nau', 'vart', 'zan', 'quin', 'lac'];
  final alea = Random(1548);
  final s = <String>{};
  while (s.length < n) {
    s.add('${debuts[alea.nextInt(debuts.length)]}${milieux[alea.nextInt(8)]}'
        '${fins[alea.nextInt(8)]}');
  }
  return s.toList();
}

Future<String> puis(String premier, String second) async {
  final d = Dossier();
  await Ecluse.redact(premier, dossier: d);
  final r = await Ecluse.redact(second, dossier: d);
  expect(Ecluse.restore(r.maskedText, r.mapping), second);
  return r.maskedText;
}

void main() {
  test('« Julie de X » : « X » repris dans les trois casses', () async {
    var clairs = 0;
    for (final nom in noms(60, ['Ker', 'Tal', 'Vor', 'Bri'])) {
      for (final appris in ['Julie de $nom', 'Julie de ${nom.toUpperCase()}']) {
        for (final repris in [nom, nom.toLowerCase(), nom.toUpperCase()]) {
          if ((await puis('$appris est là.', 'Vu $repris ce matin.'))
              .contains(repris)) {
            clairs++;
          }
        }
      }
    }
    expect(clairs, 0);
  });

  test('« D’X » en capitales pour un nom appris', () async {
    var clairs = 0;
    for (final nom in noms(80, ['Ar', 'Or', 'Ul', 'Ev'])) {
      for (final amorce in ['M.', 'Julie']) {
        final sortie = await puis(
            '$amorce $nom est là.', 'LE SAC D’${nom.toUpperCase()} EST LÀ.');
        if (sortie.contains(nom.toUpperCase())) clairs++;
      }
    }
    expect(clairs, 0);
  });

  test('aucune commune ni mot courant appris ; « D’ACCORD » inchangé',
      () async {
    for (final (premier, second) in [
      ('Julie de Besançon est là.', 'Vu Besançon ce matin.'),
      ('Julie de Vesoul est là.', 'Vu Vesoul ce matin.'),
      ('Julie de Service est là.', 'Le Service est fermé.'),
      ('Julie de Nuit est là.', 'La Nuit est calme.'),
      ('M. Arvelin est là.', 'D’ACCORD POUR LUNDI.'),
    ]) {
      expect(await puis(premier, second), second, reason: premier);
    }
  });
}
