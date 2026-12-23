import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Un tableau de personnes ne dit pas toujours « Nom » (P2-919) : « Patient »,
/// « Résident », « Agent », « Salarié », « Nom usuel », « Bénéficiaire ».
/// Sous ces en-têtes, un patronyme seul restait en clair (79 à 88 / 100,
/// P2-873). Les noms de ce fichier sont inventés.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText;
  }

  const entetes = [
    'Patient',
    'Patiente',
    'Patient(e)',
    'PATIENT',
    'Résident',
    'Résidente',
    'Agent',
    'Salarié',
    'Salarié(e)',
    'Nom usuel',
    'Bénéficiaire',
  ];
  for (final entete in entetes) {
    for (final sep in [';', '\t', ',', '|']) {
      test('$entete, séparateur ${sep.codeUnitAt(0)}', () async {
        final sortie = await masque(
            '$entete${sep}Chambre\nQuorvaux${sep}12\n\nVu Quorvaux hier.');
        expect(sortie, isNot(contains('Quorvaux')), reason: sortie);
      });
    }
  }

  test('nom en capitales, apostrophe et espace insécable', () async {
    for (final nom in ['MALDRIN', 'd’Aubrelle', 'Le\u00A0Quornec']) {
      final sortie = await masque('Patient;Chambre\n$nom;12');
      expect(sortie, isNot(contains(nom)), reason: sortie);
    }
  });

  test('un nom sous « Patient » et un autre sous « Nom » sont lus', () async {
    final sortie =
        await masque('Nom;Agent\nQuorvaux;Maldrin\n\nVu Maldrin et Quorvaux.');
    expect(sortie, isNot(contains('Quorvaux')), reason: sortie);
    expect(sortie, isNot(contains('Maldrin')), reason: sortie);
  });

  test('un nom suivi d\'une précision reste masqué', () async {
    for (final suite in ['(né en 1950)', '- sortant', 'ch. 12', 'suivi 2']) {
      final sortie = await masque('Patient;Chambre\nQuorvaux $suite;12');
      expect(sortie, isNot(contains('Quorvaux')), reason: sortie);
    }
    final capitales = await masque('Patient;Chambre\nQUORVAUX sortant;12');
    expect(capitales, isNot(contains('QUORVAUX')), reason: capitales);
  });

  // Ce qu'une colonne de ce nom contient sans désigner une personne.
  const temoins = [
    '1037',
    'Patient 3',
    'Agent 12',
    'Oui',
    'NON',
    'Oui / Non',
    'Eau de javel',
    'Hypochlorite de sodium',
    'En attente',
  ];
  for (final valeur in temoins) {
    test('cellule qui n\'est pas une personne : $valeur', () async {
      final texte = 'Patient;Chambre\n$valeur;x\n\n'
          'Le patient est calme. Réponse : $valeur.';
      expect(await masque(texte), texte);
    });
  }

  test('en-tête répété au milieu du tableau : « patient » reste lisible',
      () async {
    final sortie =
        await masque('Patient;Chambre\nQuorvaux;12\nPatient;Chambre\n'
            'Maldrin;14\n\nLe patient dort.');
    expect(sortie, contains('Le patient dort'), reason: sortie);
    expect(sortie, isNot(contains('Maldrin')), reason: sortie);
  });

  test('une phrase qui commence par « Patient, » n\'est pas un tableau',
      () async {
    const texte = 'Patient, calme ce matin, sans plainte\n'
        'Traitement, inchangé, poursuivi\n'
        'Rien à signaler, à revoir.';
    expect(await masque(texte), texte);
  });

  test('une phrase à points-virgules non plus', () async {
    const texte = 'Patient ; suivi en cours ; à revoir\n'
        'Traitement ; inchangé ; poursuivi\n'
        'Rien à signaler.';
    expect(await masque(texte), texte);
  });

  test('tableau de personnes ambigu : refusé avec un motif', () async {
    await expectLater(
      Ecluse.redact('Patient;Chambre\nQuorvaux;12\nMaldrin;14;bis'),
      throwsA(isA<TableauAmbiguException>()),
    );
  });
}
