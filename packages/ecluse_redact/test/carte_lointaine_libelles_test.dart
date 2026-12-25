import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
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

  // P2-1114 : « carte » seule suivie d'une personne, et « carte à débiter ».
  test('200 cartes par tournure restante : aucun chiffre en clair', () async {
    const tournures = [
      'Carte de Mme Claire Martin : ',
      'Carte de M. Paul Durand : ',
      'Sa carte, à débiter : ',
      'Carte à débiter : ',
      'Carte bancaire :\n',
    ];
    final alea = Random(1114);
    var clair = 0;
    for (var i = 0; i < 200; i++) {
      final carte = _paquets(_chiffres(alea, 16));
      for (final t in tournures) {
        for (final valeur in [carte, carte.replaceAll(' ', ' - ')]) {
          final r = await Ecluse.redact('$t$valeur');
          if (r.maskedText
              .replaceAll(RegExp(r'\[[A-Z_]+\d+\]'), '')
              .contains(RegExp(r'\d'))) {
            clair++;
          }
        }
      }
    }
    expect(clair, 0);
  });

  test('un montant ou « européens » derrière la carte ne la découvre pas',
      () async {
    final alea = Random(2114);
    var clair = 0;
    for (var i = 0; i < 200; i++) {
      final carte = _paquets(_chiffres(alea, 16));
      for (final suite in [' 250 €', ' européens']) {
        final r = await Ecluse.redact('Carte bancaire : $carte$suite');
        if (!r.maskedText.startsWith('Carte bancaire : [CARTE_BANCAIRE_1]')) {
          clair++;
        }
      }
    }
    expect(clair, 0);
  });

  test('témoins des tournures ajoutées : rien de lu comme carte', () async {
    for (final t in const [
      'Carte de M. Durand perdue depuis le 12 03 2026.',
      'Carte de Mme Morel : 06 39 98 41 27 07 00 55 82 19',
      'La carte à débiter n’est pas arrivée.',
      'Visa : 2024 - 2025 - 2026 - 2027',
      'Carte de crédit 05 2026 06 2026 07 2026',
      'Carte bancaire :\n\n416 79840 58 208030',
      'Carte bancaire : 1 250 000 000 000 €',
      'Carte bancaire : 12 500 000 000 000 250 €',
      'Carte de séjour n° 1234567890123',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(contains('CARTE_BANCAIRE')), reason: t);
    }
  });

  test('un NIR derrière « Carte de Mme » reste un NIR', () async {
    final r =
        await Ecluse.redact('Carte de Mme Claire Martin : 185057800608491');
    expect(r.entities.map((e) => e.type), contains(EntityType.nir));
    expect(r.maskedText, isNot(contains('CARTE_BANCAIRE')));
  });
}
