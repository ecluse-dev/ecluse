import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1161 : « Visa : `<carte>` 12 03 1985 » ne mange plus le jour de la date.
/// Cartes et numéros fabriqués (graine fixe), clé de Luhn calculée.

bool _luhn(String chiffres) {
  var somme = 0;
  for (var i = 0; i < chiffres.length; i++) {
    var v = int.parse(chiffres[chiffres.length - 1 - i]);
    if (i.isOdd) v = v * 2 > 9 ? v * 2 - 9 : v * 2;
    somme += v;
  }
  return somme % 10 == 0;
}

/// Visa de 13 ou 16 chiffres à clé juste.
String _carte(Random r, int n) {
  var c = '4';
  while (c.length < n - 1) {
    c += '${r.nextInt(10)}';
  }
  for (var k = 0;; k++) {
    if (_luhn('$c$k')) return '$c$k';
  }
}

String _groupe(String c, String sep) => [
      for (var i = 0; i < c.length; i += 4) c.substring(i, min(i + 4, c.length))
    ].join(sep);

String _deux(int v) => '$v'.padLeft(2, '0');

void main() {
  const libelles = ['Visa : ', 'CB ', 'Carte bancaire : ', '', 'Le numéro : '];
  for (final (nom, n, sep) in [
    ('16 chiffres à blancs', 16, ' '),
    ('16 chiffres à traits d’union', 16, '-'),
    ('13 chiffres par quatre', 13, ' '),
  ]) {
    test('200 cartes, $nom : date intacte, carte masquée en entier', () async {
      final r = Random(1147);
      final fautes = <int>[];
      for (var i = 0; i < 200; i++) {
        final s = [' ', '.', '-'][i % 3];
        final date = '${_deux(1 + r.nextInt(28))}$s'
            '${_deux(1 + r.nextInt(12))}$s${1940 + r.nextInt(80)}';
        final debut = libelles[i % libelles.length];
        final texte = '$debut${_groupe(_carte(r, n), sep)} $date';
        final masque = (await Ecluse.redact(texte)).maskedText;
        if (masque != '$debut[CARTE_BANCAIRE_1] $date') fautes.add(i);
      }
      expect(fautes, isEmpty);
    });
  }

  test('un téléphone qui suit la carte reste masqué en entier', () async {
    final r = Random(7);
    for (var i = 0; i < 50; i++) {
      final tel =
          '06 ${List.generate(4, (_) => _deux(r.nextInt(100))).join(' ')}';
      final texte = 'Carte bancaire : ${_groupe(_carte(r, 16), ' ')} $tel';
      final masque = (await Ecluse.redact(texte)).maskedText;
      expect(masque, 'Carte bancaire : [CARTE_BANCAIRE_1] [TELEPHONE_1]',
          reason: '$i');
    }
  });

  test('les formes de la sonde de #1739 restent aussi masquées', () async {
    for (final (texte, attendu) in [
      (
        'Visa : 4790 0727 0316 0106 06 75 96 09 39 12 ans',
        'Visa : [CARTE_BANCAIRE_1] [TELEPHONE_1] 75 96 09 39 12 ans'
      ),
      (
        'Visa : 4686 0559 9808 0805 06 10 19 21 39 07 11 22 33 44',
        'Visa : [CARTE_BANCAIRE_1] [TELEPHONE_1] 21 39 [TELEPHONE_2]'
      ),
      (
        'Visa : 4790 0727 0316 0106 06 86 10 71 95 07 11 22 33 44',
        'Visa : [CARTE_BANCAIRE_1] [TELEPHONE_1] 86 10 71 95 [TELEPHONE_2]'
      ),
      (
        'Visa : 4790 0727 0316 0106 06 08 18 58 05 24/24',
        'Visa : [CARTE_BANCAIRE_1] [TELEPHONE_1] [TELEPHONE_2]/[TELEPHONE_3]'
      ),
      (
        'Visa : 4790 0727 0316 0106 06 03 35 52 40 30 rue des Lilas',
        'Visa : [CARTE_BANCAIRE_1] [TELEPHONE_1] [TELEPHONE_2] [ADRESSE_1]'
      ),
      (
        '4047 1848 0780 1955 12 345 678',
        '[CARTE_BANCAIRE_1] [TELEPHONE_1] 345 678'
      ),
      ('4047 1848 0780 1955 12 27', '[CARTE_BANCAIRE_1] [TELEPHONE_1] 27'),
      (
        'Visa : 4978 0252 0161 2840-04/29',
        'Visa : [CARTE_BANCAIRE_1][TELEPHONE_1]/[TELEPHONE_2]'
      ),
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, attendu, reason: texte);
    }
  });
}
