import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1092, règle 2 : « M. » coupait la lecture à distance, « Carte bleue » et
// « CB » n'étaient pas des libellés. Numéros et noms fabriqués.

String _chiffres(Random alea, int n) =>
    '4${List.generate(n - 1, (_) => alea.nextInt(10)).join()}';

String _paquets(String s) =>
    '${s.substring(0, 3)} ${s.substring(3, 8)} ${s.substring(8, 10)} '
    '${s.substring(10)}';

const _libelles = [
  'Visa de M. Paul Durand : ',
  'Visa de Mme Claire Vautrin : ',
  'Amex de M. Le Goff ',
  'Carte bleue : ',
  'Carte bleue de Mme Morel : ',
  'CB ',
  'Visa CB ',
  'CB de M. Morel : ',
];

void main() {
  test('200 cartes par libellé : aucun chiffre en clair', () async {
    final alea = Random(1092);
    var clair = 0;
    for (var i = 0; i < 200; i++) {
      final carte = _paquets(_chiffres(alea, 16));
      for (final libelle in _libelles) {
        final r = await Ecluse.redact('$libelle$carte');
        if (r.maskedText
            .replaceAll(RegExp(r'\[[A-Z_]+\d+\]'), '')
            .contains(RegExp(r'\d'))) {
          clair++;
        }
      }
    }
    expect(clair, 0);
  });

  test('témoins autour de la règle : rien de masqué', () async {
    for (final t in [
      'Le CB de la machine affiche 12 000 cycles.',
      'Réf. CB-2024 du dossier 45 12',
      'Carte bleue nuit, format 10 15.',
      'CB 4012 8888',
      'Visa. M. Durand appellera le 06 39 98 41 27',
      'Carte bancaire perdue. Mme Morel joignable au 03 81 00 00 00',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(contains('CARTE_BANCAIRE')), reason: t);
    }
  });
}
