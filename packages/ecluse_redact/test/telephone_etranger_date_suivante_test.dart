import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1005, seconde reprise : un numéro étranger ne prend pas le nombre qui
/// ouvre la date ou l'heure qui le suit. Numéros inventés.
void main() {
  const numero = '+45 41 64 52 29';

  const suites = [
    '12 mars 2026',
    '1er avril 2026',
    '2026-03-12',
    '2026.03.01',
    '14h30',
    '14:30',
    '3 au 7 février',
    '9 h 15',
    '12\u00A0mars',
    '01\u00A003\u00A02026',
    '14 et 16 mai',
    '22 h',
  ];

  for (final avecOption in [false, true]) {
    final option = avecOption ? 'option allumée' : 'option éteinte';
    test('la date ou l\'heure qui suit reste entière, $option', () async {
      for (final suite in suites) {
        final resultat = await Ecluse.redact(
          'Rappel au $numero $suite au service.',
          etendu: avecOption
              ? const {FamilleEtendue.dates, FamilleEtendue.heures}
              : const {},
        );
        final masque = resultat.maskedText;
        expect(masque, startsWith('Rappel au [TELEPHONE_1] '), reason: suite);
        // Masquée en entier par l'option, ou lisible en entier.
        expect(
          masque.contains(suite) ||
              RegExp(r'^Rappel au \[TELEPHONE_1\] \[(DATE|HEURE)_1\] au ')
                  .hasMatch(masque),
          isTrue,
          reason: '$suite → $masque',
        );
      }
    });
  }

  test('un groupe qui n\'ouvre pas une date reste dans le numéro', () async {
    for (final texte in [
      'Rappel au +45 41 64 52 29 12 au service.',
      'Rappel au +45 41 64-52-12 au service.',
      'Rappel au +358 40 123 45 12.',
    ]) {
      final resultat = await Ecluse.redact(texte);
      expect(resultat.maskedText, isNot(matches(RegExp(r'\d\d'))),
          reason: texte);
    }
  });
}
