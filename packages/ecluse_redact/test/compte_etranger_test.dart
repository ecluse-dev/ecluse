import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// Compte bancaire étranger ou numéro de routage derrière son libellé
// (P2-1015). Valeurs tirées d'une graine fixe : aucune n'est réelle.

const _libelles = [
  'BBAN',
  'numéro de compte',
  'N° de compte',
  'Compte n°',
  'compte bancaire',
  'account',
  'account number',
  'Account No.',
  'routing number',
  'numéro de routage',
  'routage',
  'ABA routing number',
  'accountNumber',
];

const _temoins = [
  'compte n° 3 à clôturer',
  'compte rendu 2026',
  'Compte rendu du 12/03/2026',
  'compte 606100 fournitures',
  'écriture au compte 411000',
  'compte de résultat 2025-2026',
  'solde du compte 512000 : 15000 €',
  'Account manager since 2019',
  'routage réseau 10.0 à revoir',
  'numéro de compte : à compléter',
  'account created on 2026-03-12',
  'compte bancaire ouvert le 12 mars 2026',
  'compte épargne 1500 €',
  'account balance 125000 EUR',
  'compte de 25000 euros',
  'numéro de compte : 12/03/2026',
  'BBAN à fournir avant le 31/12/2026',
  'compte tenu des 12500 dossiers',
  'account du 12/03/2026',
  'numéro de compte au 2026-03-12',
];

void main() {
  test('0 / 200 en clair par libellé, restauration exacte', () async {
    final r = Random(1015);
    String d(int n) => List.generate(n, (_) => r.nextInt(10)).join();
    final formes = <String Function()>[
      () => d(8),
      () => d(11),
      () => '${d(4)} ${d(4)} ${d(4)}',
      () => '${d(2)}-${d(2)}-${d(2)} ${d(8)}',
      () => 'GB${d(14)}',
      () => '${d(3)}-${d(6)}-${d(3)}',
    ];
    for (final libelle in _libelles) {
      for (var i = 0; i < 200; i++) {
        final v = formes[i % formes.length]();
        final texte = 'Virement, $libelle : $v, merci.';
        final sortie = await Ecluse.redact(texte);
        for (final bloc in RegExp('[0-9]{4,}').allMatches(v)) {
          expect(sortie.maskedText, isNot(contains(bloc.group(0)!)),
              reason: texte);
        }
        expect(Ecluse.restore(sortie.maskedText, sortie.mapping), texte);
      }
    }
  });

  test('témoins comptables lisibles', () async {
    for (final texte in _temoins) {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });

  test('la date, l’heure et le montant qui suivent ne sont pas pris', () async {
    for (final suite in [
      '12/03/2026',
      '2026-03-12',
      '14h30',
      '12 mars 2026',
      '1500,00',
      '250 €',
    ]) {
      final m = (await Ecluse.redact('account 12345678 $suite')).maskedText;
      expect(m, 'account [IDENTIFIANT_1] $suite');
    }
  });

  test('IBAN français de longueur fausse derrière « IBAN » : masqué', () async {
    for (final v in [
      'FR123000400003123456789014',
      'FR12 3000 4000 0312 3456 7890 1234 5',
    ]) {
      final r = await Ecluse.redact('IBAN : $v. Merci.');
      expect(r.maskedText, 'IBAN : [IBAN_1]. Merci.');
    }
  });

  test('IBAN de bonne longueur : ce qui le suit reste lisible', () async {
    for (final iban in [
      'FR6232003688565653523266085',
      'FR46 2096 8947 9498 3882 0151 456',
    ]) {
      for (final suite in [
        '28-01-2023',
        '14 septembre 2021',
        '1 places',
        '49 ans',
        '2026'
      ]) {
        final m = (await Ecluse.redact('IBAN : $iban $suite noté.')).maskedText;
        expect(m, endsWith(' $suite noté.'), reason: '$iban $suite');
      }
    }
  });

  // Reprise (décision 282) : cas de la sonde de #1604. Valeurs synthétiques.
  test('sonde : le numéro reste masqué en entier devant un nom ou un mot',
      () async {
    for (final suite in [
      'Maillard',
      'MAILLARD',
      'Maire',
      'Marsault',
      'Novak',
      'Octave',
      'Décamps',
      'Septier',
      'Juillard',
      'Eurin',
      'Avrillon',
      'Janvion',
      'mars 2026',
      'euros',
    ]) {
      for (final libelle in ['account', 'Compte bancaire :']) {
        final m =
            (await Ecluse.redact('$libelle 0041 7265 8394 $suite')).maskedText;
        expect(m, isNot(contains(RegExp('[0-9]{4} [0-9]|8394'))),
            reason: '$libelle / $suite : $m');
      }
    }
  });

  test('sonde : un montant ou un compte de choses reste lisible', () async {
    for (final texte in [
      'compte bancaire : 125000 €',
      'compte bancaire : 125000€',
      'account 2500000 USD',
      'compte bancaire 2500000 EUR',
      'account 125000 euros',
      'compte bancaire 100000,50',
      'compte bancaire 100000.50 €',
      'compte bancaire : 100 000,50 €',
      'routing 100 000 packets',
      'account 100000 users',
      'compte bancaire n° 2026/2027',
      'an account of 1914-1918',
      'compte bancaire 125000 2026',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });

  test('sonde : libellés longs, guillemets, retour à la ligne', () async {
    for (final avant in [
      'Numéro de compte :\n',
      'Numéro de compte :\r\n  ',
      'Numéro de compte\n',
      'Numéro de compte : n° ',
      'Numéro de compte client : ',
      'N° de compte courant : ',
      'numéro du compte : ',
      'Numéro de compte bancaire (BBAN) : ',
      'Compte bancaire (RIB) : ',
      'Numéro de compte : « ',
      'Numéro de compte : “',
    ]) {
      for (final v in ['00417265839', '0041 7265 8394']) {
        final texte = '$avant$v';
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, '$avant[IDENTIFIANT_1]', reason: texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
    }
  });

  // Un compte n'est pas un montant : zéro en tête, plus de neuf chiffres ou
  // groupes de quatre.
  test('un compte suivi d’une devise ou d’une année reste masqué', () async {
    for (final texte in [
      'account 00417265839 EUR',
      'account 40817810099910004312 USD',
      'account 00417265839 2026',
      'Numéro de compte : 4081781009 euros',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText,
          isNot(contains(RegExp('[0-9]{8}'))),
          reason: texte);
    }
  });

  test('IBAN français écrit avec des points : aucun groupe en clair', () async {
    final r = await Ecluse.redact('IBAN : FR76.3000.6000.0112.3456.7890.18');
    expect(r.maskedText, 'IBAN : [IBAN_1]');
  });

  test('IBAN de longueur fausse : signalé « à vérifier »', () async {
    final alea = Random(282);
    String d(int n) => List.generate(n, (_) => alea.nextInt(10)).join();
    final fautifs = <int>[];
    for (var i = 0; i < 200; i++) {
      var n = 16 + alea.nextInt(17);
      if (n == 27) n = 26;
      final brut = 'FR${d(n - 2)}';
      final v = i.isEven
          ? brut
          : [
              for (var k = 0; k < brut.length; k += 4)
                brut.substring(k, min(k + 4, brut.length))
            ].join(' ');
      final r = await Ecluse.redact('IBAN : $v\nMerci.');
      if (r.maskedText != 'IBAN : [IBAN_1]\nMerci.' ||
          !r.warnings.any((w) => w.contains('à vérifier'))) {
        fautifs.add(i);
      }
    }
    // Les tirages sont nommés par leur rang, jamais par leur valeur.
    expect(fautifs, isEmpty);
  });
}
