import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1072 : « MME X APPELLE. » puis, pièce suivante, « X RAPPELLERA. ».
// Noms inventés, graine fixe.

const _debuts = ['QUOR', 'ZAV', 'BREL', 'DROU', 'VERD', 'MALV', 'AUBR', 'ORV'];
const _fins = [
  'VAUX',
  'RILLEC',
  'ARD',
  'VIER',
  'ELLET',
  'AINEAU',
  'OUX',
  'ANT'
];
const _verbes = [
  'APPELLE', 'RAPPELLE', 'ARRIVE', 'REFUSE', 'DEMANDE', 'SIGNALE', 'REVIENT', //
  'DORT', 'MANGE', 'SORT', 'PART', 'ATTEND', 'CONFIRME', 'ACCEPTE', 'MARCHE', //
  'PLEURE', 'TOMBE', 'PRÉVIENT', 'RÉCLAME', 'CONTACTE',
];

List<String> _noms() {
  final r = Random(1072);
  final noms = <String>{};
  while (noms.length < 200) {
    noms.add('${_debuts[r.nextInt(8)]}${_fins[r.nextInt(8)]}'
        '${const ['', 'IN', 'OT', 'EAU'][r.nextInt(4)]}');
  }
  return noms.toList();
}

void main() {
  test('200 noms × 20 verbes : rien en clair dans la pièce suivante', () async {
    var clairs = 0;
    for (final nom in _noms()) {
      for (final verbe in _verbes) {
        final dossier = Dossier();
        await Ecluse.redact('MME $nom $verbe.', dossier: dossier);
        final suite = await Ecluse.redact('$nom RAPPELLERA.', dossier: dossier);
        if (suite.maskedText.contains(nom)) clairs++;
      }
    }
    expect(clairs, 0);
  });

  test('le verbe suivi d’un complément : le patronyme est appris', () async {
    for (final phrase in [
      'M. MALVAUX MARCHE SEUL.',
      'M. QUORVAUX ARRIVE DE VESOUL.',
    ]) {
      final dossier = Dossier();
      await Ecluse.redact(phrase, dossier: dossier);
      final nom = phrase.split(' ')[1];
      final suite = await Ecluse.redact('$nom RAPPELLERA.', dossier: dossier);
      expect(suite.maskedText, isNot(contains(nom)));
    }
  });

  test('un mot courant devant le verbe n’est pas appris', () async {
    for (final mot in ['FILS', 'DOCTEUR', 'ACCUEIL']) {
      final dossier = Dossier();
      await Ecluse.redact('MME $mot APPELLE.', dossier: dossier);
      final suite = await Ecluse.redact('$mot RAPPELLERA.', dossier: dossier);
      expect(suite.maskedText, contains(mot));
    }
  });
}
