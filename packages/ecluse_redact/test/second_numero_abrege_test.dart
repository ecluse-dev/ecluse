import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1839 : la fin du second numéro abrégé restait lisible. Numéros fictifs.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  test('« / 35 » et « ou 12 35 » sont masqués, restauration exacte', () async {
    for (final t in [
      'Joindre au 06 39 98 12 34 / 35 demain.',
      'Tél : 06 39 98 12 34 ou 12 35, à rappeler.',
      'Tél : +33 6 39 98 12 34 / 35',
      'Tél 06 39 98 12 34 ou 35 70000 Vesoul',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(matches(RegExp(r'(/|ou) (12 )?35\b'))),
          reason: t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
  });

  test('disponibilités, fréquences, heures et voies : lisibles', () async {
    for (final fin in [
      '/ 24 h', 'ou 2 fois', '/ 7 j', '/ 24h/24', 'ou 18 heures', //
      'ou 12 fois', '/ 12/03/2026',
    ]) {
      expect(
          await masque('Astreinte au 06 39 98 12 34 $fin.'), endsWith(' $fin.'),
          reason: fin);
    }
    expect(await masque('Tél 06 39 98 12 34 ou 12, rue des Lilas'),
        isNot(contains('[TELEPHONE_2]')));
  });

  test('mois, doses, effectifs, milliers : lisibles (sonde)', () async {
    for (final fin in [
      'ou 12 janvier', 'ou 15 mg', 'ou 14 résidents', 'ou 12 000 euros', //
    ]) {
      expect(await masque('Astreinte 06 39 98 12 34 $fin.'), endsWith(' $fin.'),
          reason: fin);
    }
  });

  test('initiale « J. » ou « H. » derrière : le numéro reste masqué', () async {
    for (final nom in ['J. Zorvor', 'H. Brinquet']) {
      expect(await masque('Tél 06 39 98 12 34 / 35 $nom'),
          isNot(contains('/ 35')));
    }
  });

  test('sans numéro devant, rien n’est pris', () async {
    const t = 'Lits 12 / 35 occupés.';
    expect(await masque(t), t);
  });
}
