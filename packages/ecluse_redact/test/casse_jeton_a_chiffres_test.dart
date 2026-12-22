import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/casse.dart';
import 'package:test/test.dart';

// P2-885 : une lettre majuscule dans un jeton à chiffres (« 12/O3/1950 », OCR)
// ne fait pas passer le texte pour « à casse ordinaire », où les noms écrits
// sans capitale ne sont plus cherchés. Noms inventés par syllabes, graine 885.

const _syllabes = [
  'vas', 'seur', 'per', 'rot', 'bril', 'mon', 'tal', 'gue', 'dru', 'pon', //
  'lac', 'vin',
];

Future<int> _enClair(String Function(String, String) modele) async {
  final r = Random(885);
  String mot() => '${_syllabes[r.nextInt(_syllabes.length)]}'
      '${_syllabes[r.nextInt(_syllabes.length)]}';
  var clair = 0;
  for (var i = 0; i < 200; i++) {
    final a = mot(), b = mot();
    final masque = (await Ecluse.redact(modele(a, b))).maskedText;
    if (masque.contains(a) || masque.contains(b)) clair++;
  }
  return clair;
}

void main() {
  const dates = [
    '12/03/1950',
    '12/o3/1950',
    'l2/03/1950',
    '12/O3/1950',
    '12/03/195O',
    'I2/03/1950',
    'lO/03/1950',
  ];

  group('nom sans capitale à côté d’une date lue avec « O » ou « I »', () {
    for (final date in dates) {
      test('$date, casse de phrase : « contacter a b »', () async {
        expect(
            await _enClair((a, b) =>
                'Patient né le $date\nMerci de contacter $a $b demain.'),
            0);
      });
      test('$date, tout en minuscules : « dossier de a b »', () async {
        expect(
            await _enClair((a, b) =>
                'patient né le $date\nvoici le dossier de $a $b transmis.'),
            0);
      });
    }

    test('une référence « Réf O3. » ne change pas la casse', () async {
      expect(
          await _enClair((a, b) => 'Réf O3. Merci de contacter $a $b demain.'),
          0);
    });
  });

  group('casseDuTexte', () {
    for (final jeton in ['12/O3/1950', '195O', 'I2/03', 'A4', 'H24', 'lO/03']) {
      test('« $jeton » ne compte pas', () {
        expect(casseDuTexte('Voir la fiche $jeton ce matin.'),
            CasseTexte.minuscules);
      });
    }

    test('un nom propre reste lu comme tel à côté d’un jeton à chiffres', () {
      expect(casseDuTexte('Voir Dupont le 12/O3/1950.'), CasseTexte.ordinaire);
      expect(casseDuTexte('Voir O. Dupont, fiche A4.'), CasseTexte.ordinaire);
    });

    test('un texte en capitales le reste malgré un « l » lu pour « 1 »', () {
      expect(
          casseDuTexte('NÉ LE l2/03/1950, VU CE MATIN.'), CasseTexte.capitales);
    });
  });

  test('texte en capitales, date « l2/03/1950 » : nom masqué', () async {
    expect(
        await _enClair((a, b) => 'PATIENT NÉ LE l2/03/1950\n'
            'MERCI DE CONTACTER ${a.toUpperCase()} ${b.toUpperCase()} DEMAIN.'),
        await _enClair((a, b) => 'PATIENT NÉ LE 12/03/1950\n'
            'MERCI DE CONTACTER ${a.toUpperCase()} ${b.toUpperCase()} DEMAIN.'));
  });
}
