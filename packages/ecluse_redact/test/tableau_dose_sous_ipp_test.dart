import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1768 : sous « IPP » ou « N° de contrat », un médicament, un taux ou une
/// durée n'est pas un numéro (sonde de #2426). Valeurs inventées, graine 1768.
void main() {
  final alea = Random(1768);
  T un<T>(List<T> l) => l[alea.nextInt(l.length)];
  const seps = [';', '\t', '|'];

  final familles = <String, (List<String>, String Function())>{
    'médicaments': (
      ['IPP', 'N° IPP'],
      () => '${un([
                'oméprazole',
                'pantoprazole',
                'Ésoméprazole',
                'lansoprazole'
              ])}'
          ' ${un([10, 20, 40])}${un([' ', '\u00A0', ''])}'
          '${un(['mg', 'g', 'ml', 'µg', 'UI'])}',
    ),
    'taux': (
      ['IPP'],
      () => un([
            '${5 + alea.nextInt(60)} %',
            '${5 + alea.nextInt(60)}%',
            'IPP ${5 + alea.nextInt(60)} %',
            '${5 + alea.nextInt(60)} % (AT 2025)',
          ]),
    ),
    'contrats': (
      ['N° de contrat', 'Numéro de contrat'],
      () => un([
            'CDD ${1 + alea.nextInt(18)} mois',
            'CDI ${24 + alea.nextInt(12)}h',
            '${50 + alea.nextInt(50)} %',
            'CDD ${1 + alea.nextInt(3)} ans',
          ]),
    ),
  };

  for (final MapEntry(key: nom, value: (entetes, valeur)) in familles.entries) {
    test('$nom : 0 case masquée sur 30', () async {
      var masquees = 0;
      for (var i = 0; i < 30; i++) {
        final sep = un(seps);
        final v = valeur();
        final texte = 'Poste$sep${un(entetes)}$sep'
            'Note\nSoin$sep$v${sep}RAS';
        final r = await Ecluse.redact(texte);
        if (!r.maskedText.contains(v)) masquees++;
      }
      expect(masquees, 0);
    });
  }

  test('0 numéro en clair sur 200', () async {
    for (var i = 0; i < 200; i++) {
      final sep = un(seps);
      final entete = un([
        'IPP',
        'IEP',
        'N° IPP',
        'N° d’IPP',
        'Numéro d’IEP',
        'N° de contrat',
        'Numéro de salarié'
      ]);
      final n = '${1000000 + alea.nextInt(8999999)}';
      final v = un([n, 'A$n', '$n-25', 'CT $n']);
      final texte = 'Nom$sep$entete\nZorvor$sep$v';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(n)), reason: 'cas $i');
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    }
  });

  test('une case « nom + chiffre » reste masquée', () async {
    for (final v in ['Zorvor 12', 'Zorvor 8004512', 'Quertin 40 glob']) {
      final r = await Ecluse.redact('Poste;IPP\nSoin;$v');
      expect(r.maskedText, isNot(contains(v)), reason: v);
    }
  });

  test('sous « Matricule », rien ne change', () async {
    final r = await Ecluse.redact('Nom;Matricule\nZorvor;AB 20 g');
    expect(r.maskedText, isNot(contains('AB 20 g')));
  });

  test('sonde de #2468 : nom, numéro ou date ne passent pas par la dose',
      () async {
    const cases = [
      // Mot de tête qui n'est ni un médicament ni un contrat.
      'Zelgof 12 ans', 'BALZUC 12 ans', 'D’Aubrac 12 ans', 'karim 12 ans',
      'Ait-Ouarab 12 ans', 'Zelgof 8 h', 'Morvaux 45 g', 'Oustry 3 mois',
      'DUPRAT 4512 H', 'Balzuc 82ans', 'Quertin 12 %', 'Zelgof 4 jours',
      // Parenthèse libre.
      'oméprazole 20 mg (Morvaux)', 'oméprazole 20 mg (né Talnedon)',
      'oméprazole 20 mg (fille Zelgof)', 'oméprazole 20 mg (ch. 214 Oustry)',
      'oméprazole 20 mg (8004512)', 'oméprazole 20 mg (n° 482133)',
      'oméprazole 20 mg (12/03/51)', '12 h (Balzuc)',
      // Numéro suivi d'une lettre d'unité.
      '8004 g', '4512 G', '1234 H', '0512 h', '8004,512 g', '7745 UI',
      'A 4512 h', 'B 1204 g', 'IPP 4512 h', 'no 4512 g', 'MAT 4512 g',
      '8004 AN', '1951 ans', '8004 MG', '2041\u00A0h', '2041\u202Fg',
      'oméprazole 8004 g',
      // Seconde sonde : codes de un à trois chiffres.
      '007H', '412G', '042 g', '482 h', 'CDI 451 g', 'CDD 482 H', 'CDI 451 H',
      'ipp 042 g', 'IPP 482 h', 'Pariet 412 h', '804,12 h', '451.20 g', '41G',
    ];
    final enClair = <String>[];
    for (final v in cases) {
      for (final entete in ['IPP', 'N° de contrat', 'N° salarié']) {
        final texte = 'Nom;$entete\nVaudrin;$v';
        final r = await Ecluse.redact(texte);
        if (r.maskedText.contains(v)) enClair.add(v);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
    }
    expect(enClair, isEmpty);
  });
}
