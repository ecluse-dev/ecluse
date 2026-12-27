import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1392 : dans un tableau, « 12/05/1950⇥06 39 98 12 34 » ou
/// « 12/05/1950⇥20 » était lu comme un seul numéro : la date partait sous
/// `[TELEPHONE]`. Données inventées.
void main() {
  const detecteur = TelephoneDetector();

  Set<int> chiffresCouverts(String texte) => {
        for (final e in detecteur.detect(texte))
          for (var i = e.start; i < e.end; i++)
            if (RegExp('[0-9]').hasMatch(texte[i])) i,
      };

  test('tableau à en-tête entier : la date est une date, le numéro un numéro',
      () async {
    for (final sep in ['\t', ' \t']) {
      final texte = [
        ['Nom', 'Prénom', 'Date de naissance', 'Téléphone', 'Chambre']
            .join(sep),
        ['Martin', 'Julie', '12/05/1950', '06 39 98 12 34', '20'].join(sep),
        ['Petit', 'Marc', '03/11/1961', '06 39 98 45 67', '7'].join(sep),
      ].join('\n');
      final r = await Ecluse.redact(texte);
      expect(
          RegExp(r'\[DATE_NAISSANCE_\d+\]').allMatches(r.maskedText).length, 2,
          reason: r.maskedText);
      expect(r.maskedText, isNot(contains('12/05/1950')));
      expect(r.maskedText, isNot(contains('06 39 98')));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    }
  });

  test('sans colonne téléphone : le numéro de chambre n’emporte pas la date',
      () async {
    final texte = [
      'Nom\tPrénom\tDate de naissance\tChambre',
      'Martin\tJulie\t05/01/1964\t16',
      'Petit\tMarc\t09/08/1951\t22',
    ].join('\n');
    final r = await Ecluse.redact(texte);
    expect(RegExp(r'\[DATE_NAISSANCE_\d+\]').allMatches(r.maskedText).length, 2,
        reason: r.maskedText);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });

  test('aucun chiffre perdu : la date reste lue, coupée du numéro', () {
    for (final texte in [
      '12/05/1950\t06 39 98 12 34',
      '12/05/1950  \t 06 39 98 12 34',
      '05/01/1964\t16',
    ]) {
      final debut = texte.indexOf(RegExp('[0-9]'));
      expect(
          chiffresCouverts(texte),
          {
            for (var i = debut; i < texte.length; i++)
              if (RegExp('[0-9]').hasMatch(texte[i])) i,
          },
          reason: texte);
      expect(
          detecteur
              .detect(texte)
              .where((e) => e.start < debut + 10)
              .every((e) => e.end <= debut + 10),
          isTrue,
          reason: texte);
    }
  });

  test('devant une espace ou un saut de ligne, la lecture ne change pas', () {
    expect(
        detecteur.detect('Vu le 08/03/2006 03 11 08 25 55').map((e) => e.value),
        contains('08/03/2006 03'));
  });

  test('un numéro à espaces doublées reste entier', () {
    final lus = detecteur.detect('au 03  81  22  33  44 ce soir');
    expect(lus.single.value, '03  81  22  33  44');
  });

  test('beaucoup de dates et de numéros : coût linéaire', () {
    final texte = '12/05/1950\t06 39 98 12 34\n' * 4000;
    final chrono = Stopwatch()..start();
    detecteur.detect(texte);
    expect(chrono.elapsed, lessThan(const Duration(seconds: 20)));
  });
}
