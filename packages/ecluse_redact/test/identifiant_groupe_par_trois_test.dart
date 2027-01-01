import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1755 : derrière une étiquette déjà lue, un identifiant écrit par groupes
/// de trois n'est plus masqué en partie (mesure P2-1743). Valeurs inventées,
/// graine 1755.
void main() {
  final alea = Random(1755);
  String trois() => '${100 + alea.nextInt(900)}';

  const etiquettes = [
    'IPP', 'IEP', 'Matricule', 'N° d’allocataire', 'Numéro de salarié', //
    'N° salarié',
  ];
  const liens = [' : ', ' ', ':\u00A0'];
  const blancs = [' ', '\u00A0', '\u202F'];

  for (final etiquette in etiquettes) {
    test('« $etiquette » et une valeur groupée', () async {
      for (var i = 0; i < 27; i++) {
        final b = blancs[i % 3];
        final valeur = [
          for (var k = 0; k < 2 + i % 3; k++) trois(),
        ].join(b);
        final texte = 'Mme Morvaux, $etiquette${liens[i ~/ 3 % 3]}$valeur.';
        final r = await Ecluse.redact(texte);
        final debut = texte.indexOf(valeur);
        for (var p = debut; p < debut + valeur.length; p++) {
          if (!RegExp('[0-9]').hasMatch(texte[p])) continue;
          expect(r.entities.any((e) => e.start <= p && p < e.end), isTrue,
              reason: 'en clair : cas $i, position $p');
        }
        expect(r.maskedText, endsWith('.'));
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
    });
  }

  test('« Numéro de salarié » sans deux-points, d’un seul tenant', () async {
    for (final v in ['62157369', '48213', 'K4821337', '2026-482133']) {
      final r = await Ecluse.redact('Mme Zelgof, Numéro de salarié $v.');
      expect(r.maskedText, isNot(contains(v)));
    }
  });

  test('les phrases sans numéro restent lisibles', () async {
    for (final texte in [
      'Le numéro de salarié est à renseigner.',
      'Numéro d’allocataire inconnu.',
      'IPP 2026',
      'Matricule : 12 ans.',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });
}
