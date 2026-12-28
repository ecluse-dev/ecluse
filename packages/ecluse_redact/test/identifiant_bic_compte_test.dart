import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1434, repris en P2-1496 : BIC et compte derrière leur étiquette. Valeurs inventées.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  test('« est le » devant un BIC', () async {
    for (final e in ['BIC', 'SWIFT', 'Code BIC']) {
      for (final v in [
        'QZVXFRPP',
        'QZVXFRPPXXX',
        'QZVX FR 2X',
        'QZVX FR PP 886'
      ]) {
        final sortie = await masque('Son $e est le $v.');
        expect(sortie, isNot(contains('QZVX')), reason: sortie);
      }
    }
  });

  test('« Compte » seul devant dix ou onze chiffres', () async {
    const valeurs = ['48151623420', '4815162342', '4815 1623 420'];
    for (final v in valeurs) {
      for (final t in [
        'Compte : $v',
        'Compte $v',
        'Compte n° $v',
        'Son Compte est le $v.',
        'Merci de noter : Compte $v.',
      ]) {
        final sortie = await masque(t);
        expect(sortie, isNot(contains(RegExp('4815|162342'))), reason: sortie);
      }
    }
  });

  test('un nom après « BIC est le » reste un nom, que le dossier apprend',
      () async {
    for (final (nom, patronyme) in [
      ('PAUL ROUX', 'ROUX'),
      ('JEAN BRUN', 'BRUN'),
      ('PAUL ROUX 250', 'ROUX'),
    ]) {
      for (final a in ['BIC est le', 'SWIFT est la']) {
        final dossier = Dossier();
        final premier = await Ecluse.redact('$a $nom.', dossier: dossier);
        expect(premier.maskedText, contains('[NOM_1]'), reason: '$a $nom');
        final suite =
            await Ecluse.redact('Objet : suivi $patronyme', dossier: dossier);
        expect(suite.maskedText, isNot(contains(patronyme)), reason: '$a $nom');
      }
    }
  });

  test('« compte » verbe n’est pas lu', () async {
    for (final t in [
      'Il compte 1500000000 habitants.',
      'Le stock compte 2500 1000 2000 pièces.',
      'Besançon compte 1200000000 euros de PIB.',
      'Elle compte 1234567890 pas.',
    ]) {
      expect(await masque(t), t);
    }
  });

  test('le texte est restauré à l’identique', () async {
    const t = 'Son Compte est le 4815 1623 420, son BIC est le QZVXFRPP.';
    final r = await Ecluse.redact(t);
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
  });

  test('témoins inchangés', () async {
    const temoins = [
      'Compte 12 personnes',
      'Compte rendu n° 4512',
      'Le compte 606100 est soldé.',
      'Compte 40110000 à lettrer.',
      'La commune compte 1 500 000 000 briques.',
      'Le réseau compte 125000 abonnés.',
      'Compte 2025 2026 en préparation.',
      'Le BIC est le même que l’an dernier.',
      'Le SWIFT est la norme.',
    ];
    for (final t in temoins) {
      expect(await masque(t), t);
    }
  });

  // P2-1595 : les familles de témoins de la sonde de #2199, valeurs non rondes.
  test('« compte » verbe après une ponctuation ou « un » n’est pas lu',
      () async {
    for (final t in [
      'Lundi, compte 2483917465 pas.',
      'Besançon, compte 1287456321 habitants.',
      'La mairie : compte 1347852196 visites cumulées.',
      'Au total, compte 2547896314 pas.',
      'Il faut un compte 1234567891 fois.',
    ]) {
      expect(await masque(t), t);
    }
  });

  test('un montant, un total, des années ne sont pas un compte', () async {
    for (final t in [
      'Total du compte : 1587463219 euros',
      'Total du compte : 1587463219,50 €',
      'Total du compte : 1587463219,50 EUR',
      'Besançon, compte 1287456321 € de budget.',
      'Compte 2025 2026 2027',
      'Compte 6061000000 fournitures.',
      'Total du compte : 1500000000',
    ]) {
      expect(await masque(t), t);
    }
  });

  test('un mot en capitales après « BIC est le » n’est pas un BIC', () async {
    for (final mot in [
      'BESANCON',
      'MONTBELIARD',
      'CHAMPAGNOLE',
      'DOCUMENT',
      'VIREMENT',
      'PAIEMENT',
      'DIMANCHE',
      'ROUSSEAU',
    ]) {
      final t = 'Le BIC est le $mot à joindre.';
      expect(await masque(t), isNot(contains('IDENTIFIANT')), reason: mot);
    }
  });

  test('un numéro de compte suivi d’un mot reste masqué', () async {
    for (final t in [
      'Marc Lefèvre, compte 48151623420 à la banque.',
      'Dossier, compte 48151623420 ouvert au nom de Paul Morel.',
      'Merci, compte 48151623420 toujours ouvert.',
      'Compte 48151623420 clos.',
      'Son compte 48151623420 depuis mars.',
      'Compte 48151623420 EUR',
      'Relevé : compte : 48151623420 soldés.',
      'Merci, compte 48151623420 Paris.',
    ]) {
      expect(await masque(t), isNot(contains('48151623420')), reason: t);
    }
  });

  test('un BIC allemand ou belge derrière « est le » reste masqué', () async {
    for (final v in ['QZVXDEFF', 'QZVXBEBB', 'QZVXDEPP', 'QZVXDE5M']) {
      expect(await masque('Son BIC est le $v.'), isNot(contains(v)), reason: v);
    }
  });
}
