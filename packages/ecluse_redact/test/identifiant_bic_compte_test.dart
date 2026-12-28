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
}
