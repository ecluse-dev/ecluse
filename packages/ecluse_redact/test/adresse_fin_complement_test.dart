import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/src/heuristics/adresse_detector.dart';
import 'package:test/test.dart';

/// P2-1051 : la fin d'adresse (complément, code postal, ville) derrière une
/// adresse déjà masquée. Données synthétiques, graine fixe.
const _detecteur = AdresseDetector();

String _masque(String texte) {
  final sortie = StringBuffer();
  var i = 0;
  for (final e in resolveOverlaps(_detecteur.detect(texte))) {
    sortie
      ..write(texte.substring(i, e.start))
      ..write('§');
    i = e.end;
  }
  sortie.write(texte.substring(i));
  return sortie.toString();
}

const _racines = ['Quorv', 'Malvau', 'Renske', 'Belmor', 'Verdan', 'Maud'];

void main() {
  final alea = Random(1051);
  T tire<T>(List<T> l) => l[alea.nextInt(l.length)];
  String nom() => tire(_racines);
  int numero() => 1 + alea.nextInt(98);
  int codePostal() => 10000 + alea.nextInt(89999);

  final adresses = <String Function()>[
    () => '${numero()} rue des ${nom()}',
    () => '${numero()} avenue du ${nom()}, ${codePostal()} ${nom()}ville',
    () => 'Adresse : ${numero()} Calle ${nom()}',
    () => 'Adresse : ${nom()}gatan ${numero()}',
    () => '${numero()} ${nom()} Street',
  ];

  for (final complement in [
    'Apt.',
    'Apartment',
    'Suite',
    'Studio',
    'Piso',
    'Puerta',
    'Porte',
    'Flat',
    'Unit',
    'Appt',
  ]) {
    test('0 chiffre en clair derrière « $complement », 50 adresses', () {
      var clairs = 0;
      for (var i = 0; i < 50; i++) {
        final sep = tire([', ', ' ']);
        final lettre = tire(['', 'B', 'C']);
        final queue = tire([
          '',
          ', ${codePostal()} ${nom()}ton',
          ' ${codePostal()} ${nom()}ton',
        ]);
        final texte = '${tire(adresses)()}$sep$complement '
            '${numero()}$lettre$queue';
        if (RegExp(r'\d').hasMatch(_masque(texte))) clairs++;
      }
      expect(clairs, 0);
    });
  }

  test('la ville derrière le complément est prise', () {
    expect(_masque('12 rue des Lilas, Studio 84C, Vesoul.'), '§, §, §.');
    expect(_masque('Adresse : 12 Calle Mayor, Piso 9'), 'Adresse : § §');
  });

  test('un nombre collé qui finit la voie est pris', () {
    expect(_masque('Adresse : 14, Ronda Verdi 7'), 'Adresse : § §');
    expect(_masque('Adresse : 14, Ronda Verdi 7, puis rien.'),
        'Adresse : § §, puis rien.');
  });

  test('la personne derrière l\'adresse reste à son détecteur', () {
    expect(_masque('5 rue Haute, Porte 3, Mme Quorvaux'), '§, §, Mme Quorvaux');
  });

  test('200 témoins : 5 % au plus', () {
    final suites = <String Function()>[
      () => ', ${numero()} fois cette semaine.',
      () => ', suite ${numero()} du signalement.',
      () => ', Suite au passage du médecin.',
      () => '. Suite ${numero()} à prévoir.',
      () => ', porte fermée depuis ${numero()} jours.',
      () => ', Porte ${numero()} h 30 au plus tard.',
      () => ', Studio ${numero()} mars 2026.',
      () => '. ${numero()} personnes présentes.',
      () => ', ${numero()} repas servis.',
      () => ', Apt à la sortie.',
    ];
    var masques = 0;
    for (var i = 0; i < 200; i++) {
      const base = 'Visite au 12 rue des Lilas';
      final suite = suites[i % suites.length]();
      if (_masque('$base$suite') != 'Visite au §$suite') masques++;
    }
    expect(masques, lessThanOrEqualTo(10));
  });

  test('coût linéaire', () {
    for (final motif in [
      '1 rue Aa, Porte 3, ',
      '1 rue Aa Apt. 4 ',
      'Adresse : 1, Aa Bb 7, ',
    ]) {
      final texte = motif * (60000 ~/ motif.length);
      final montre = Stopwatch()..start();
      _detecteur.detect(texte);
      expect(montre.elapsed, lessThan(const Duration(seconds: 20)),
          reason: motif);
    }
  });
}
