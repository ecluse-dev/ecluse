import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1052 : derrière « Téléphone », « Tél », « Phone », « Mobile »,
/// « Portable » ou « Fax », 7 à 15 chiffres sont un numéro, même si leur forme
/// n'est celle d'aucun pays. Numéros tirés au sort (graine fixe), jamais copiés.
void main() {
  const detector = TelephoneDetector();

  bool enClair(String texte, [int depuis = 0]) {
    final entites = detector.detect(texte);
    for (var i = depuis; i < texte.length; i++) {
      final c = texte.codeUnitAt(i);
      if (c >= 0x30 &&
          c <= 0x39 &&
          !entites.any((e) => e.start <= i && i < e.end)) {
        return true;
      }
    }
    return false;
  }

  const libelles = [
    'Téléphone : ', 'Tél : ', 'Tél. ', 'TÉLÉPHONE : ', 'Tel: ', //
    'Phone: ', 'Mobile : ', 'Portable : ', 'Fax : ', 'Téléphone portable : ',
    'N° de téléphone : ', 'Tél ',
  ];

  String chiffres(Random r, int n) =>
      List.generate(n, (_) => r.nextInt(10)).join();

  final formes = <String, String Function(Random)>{
    'collé, 7 à 15 chiffres': (r) => chiffres(r, 7 + r.nextInt(9)),
    'zéro puis huit chiffres': (r) => '0${chiffres(r, 8)}',
    '(indicatif) numéro': (r) => '(0${chiffres(r, 4)}) ${chiffres(r, 5)}',
    '+33 à groupes de trois': (r) =>
        '+33 ${chiffres(r, 3)} ${chiffres(r, 3)} ${chiffres(r, 3)}',
    'groupes à points': (r) => '${chiffres(r, 3)}.${chiffres(r, 4)}',
    'groupes à tirets': (r) =>
        '${chiffres(r, 4)}-${chiffres(r, 4)}-${chiffres(r, 3)}',
    'groupes à espaces': (r) =>
        '${chiffres(r, 2)} ${chiffres(r, 3)} ${chiffres(r, 4)}',
    'barre': (r) => '0${chiffres(r, 2)}/${chiffres(r, 6)}',
  };

  for (final MapEntry(key: forme, value: ecrire) in formes.entries) {
    test('200 numéros « $forme » derrière un libellé : aucun chiffre en clair',
        () {
      final r = Random(1052);
      final fuites = <String>[];
      for (var i = 0; i < 200; i++) {
        final libelle = libelles[i % libelles.length];
        final texte = '$libelle${ecrire(r)}';
        if (enClair(texte, libelle.length)) fuites.add(texte);
      }
      expect(fuites, isEmpty);
    });
  }

  test('les trois cas de la fiche', () {
    for (final numero in [
      '016352683',
      '(05636) 12047',
      '+33 123 456 789',
    ]) {
      expect(enClair('Téléphone : $numero merci', 12), isFalse, reason: numero);
    }
  });

  test('une date, une heure, une quantité ne sont pas un numéro', () {
    const temoins = [
      'Tél : rappeler le 12/03/2026',
      'Tél : 12/03/2026',
      'Tél : 12 03 2026',
      'Tél : 12.03.2026',
      'Tél : 2026-03-12',
      'Tél : 12/03 14h30',
      'Tél : 14h30',
      'Tél : 14:30',
      'Mobile : 2019-2024',
      'Portable : 1500000 euros',
      'Fax : envoyé le 3 mars 2026',
      'Portable : 2 ordinateurs, 15 chargeurs',
      'Tél : 1234567a',
      'Tél : 123456',
      'Mobilier 12345678',
      'Fax : 1234567890123456789',
    ];
    for (final t in temoins) {
      expect(detector.detect(t), isEmpty, reason: t);
    }
  });

  test('la date ou l’heure qui suit le numéro reste hors du numéro', () {
    for (final suite in [' 12/03/2026', ' 14h30', ' le 12 mars']) {
      final lu = detector.detect('Tél : 016352683$suite');
      expect(lu.map((e) => e.value), ['016352683'], reason: suite);
    }
  });

  test('l’adresse qui suit reste à l’adresse', () async {
    for (final suite in [
      ' 12 rue des Lilas',
      ' 3 bis avenue Carnot',
      ' 25000 Besançon',
    ]) {
      for (final numero in ['016352683', '06 12 34 56 78']) {
        final lu = detector.detect('Tél : $numero$suite');
        expect(lu.map((e) => e.value), [numero], reason: '$numero$suite');
      }
    }
    final lu = await Ecluse.redact('Tél : 016352683 12 rue des Lilas');
    expect(lu.maskedText, isNot(contains('Lilas')));
  });

  test('deux numéros à la suite restent deux numéros', () {
    final lu = detector.detect('Tél : 01 99 00 12 34 01 99 00 56 78');
    expect(lu.map((e) => e.value), ['01 99 00 12 34', '01 99 00 56 78']);
  });

  test('avec les autres détecteurs : aucun chiffre en clair', () async {
    final r = Random(10520);
    for (var i = 0; i < 200; i++) {
      final libelle = libelles[i % libelles.length];
      final texte = '$libelle${chiffres(r, 7 + i % 9)}';
      final lu = await Ecluse.redact(texte);
      expect(
          RegExp('[0-9]{2}').hasMatch(
              lu.maskedText.replaceAll(RegExp(r'\[[A-Z_]+[0-9_.]*\]'), '')),
          isFalse,
          reason: texte);
    }
  });

  test('coût : « Tél : 1 » répété reste linéaire', () {
    final texte = 'Tél : 1 ' * 4000;
    final chrono = Stopwatch()..start();
    detector.detect(texte);
    expect(chrono.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('type du numéro libellé', () {
    final lu = detector.detect('Fax : 4471 208 3').single;
    expect(lu.type, EntityType.telephone);
  });
}
