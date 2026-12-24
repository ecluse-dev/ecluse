import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

/// P2-1080 : derrière son libellé, un numéro de carte groupé autrement ou à
/// clé de Luhn fausse partait en clair. Numéros fabriqués avec une graine.
void main() {
  const detecteur = CarteBancaireDetector();
  final alea = Random(1080);

  /// Jamais « 0 » en tête : « 00 … » est un téléphone.
  String numero(int n) => [
        1 + alea.nextInt(9),
        for (var i = 1; i < n; i++) alea.nextInt(10),
      ].join();

  String grouper(String c) {
    final sortie = StringBuffer();
    var i = 0;
    while (i < c.length) {
      final n = min(2 + alea.nextInt(5), c.length - i);
      sortie.write(c.substring(i, i + n));
      i += n;
      if (i < c.length) sortie.write(alea.nextBool() ? ' ' : '-');
    }
    return sortie.toString();
  }

  const libelles = [
    'Carte de crédit : ',
    'carte bancaire du titulaire, numéro ',
    'My credit card number is ',
    'Visa n° ',
    'La Mastercard de la personne est le ',
    'Amex : ',
  ];

  for (final libelle in libelles) {
    test('« $libelle » : 200 numéros, aucun chiffre en clair', () {
      for (var i = 0; i < 200; i++) {
        final valeur = grouper(numero(13 + i % 7));
        final texte = '$libelle$valeur, merci.';
        final trouve = detecteur.detect(texte);
        expect(trouve.map((e) => e.value), [valeur], reason: 'cas $i');
      }
    });
  }

  test('montant, téléphone, IBAN : pas lus comme une carte', () {
    for (final texte in [
      'Carte bancaire : solde de 1 250 000 000 000 € au total',
      'Visa : appeler le 0033 6 12 34 56 78 demain',
      'Carte bancaire, IBAN FR76 3000 6000 0112 3456 7890 189',
      'Carte bancaire rattachée au compte FR 76 3000 6000 0112 3456 7890 189',
      'Visa : appeler le +33 6 12 34 56 78 90 12',
    ]) {
      expect(detecteur.detect(texte), isEmpty, reason: texte);
    }
  });

  test('200 témoins : rien de masqué', () {
    final temoins = <String Function()>[
      () => 'La carte bancaire expire bientôt. Dossier ${numero(14)} clos.',
      () => 'Le visa de travail est en cours, référence ${numero(9)}.',
      () => 'Colis ${numero(15)} expédié hier.',
      () => 'Carte vitale présentée, lot ${numero(13)}.',
      () => 'Commande ${numero(16)} payée par carte.',
    ];
    var masques = 0;
    for (var i = 0; i < 200; i++) {
      final t = temoins[i % temoins.length]();
      // « Commande … » peut avoir une clé juste par hasard : déjà le cas avant.
      if (detecteur.detect(t).any((e) => e.confidence < 0.9)) masques++;
    }
    expect(masques, lessThanOrEqualTo(10));
  });

  test('coût linéaire sur un long texte chargé en libellés', () {
    int temps(int n) {
      final t = 'Visa ${'a' * 200} ' * n;
      final chrono = Stopwatch()..start();
      detecteur.detect(t);
      return chrono.elapsedMicroseconds;
    }

    temps(100);
    expect(temps(4000) / max(temps(1000), 1), lessThan(10));
  });
}
