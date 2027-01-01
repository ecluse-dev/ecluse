import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1667 (mesure `agent/specs/P2-1658.md`) : « 12b rue » et « 12 b rue »
/// laissaient le numéro et la lettre en clair, parfois toute l'adresse.
void main() {
  test('le numéro et sa lettre minuscule sont masqués', () async {
    for (final (t, numero) in [
      ('Il habite 12b rue des Lilas.', '12b'),
      ('Il habite 12 b rue des Lilas.', '12 b'),
      ('Demeurant 7a avenue Victor Hugo, 25000 Besançon.', '7a'),
      ('Adresse : 3 c impasse Pasteur', '3 c'),
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(contains(numero)), reason: r.maskedText);
      expect(r.maskedText, contains('[ADRESSE_1]'), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
  });

  test('ce qui n’est pas un numéro de voie reste lisible', () async {
    for (final t in [
      'Annexe 12 b : voir page 3',
      'La 2e rue à droite.',
      'Lot 4 d’allée centrale.',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t, reason: t);
    }
  });

  // Sonde de #2346 : le numéro commençait dans la fin d’un SIRET, l’adresse
  // chevauchait alors l’identifiant et se perdait.
  test('un numéro de voie ne commence pas dans un autre nombre', () async {
    for (final t in [
      'SIRET : 81234567800013 b rue des Lilas, 25000 Besançon',
      'SIRET 812 345 678 00013 a rue des Lilas, 25000 Besançon',
      '81234567800013 d chemin Neuf, 70000 Vesoul',
      'SIREN 812 345 676 b rue des Lilas, 25000 Besançon',
      'Siège : 81234567800013 a route de Belfort, 25000 Besançon',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(contains('Lilas')), reason: r.maskedText);
      expect(r.maskedText, isNot(contains('chemin Neuf')),
          reason: r.maskedText);
      expect(r.maskedText, isNot(contains('Belfort')), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
  });

  // Retrait de la décision 398 : sans code postal, l’adresse avalait la
  // personne qui suit, et le `Dossier` ne l’apprenait plus.
  test('la personne derrière la voie est encore reprise à la pièce suivante',
      () async {
    for (final (piece, suite, nom) in [
      (
        '9289d allée B Petit Dr Saint-Aubin Lucie',
        'Appeler Saint-Aubin.',
        'Saint-Aubin',
      ),
      ('12b rue des Lilas Dr Zorbel Lucie', 'Appeler Zorbel.', 'Zorbel'),
      ('12b rue des Lilas M. Zorbel', 'Appeler Zorbel.', 'Zorbel'),
      ('12b rue Lucien Morvaux', 'Appeler Morvaux.', 'Morvaux'),
      ('12b bd Le Goff Karim', 'Appeler Le Goff.', 'Goff'),
      (
        '2156c RUE de la clinique Pasteur Karim de ZELGOF',
        'Vu ZELGOF lundi.',
        'ZELGOF',
      ),
    ]) {
      final d = Dossier(regle: RegleNoms.inclusion);
      final un = await Ecluse.redact(piece, dossier: d);
      final deux = await Ecluse.redact(suite, dossier: d);
      expect(un.maskedText, isNot(contains(nom)), reason: un.maskedText);
      expect(deux.maskedText, isNot(contains(nom)), reason: deux.maskedText);
      expect(Ecluse.restore(un.maskedText, un.mapping), piece);
    }
  });

  test('ce qu’une « voie sans numéro » couvrait avant le numéro le reste',
      () async {
    final r =
        await Ecluse.redact('M R. Croix 1271a chemin Pasteur, 25000 Besançon');
    expect(r.maskedText, isNot(contains('Croix')), reason: r.maskedText);
  });

  test('un début de code postal n’est pas un nom de voie', () async {
    final r = await Ecluse.redact('9124b rue 25000 Besançon');
    expect(r.maskedText, isNot(contains('Besançon')), reason: r.maskedText);
  });

  test('un nom de rue « Saint Saint-X » n’empêche pas le dossier d’apprendre',
      () async {
    final dossier = Dossier();
    await Ecluse.redact('Mme Durand habite 12b rue Saint Saint-Aubin.',
        dossier: dossier);
    final suite =
        await Ecluse.redact('Saint-Aubin a mal dormi.', dossier: dossier);
    expect(suite.maskedText, isNot(contains('Aubin')));
    dossier.fermer();
  });
}
