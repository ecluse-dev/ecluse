import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-414, reprise 1 (rapport de la sonde sur #740 : 85 régressions). La
/// lecture ajoutée ne remplace jamais une lecture de `main` : quand un nombre
/// court (clé de NIR, fin d'un numéro, lit, âge, heure) précède la date, ou
/// quand un autre numéro l'encadre, la fin du numéro ne part pas en clair.
/// Chemin : `Ecluse.redact` (ce que reçoit le LLM). Données synthétiques.

Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

bool presentSeul(String masque, String groupe) =>
    RegExp('(?<![0-9])${RegExp.escape(groupe)}(?![0-9])').hasMatch(masque);

String v(String s) =>
    s.replaceAll('\n', '⏎').replaceAll(' ', '⍽').replaceAll(' ', '⍽');

void main() {
  const nb = ' ';
  final prefixes = <String>[
    'lit 12 ',
    'chambre 4 ',
    'âge 87 ',
    'Consultation n° 3 ',
    'Vu à 9 h 15 ',
    'Vu le 1 ',
    'Hélène Garcia 12 ',
    'Mme Hélène Garcia 87 ',
    'Patient 2 84 05 25 056 123 79\n',
    'NIR 2 84 05 25 056 123 79 ',
    'Tél 04 54 56 28 41\n',
    'Tél 04 54 56 28 41 ',
  ];
  final dates = [
    '08/03/2006',
    '08-03-2006',
    '08 03 2006',
    '08${nb}03${nb}2006'
  ];
  final numeros = <String, List<String>>{
    '04 54 56 28 41': ['54', '56', '28', '41'],
    '03-11-08-25-55': ['11', '25', '55'],
    '0311 082 555': ['0311', '082', '555'],
  };

  for (final p in prefixes) {
    for (final d in dates) {
      for (final n in numeros.entries) {
        for (final b in [' ', '\n']) {
          final t = '$p$d$b${n.key}';
          test('fin du numéro masquée : ${v(t)}', () async {
            final m = await masque(t);
            for (final g in n.value) {
              expect(presentSeul(m, g), isFalse,
                  reason: 'groupe $g dans ${v(m)}');
            }
          });
        }
      }
    }
  }

  group('deux numéros encadrent une date', () {
    for (final t in [
      'Tél 04 54 56 28 41\n08 03 2006\n03 81 12 34 56',
      'Tél 04 54 56 28 41 08 03 2006 03 81 12 34 56',
      'Tél. 04 54 56 28 41 08/03/2006 03-11-08-25-55',
      'Vu le 08/03/2006 0311 082 555 puis 12 09/03/2006 0381 123 456',
      'Vu le 08/03/2006 04 54 56 28 41 puis 12 09/03/2006 0381 123 456',
    ]) {
      test(v(t), () async {
        final m = await masque(t);
        for (final g in [
          '54',
          '56',
          '28',
          '41',
          '12',
          '34',
          '082',
          '555',
          '123',
          '456',
          '0381',
          '11',
          '25'
        ]) {
          if (g == '12' && t.contains('puis 12')) continue; // texte à lui
          expect(presentSeul(m, g), isFalse, reason: '$g dans ${v(m)}');
        }
      });
    }
  });

  group('voisins de la zone modifiée', () {
    test('nom voisin après un numéro à tirets', () async {
      final m = await masque('Vu le 08 03 2006 03-11-08-25-55 Hélène Garcia');
      expect(m, isNot(contains('Garcia')));
      expect(m, isNot(contains('25')));
    });
    test('NIR voisin avant la date', () async {
      final m =
          await masque('NIR 2 84 05 25 056 123 79 08/03/2006 0311 082 555');
      expect(m, contains('[NIR_1]'));
      expect(presentSeul(m, '082'), isFalse);
      expect(presentSeul(m, '555'), isFalse);
    });
  });

  group('témoins : rien de plus masqué', () {
    for (final t in [
      'Vu le 08/03/2006 150 patients',
      'Vu le 08/03/2006 à 14 h 30',
      'Lot 12 03 2024 avec 150 euros',
      'Posologie 1-0-1 le 08/03/2006',
    ]) {
      test(t, () async {
        expect(await masque(t), isNot(contains('[TELEPHONE')));
      });
    }
  });
}
