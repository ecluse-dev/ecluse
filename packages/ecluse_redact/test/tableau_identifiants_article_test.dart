import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1815 : les intitulés de P2-1804 écrits avec l'article (« ID du
/// patient ») ou suivis de « n° » (« Badge n° ») (sonde de #2485). Valeurs
/// inventées, graine 1815.
void main() {
  const entetes = [
    'ID du patient', 'ID de la patiente', 'Identifiant du résident',
    'Identifiant de la résidente', 'Code du patient', 'Code de la résidente',
    'Code de l’agent', 'Code du client', 'Code de l’usagère',
    'N° de l’usager', 'N° du résident', 'N° de la résidente',
    'Numéro du client',
    'N° de la mutuelle', 'N° de la CAF', 'N° de la MDPH', 'N° de la Sécu',
    'N° de l’INS', 'N° du NDA', 'IPP du patient', 'N° de séj.',
    'Badge n°', 'Badge N°', 'Badge no', 'Badge numéro', 'Mat. n°', 'INS n°',
    'NIP n°', 'NDA n°', //
  ];

  for (final entete in entetes) {
    test('$entete : 0 en clair sur 50', () async {
      final alea = Random(1815);
      var enClair = 0;
      for (var i = 0; i < 50; i++) {
        final sep = const [';', '\t', '|'][alea.nextInt(3)];
        final n = '${100000 + alea.nextInt(899999)}';
        final texte = 'Nom$sep$entete\nZorvor$sep$n';
        final r = await Ecluse.redact(texte);
        if (r.maskedText.contains(n)) enClair++;
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
      expect(enClair, 0);
    });
  }

  test('date, horaire et lot restent lisibles sous « Badge » et « Mat. »',
      () async {
    for (final entete in ['Badge', 'Mat.', 'Badge n°', 'Mat. n°']) {
      for (final v in [
        '12/03/2026', '3.11.2026', '2026-03-12', '07h30', '7 h 30 - 14 h 00',
        '08:00-16:30', 'lot 250', 'Lot 250', //
      ]) {
        final texte = 'Poste;$entete\nSoin;$v';
        expect((await Ecluse.redact(texte)).maskedText, contains(v),
            reason: texte);
      }
    }
  });

  test('sous « Badge » et « Mat. », un numéro reste masqué', () async {
    for (final v in [
      '250', '2026', '12032026', 'lot 250481', 'A250', '12/03/20267',
      '250-481', '08:00 250481', //
    ]) {
      for (final entete in ['Badge', 'Mat. n°']) {
        final r = await Ecluse.redact('Poste;$entete\nSoin;$v');
        expect(r.maskedText, isNot(contains(v)), reason: '$entete $v');
      }
    }
  });

  test('sonde de #2505 : une date de 19xx reste masquée', () async {
    for (final entete in ['Badge', 'Mat.', 'Badge n°', 'Mat. n°']) {
      for (final v in [
        '12/03/1985', '12.03.1985', '12-03-1985', '1985-03-12', '05.11.1947', //
      ]) {
        final r = await Ecluse.redact('Nom;$entete\nZorvor;$v');
        expect(r.maskedText, isNot(contains(v)), reason: '$entete $v');
      }
    }
  });
}
