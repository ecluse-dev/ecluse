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
}
