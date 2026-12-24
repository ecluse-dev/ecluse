import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1015 : comptes bancaires étrangers et numéros de routage derrière leur
/// libellé, IBAN français de longueur fausse. Valeurs synthétiques tirées à
/// graine fixe.
void main() {
  const detecteur = IdentifiantDetector();

  /// Cinq écritures d'un compte, tirées au hasard.
  String compte(Random r, int i) {
    String d(int n) => List.generate(n, (_) => r.nextInt(10)).join();
    return switch (i % 5) {
      0 => d(6 + r.nextInt(3)),
      1 => d(9 + r.nextInt(10)),
      2 => '${d(5)} ${d(5)} ${d(11)} ${d(2)}',
      3 => '${d(3)}-${d(6)}-${d(3)}',
      _ => 'NWBK${d(14)}',
    };
  }

  const libelles = [
    'Virement au BBAN {v} avant vendredi.',
    'BBAN : {v}',
    'Le numéro de compte {v} est à créditer.',
    'N° de compte : {v}',
    'Numéro de compte bancaire : {v}',
    'Numéro de compte client (BBAN) : {v}',
    'numero_de_compte={v}',
    'Code de routage {v} pour la banque.',
    'Numéro de routage : {v}',
    'routing number: {v}',
    'ABA routing number is {v}.',
    'Please credit account {v} today.',
    'Account no. {v}',
    '{"account_number": "{v}"}',
    '{"accountNumber": "{v}"}',
    '<routingNumber>{v}</routingNumber>',
    'Numéro de compte\u001F{v}',
  ];

  for (final libelle in libelles) {
    test('aucun compte en clair : $libelle', () async {
      final r = Random(1015);
      final fuites = <int>[];
      for (var i = 0; i < 200; i++) {
        final v = compte(r, i);
        final sortie =
            (await Ecluse.redact(libelle.replaceFirst('{v}', v))).maskedText;
        final restes = RegExp('[0-9]+').allMatches(v).any((g) => [
              for (var k = 0; k + 4 <= g[0]!.length; k++)
                g[0]!.substring(k, k + 4)
            ].any(sortie.contains));
        if (restes) fuites.add(i);
      }
      // Les tirages fautifs sont nommés par leur rang, jamais par leur valeur.
      expect(fuites, isEmpty);
    });
  }

  test('étendue et type : la valeur seule, le libellé reste lisible', () {
    const texte = 'Numéro de compte : 40817810099910004312, à créditer.';
    final entites = detecteur.detect(texte);
    expect(entites, hasLength(1));
    expect(entites.single.type, EntityType.identifiant);
    expect(texte.substring(entites.single.start, entites.single.end),
        '40817810099910004312');
  });

  test('la date ou l\'heure qui suit le compte reste hors de la valeur', () {
    for (final suite in ['12/03/2026', '14:30', '1,5 %', 'pour mars']) {
      final texte = 'account 123456789 $suite';
      final entites = detecteur.detect(texte);
      expect(entites, hasLength(1), reason: suite);
      expect(entites.single.value, '123456789', reason: suite);
    }
  });

  group('rejets', () {
    const lisibles = [
      'compte n° 3',
      'compte rendu 2026',
      'Compte rendu de la réunion du 12/03/2026.',
      'Numéro de compte à communiquer avant le 12/03/2026.',
      'Le numéro de compte 2024-04 est celui du mois.',
      'account 2026-03-12',
      'account since 2019',
      'Table de routage : 2 routes ajoutées en 2026.',
      'routage 4521',
      'BBAN : à renseigner',
      'Compte tenu des 12500 euros engagés, on attend.',
      'On account of the 2026 budget, we wait.',
      'accounting 123456 entries',
    ];
    for (final texte in lisibles) {
      test(texte, () async {
        expect(detecteur.detect(texte), isEmpty);
      });
    }
  });

  // Témoins comptables : phrases de bureau avec « compte », « account »,
  // « routage » et des nombres, sans compte bancaire. Le plan comptable écrit
  // derrière « numéro de compte » est le coût connu.
  const temoins = [
    'Imputer la facture sur le compte 411000 avant la clôture.',
    'Le compte 512000 présente un solde de 12450,30 euros.',
    'Compte 6064 : fournitures administratives, 320 euros.',
    'Voir le compte n° 3 du tableau de bord.',
    'Compte rendu 2026 du conseil de la vie sociale.',
    'Le compte de résultat 2025 est joint.',
    'Compte 401 fournisseurs : 14 lettrages à faire.',
    'Rapprochement du compte 580 effectué le 12/03/2026.',
    'Le solde du compte épargne atteint 25000 euros.',
    'Au compte de 2026, le total est de 184230 euros.',
    'Comptes annuels 2024 et 2025 à archiver.',
    'Écriture 20260312 passée au journal de banque.',
    'Le numéro de compte sera communiqué par courrier.',
    'Numéro de compte : voir la pièce jointe.',
    'Numéro de compte 411000, libellé « Clients ».',
    'Numéro de compte à vérifier avant le 15/04/2026.',
    'Account balance: 12500 EUR at month end.',
    'The account was opened in 2019.',
    'We account for 150000 units per year.',
    'Accounts payable: 45 invoices pending.',
    'Accounting period 2025-2026 is closed.',
    'Account manager meeting on 12/03/2026.',
    'Routage des appels vers le poste 4512 après 18 h.',
    'Table de routage : 3 entrées, mise à jour 2026.',
    'Protocole de routage OSPF, coût 100.',
    'Routing decisions are reviewed every 2026 quarter.',
    'Code de routage postal : 25000.',
    'Le numéro de routage interne est 14.',
    'La commande 784512 est à porter au compte client.',
    'Budget 2026 : 1 245 000 euros au compte de fonctionnement.',
    'BBAN : non communiqué à ce jour.',
    'Le BBAN figure sur le relevé, page 2.',
    'IBAN à fournir avant le 30/06/2026.',
    'IBAN : à compléter par le résident.',
    'Régulariser le compte 467 de 1530,00 euros.',
    'Trois comptes bancaires ouverts depuis 2018.',
    'Clôture des comptes prévue semaine 12, exercice 2026.',
    'Le compte utilisateur expire dans 90 jours.',
    'Montant porté au compte : 2 450,00 €.',
    'Ouverture du compte le 03/02/2026, frais de 15 euros.',
  ];

  test('témoins comptables : 10 % au plus sont touchés', () {
    final touches = [
      for (var i = 0; i < temoins.length; i++)
        if (detecteur.detect(temoins[i]).isNotEmpty) i
    ];
    expect(touches.length, lessThanOrEqualTo(temoins.length ~/ 10),
        reason: 'rangs touchés : $touches');
  });

  group('IBAN français de longueur fausse', () {
    test('masqué en entier et signalé « à vérifier »', () async {
      final r = Random(7);
      String d(int n) => List.generate(n, (_) => r.nextInt(10)).join();
      final fautifs = <int>[];
      for (var i = 0; i < 200; i++) {
        var longueur = 16 + r.nextInt(17);
        if (longueur == 27) longueur = 26;
        final brut = 'FR${d(longueur - 2)}';
        final v = i.isEven
            ? brut
            : [
                for (var k = 0; k < brut.length; k += 4)
                  brut.substring(k, min(k + 4, brut.length))
              ].join(' ');
        final res = await Ecluse.redact('IBAN : $v\nMerci.');
        if (res.maskedText != 'IBAN : [IBAN_1]\nMerci.' ||
            !res.warnings.any((w) => w.contains('à vérifier'))) {
          fautifs.add(i);
        }
      }
      expect(fautifs, isEmpty);
    });

    test('à la bonne longueur, rien n\'est ajouté par ce détecteur', () {
      // Clé fausse, 27 caractères : au détecteur d'IBAN de juger.
      const texte = 'IBAN FR00 0000 0000 0000 0000 0000 000 2026';
      expect(detecteur.detect(texte), isEmpty);
    });

    test('sans le libellé « IBAN », rien', () {
      expect(detecteur.detect('Référence FR0012345678901234'), isEmpty);
    });
  });
}
