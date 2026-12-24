import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-878 (spec `agent/specs/P2-847.md`, fiche B) : « ALLARD Solène », nom en
/// capitales suivi d'un prénom connu du seul fichier de l'INSEE, partait en
/// clair dès la première mention. Noms synthétiques.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  for (final paire in [
    'ALLARD Solène',
    'ALLARD Josiane',
    'ALLARD\u00A0Solène',
    'ALLARD-GUIMARD Solène',
    'D’ALEMBRAC Solène',
    'LE GUIMARD Solène',
    'DE LA VASSEUR Solène',
    'ÉPRÉVAL Faustine',
  ]) {
    test('masqué et restauré : $paire', () async {
      expect(await masque('Vu $paire ce matin.'), 'Vu [NOM_1] ce matin.');
    });
  }

  for (final phrase in [
    'La DRH Santé attend.',
    'Le CCAS Paris instruit.',
    'La CPAM France répond.',
    'ALLARD\nSolène',
    'Pour PASA Mél : à compléter',
  ]) {
    test('hors règle, laissé tel quel : ${phrase.replaceAll('\n', '⏎')}',
        () async {
      expect(await masque(phrase), phrase);
    });
  }

  // P2-1009 : le prénom écrit seul au milieu d'une phrase est masqué, même
  // quand le nom qui le précède reste en clair. « Nancy », commune et prénom,
  // en est le coût accepté (décision 270).
  for (final (phrase, masquee) in [
    ('Le CSE Nancy vote.', 'Le CSE [NOM_1] vote.'),
    ('Allard Solène est venue.', 'Allard [NOM_1] est venue.'),
    ('ALLARD, Solène', 'ALLARD, [NOM_1]'),
  ]) {
    test('prénom seul masqué : $phrase', () async {
      expect(await masque(phrase), masquee);
    });
  }

  for (final etiquette in ['PRÉNOM', 'PRENOM', 'PATIENT']) {
    test('étiquette lisible, prénom masqué : $etiquette', () async {
      expect(await masque('$etiquette Josiane'), '$etiquette [NOM_1]');
    });
  }

  // P2-939 : devant une étiquette de personne, le prénom ne part plus en clair.
  for (final phrase in ['NOM Solène', 'PATIENTE Solène', 'URGENT Solène']) {
    test('étiquette de personne lisible, prénom masqué : $phrase', () async {
      expect(await masque(phrase), '${phrase.split(' ').first} [NOM_1]');
    });
  }

  // La paire ajoutée ne doit jamais évincer une paire « Prénom Nom » déjà
  // masquée : la résolution des chevauchements n'en garderait qu'une.
  for (final texte in [
    'Vu ALLARD Solène Guimard.',
    'Vu GUIMARD Solène Dupré.',
    'Vu ALLARD Josiane Santé Vasseur.',
    'Vu Marie VASSEUR-PERROT Paris\tSanté.',
  ]) {
    test('aucun mot du nom en clair : $texte', () async {
      final sortie = await masque(texte);
      const mots = [
        'ALLARD',
        'GUIMARD',
        'Guimard',
        'Dupré',
        'Vasseur',
        'Paris'
      ];
      for (final mot in mots) {
        expect(sortie, isNot(contains(mot)));
      }
    });
  }

  // P2-929 : l'étiquette en capitales reste lisible, le prénom reste masqué.
  const etiquettes = [
    'ALLERGIES',
    'TRAITEMENT',
    'DIAGNOSTIC',
    'ORDONNANCE',
    'TRANSMISSIONS',
    'OBSERVATIONS',
    'CONCLUSION',
    'ADRESSE',
    'TÉLÉPHONE',
    'TELEPHONE',
    'PORTABLE',
    'FAX',
    'COURRIEL',
    'LIT',
    'POIDS',
    'SORTIE',
    'ADMISSION',
    'MUTUELLE',
    'PROFESSION',
    'RÉGIME',
    'CONSIGNES',
    'PSYCHOLOGUE',
    'SIGNATURE',
    'AIDANT',
    'BÉNÉFICIAIRE',
    'DEMANDEUR',
    'CURATRICE',
    'INTERVENANT',
    'SECRÉTAIRE',
    'DIRECTRICE',
    'ASSISTANTE',
    'CONJOINT',
    'AIDE',
    'SOIGNANTE',
    'ÉDUCATRICE',
    'DESTINATAIRE',
    'ACCUEIL',
    'ATELIER',
    'PLANNING',
    'PROTOCOLE',
  ];
  test('étiquette de formulaire lisible, prénom masqué', () async {
    for (final etiquette in etiquettes) {
      expect(await masque('$etiquette Josiane'), '$etiquette [NOM_1]',
          reason: etiquette);
    }
  });

  test('particule devant « PATIENT »', () async {
    expect(await masque('LE PATIENT Josiane'), 'LE PATIENT [NOM_1]');
    expect(await masque('DU PATIENT Solène ALLARD'), 'DU PATIENT [NOM_1]');
  });

  // Le sigle redevient lisible, le prénom qui le suit ne sort jamais.
  test('sigle : lisible, prénom toujours masqué', () async {
    for (final sigle in ['IFSI', 'PCPE', 'UHSA', 'CDAPH', 'PJJ', 'SPIP']) {
      expect(await masque('$sigle Josiane'), '$sigle [NOM_1]', reason: sigle);
    }
  });

  // Patronymes de l'INSEE : toujours masqués avec le prénom.
  test('un patronyme identique à un mot d\'étiquette reste masqué', () async {
    for (final nom in ['TEL', 'CHAMBRE', 'DOCTEUR', 'MÈRE', 'FILLE', 'SALLE']) {
      expect(await masque('Vu $nom Josiane.'), 'Vu [NOM_1].', reason: nom);
    }
  });

  // Sonde de #1444 : « SOEUR » est un patronyme de l'INSEE, ligature comprise.
  test('« SŒUR » reste masqué avec le prénom', () async {
    for (final nom in ['SŒUR', 'SOEUR', 'LE SŒUR']) {
      expect(await masque('Vu $nom Josiane.'), 'Vu [NOM_1].', reason: nom);
    }
  });

  // Seconde sonde de #1444 : « SERRES-COUSINE » est un patronyme de l'INSEE.
  test('« COUSINE » reste masqué avec le prénom', () async {
    for (final texte in ['SERRES COUSINE Josiane', 'Vu COUSINE Josiane.']) {
      expect(await masque(texte), isNot(contains('COUSINE')), reason: texte);
    }
  });
}
