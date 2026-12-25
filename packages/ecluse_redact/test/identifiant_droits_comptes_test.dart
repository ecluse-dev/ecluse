import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1115 : numéros de droits et de comptes (permis, mutuelle, AMC, CAF, AME,
// France Travail, CESU, URSSAF). Valeurs fabriquées.

const _directs = [
  'Permis n° ',
  'N° de permis : ',
  'Son permis porte le numéro ',
  'Numéro de mutuelle : ',
  'N° de mutuelle : ',
  'Mutuelle n° ',
  'N° AMC : ',
  'Allocataire CAF n° ',
  'Allocataire n° ',
  'N° CAF : ',
  'Son numéro CAF est le ',
  'Numéro AME : ',
  'N° AME ',
  'Identifiant France Travail : ',
  "N° demandeur d'emploi : ",
  'Numéro CESU : ',
  'N° employeur URSSAF : ',
  'Virement sur le compte ',
];

const _eloignes = [
  'Numéro de mutuelle du salarié : ',
  'N° CAF de Mme Claire Vautrin : ',
  'Identifiant France Travail de la personne : ',
  "N° demandeur d'emploi de l'intéressé : ",
  'Le numéro CESU de cet employeur est ',
];

String _valeur(Random alea, int rang) {
  String n(int k) =>
      '${1 + alea.nextInt(9)}${List.generate(k - 1, (_) => alea.nextInt(10)).join()}';
  return switch (rang % 4) {
    0 => n(8),
    1 => n(12),
    2 => '${n(7)}${'ABCDEFGHJK'[alea.nextInt(10)]}',
    _ => 'Z${n(9)}',
  };
}

void main() {
  for (final libelle in [..._directs, ..._eloignes]) {
    test('200 valeurs derrière « $libelle » : 0 en clair', () async {
      final alea = Random(1115);
      var clair = 0;
      for (var i = 0; i < 200; i++) {
        final v = _valeur(alea, i);
        final r = await Ecluse.redact('$libelle$v.');
        if (r.maskedText.contains(RegExp(r'(?<![A-Z_])\d{4}'))) clair++;
      }
      expect(clair, 0);
    });
  }

  test('témoins : rien de masqué', () async {
    for (final t in [
      'Permis de visite n° 14',
      'Mutuelle : MGEN',
      'Allocataire CAF n° 2 du foyer',
      'La CAF a versé 1408 euros',
      'N° CAF : à demander',
      'Numéro de mutuelle : voir la carte 2026',
      'Virement sur le compte 606100 au titre de mars',
      'Virement sur le compte de 1 250 000 euros',
      'Le permis porte le numéro 12',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t);
    }
  });
}
