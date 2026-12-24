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
      expect(r.maskedText, 'IBAN : [IDENTIFIANT_1]. Merci.');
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
}
