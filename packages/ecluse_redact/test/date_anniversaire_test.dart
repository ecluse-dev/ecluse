import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1455 : « fêtera ses 83 ans le 14/03/2027 » donne la date de naissance
/// entière. Avec `dateDeReference` seulement. Phrases inventées (spec
/// P2-1419, formes C et D, graine 42).
const _reference = (2026, 12, 27);

const _noms = [
  'Martin', 'Bernard', 'Dubois', 'Moreau', 'Quorvaux', 'Zelmande', //
  'Drutande', 'Penvoreau', 'Roux', 'Fournier',
];
const _mois = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', //
  'septembre', 'octobre', 'novembre', 'décembre',
];

Future<RedactResult> _lire(String t, {bool option = true}) =>
    Ecluse.redact(t, dateDeReference: option ? _reference : null);

String _deux(int n) => n.toString().padLeft(2, '0');

void main() {
  test('formes C et D : 200 dates masquées sur 200, rien sans l\'option',
      () async {
    final r = Random(42);
    for (var i = 0; i < 200; i++) {
      final nom = _noms[r.nextInt(_noms.length)];
      final j = 1 + r.nextInt(28), m = 1 + r.nextInt(12);
      final age = 63 + r.nextInt(35);
      for (final date in [
        '${_deux(j)}/${_deux(m)}/2027',
        '$j ${_mois[m - 1]}',
      ]) {
        final texte = 'Mme $nom fêtera ses $age ans le $date.';
        final avec = await _lire(texte);
        expect(avec.maskedText, isNot(contains(date)), reason: texte);
        expect(avec.maskedText, contains('$age ans'), reason: texte);
        final sans = await _lire(texte, option: false);
        expect(sans.maskedText, contains(date), reason: texte);
      }
    }
  });

  test('autres tournures d\'un anniversaire de personne', () async {
    const textes = [
      'M. Zelmande a fêté ses 90 ans le 3 mai 2026.',
      'La résidente va fêter ses 92 ans le 1er avril.',
      'Il aura quatre-vingts ans le 12/06.',
      'Julie Quorvaux soufflera ses 75 bougies le 8 juin.',
      'M. Penvoreau, qui fêtera bientôt ses 81 ans le 2 juillet, va bien.',
      'Mme Quorvaux, née Zelmande, fêtera ses 83 ans le 14 mars.',
      'Mme Quorvaux (chambre 12) fêtera ses 83 ans le mardi 14 mars.',
    ];
    for (final t in textes) {
      final res = await _lire(t);
      expect(
        res.entities.where((e) => e.type == EntityType.dateNaissance),
        hasLength(1),
        reason: t,
      );
    }
  });

  test('la date ne prend pas le nombre qui la suit', () async {
    const suites = [
      ' - 12 personnes invitées.',
      ' - 39 100 Dole',
      '. 15 h au salon.',
      ' - 90 000 Belfort',
    ];
    for (final s in suites) {
      final res = await _lire('Mme Quorvaux fêtera ses 83 ans le 14/03$s');
      expect(res.maskedText, endsWith('[DATE_NAISSANCE_1]$s'), reason: s);
    }
    for (final d in ['14/03/27', '14 / 03 / 2027', '14-03-2027']) {
      final res = await _lire('Mme Quorvaux fêtera ses 83 ans le $d.');
      expect(res.maskedText, endsWith('le [DATE_NAISSANCE_1].'), reason: d);
    }
  });

  test('des choses au pluriel, puis « elles » : rien', () async {
    for (final s in ['Les associations', 'Les services', 'Les résidences']) {
      final t = '$s grandissent. Elles souffleront. Il fêtera ses 30 ans le '
          '3 mai.';
      expect((await _lire(t)).maskedText, contains('3 mai'), reason: t);
    }
  });

  test('cent anniversaires de chose : aucun masqué', () async {
    const sujets = [
      "L'association", 'La société Zorglub', "L'EHPAD des Tilleuls", //
      'La résidence Marie Curie', 'Le foyer Saint Claude', //
      'Le contrat de Mme Martin', "L'entreprise de M. Roux",
      'Le service de soins', "L'établissement", "L'amicale des anciens",
    ];
    const gabarits = [
      '{s} fêtera ses {a} ans le {d}.',
      '{s} a fêté ses {a} ans le {d}.',
      'Mme Dubois rappelle que {s} fêtera ses {a} ans le {d}.',
      '{s} grandit. Elle fêtera ses {a} ans le {d}.',
      '{s} aura {a} ans le {d}.',
      '{s}, présidée par M. Moreau, fêtera ses {a} ans le {d}.',
      'Pour les {a} ans de {s}, rendez-vous le {d}.',
      '{s} va fêter ses {a} ans le {d} avec Mme Bernard.',
      'Le {d}, {s} soufflera ses {a} bougies.',
      '{s} atteint ses {a} ans le {d}.',
    ];
    var masques = 0;
    for (var i = 0; i < gabarits.length; i++) {
      for (var k = 0; k < sujets.length; k++) {
        var s = sujets[k];
        if (gabarits[i].indexOf('{s}') > 0 && s.startsWith('L')) {
          s = 'l${s.substring(1)}';
        }
        final date = '${1 + k} ${_mois[i]}';
        final texte = gabarits[i]
            .replaceAll('{s}', s)
            .replaceAll('{a}', '${10 + 5 * i}')
            .replaceAll('{d}', date);
        if (!(await _lire(texte)).maskedText.contains(date)) masques++;
      }
    }
    expect(masques, 0);
  });
}
