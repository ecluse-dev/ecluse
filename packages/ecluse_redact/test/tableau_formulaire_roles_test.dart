import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1093 : dans un formulaire prouvé, la valeur d'un libellé de rôle
/// (« Tuteur », « Médecin traitant »…) désigne une personne. Données
/// synthétiques.
void main() {
  const noms = [
    'Quorvaux', 'Zelmande', 'Drutande', 'Penvoreau', 'Harzuzzi', //
    'Vauquiet', 'Mirvande', 'Olgriquet', 'Tasquoreau', 'Brammuzzi',
  ];
  const roles = [
    'Tuteur', 'Tutrice', 'Curateur', 'Curatrice', 'Mandataire', //
    'Mandataire judiciaire', 'Médecin traitant', 'MÉDECIN TRAITANT', //
    'Référent', 'Référente', 'Référent(e)', 'Infirmier référent',
    'Infirmière référente', 'Personne de confiance', 'Personne à prévenir',
    'Conjoint', 'Conjointe', 'Conjoint(e)', 'Père', 'Mère',
  ];

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText;
  }

  for (final role in roles) {
    test('« $role » : la valeur est masquée, le libellé reste', () async {
      for (final sep in [';', '\t', '|']) {
        for (final nom in noms) {
          final texte = 'Code postal${sep}25000\n$role$sep$nom\n'
              'Statut${sep}actif\n\nVu $nom lundi.';
          final sortie = await masque(texte);
          expect(sortie, isNot(contains(nom)), reason: texte);
          expect(sortie, contains('\n$role$sep'), reason: texte);
        }
      }
    });
  }

  test('titre devant le nom : « Dr » reste lisible et n\'est pas appris',
      () async {
    for (final titre in ['Dr', 'Docteur', 'Pr', 'Me', 'Maître', 'Mme', 'M.']) {
      for (final nom in noms) {
        final sortie =
            await masque('Code postal;25000\nMédecin traitant;$titre $nom\n\n'
                'Le $titre de garde. Vu $nom lundi.');
        expect(sortie, isNot(contains(nom)), reason: sortie);
        expect(sortie, contains('Le $titre de garde'), reason: sortie);
      }
    }
  });

  test('prénom inconnu puis nom en minuscules : rien en clair', () async {
    for (final nom in noms) {
      final sortie =
          await masque('Code postal;25000\nTuteur;Tymea ${nom.toLowerCase()}');
      expect(sortie, isNot(contains(nom.toLowerCase())), reason: sortie);
      expect(sortie, isNot(contains('Tymea')), reason: sortie);
    }
  });

  test('une locution n\'apprend aucun mot courant', () async {
    final sortie = await masque('Code postal;25000\nRéférent;à la maison\n\n'
        'Retour à la maison prévu.');
    expect(sortie, contains('Retour à la maison prévu.'), reason: sortie);
  });

  test('titre, prénom inconnu, nom en minuscules : rien en clair', () async {
    for (final titre in ['Docteur', 'Dr', 'Mme']) {
      for (final prenom in ['Tymea', 'Paul']) {
        final sortie =
            await masque('Code postal;25000\nTuteur;$titre $prenom quorvaux');
        expect(sortie, isNot(contains('quorvaux')), reason: sortie);
        expect(sortie, isNot(contains(prenom)), reason: sortie);
      }
    }
  });

  test('« Le Goff » : ses mots ne sont pas repris en particules', () async {
    final sortie = await masque('Code postal;25000\nTuteur;Le Goff\n\n'
        'Le dossier de la famille est prêt.');
    expect(sortie, isNot(contains('Goff')), reason: sortie);
    expect(sortie, contains('Le dossier de la famille est prêt.'),
        reason: sortie);
  });

  test('ponctuation, numéro et lien de parenté restent lisibles', () async {
    final sortie = await masque('Code postal;25000\n'
        'Personne à prévenir;Harzuzzi, sa fille (tél. 06 12 34 56 78)');
    expect(sortie, isNot(contains('Harzuzzi')), reason: sortie);
    expect(sortie, contains(', sa fille (tél. '), reason: sortie);
  });

  test('lettres hors du latin-1 : le nom entier est masqué', () async {
    for (final nom in ['Zełmande', 'Šorvaux', 'Harzuzž']) {
      final sortie = await masque('Code postal;25000\nTuteur;Docteur $nom');
      expect(sortie, endsWith('Tuteur;Docteur [NOM_1]'), reason: sortie);
    }
  });

  test('« à domicile » : le mot n\'est pas repris ailleurs', () async {
    final sortie = await masque('Code postal;25000\nRéférent;à domicile\n\n'
        'Retour à domicile prévu.');
    expect(sortie, contains('Retour à domicile prévu.'), reason: sortie);
  });

  test('une réponse qui n\'est pas un nom n\'apprend rien', () async {
    for (final reponse in [
      'Oui', 'Non', 'à définir', 'À nommer', 'Aucun', 'Inconnu', //
      'Décédé', 'Décédée', 'Néant', 'Sa fille', 'Son fils', 'En attente',
      'Non désigné', 'Pas de conjoint', 'Famille', 'Retraité', '?', '-',
    ]) {
      for (final role in ['Tuteur', 'Référent', 'Conjoint', 'Père']) {
        final texte = 'Code postal;25000\n$role;$reponse\nStatut;actif\n\n'
            'Oui, non, à définir : aucun inconnu décédé dans la famille. '
            'Sa fille et son fils, retraité, en attente.';
        final sortie = await masque(texte);
        expect(sortie, contains('$role;$reponse\n'), reason: sortie);
        expect(sortie, contains(texte.split('\n\n').last), reason: sortie);
      }
    }
  });

  // Contrôle du pilote (décision 297) : ces réponses étaient apprises, et le
  // mot disparaissait des pièces suivantes.
  test('métier, état ou locution : rien n\'est repris dans le dossier',
      () async {
    const suite = 'Le juge a appelé le cardiologue. Service social présent, '
        'elle refuse le rendez-vous. Cardiologue absent, médecin prévenu.';
    for (final reponse in [
      'désigné par le juge', 'cardiologue', 'Cardiologue', 'refuse', //
      'Refuse', 'Absent', 'présent au rendez-vous', 'très présent', 'le même',
      'Service social', 'pas de médecin', 'En vacances', 'Pas joignable',
      'Juge',
    ]) {
      final dossier = Dossier();
      await Ecluse.redact('Code postal;25000\nTuteur;$reponse',
          dossier: dossier);
      final r = await Ecluse.redact(suite, dossier: dossier);
      expect(r.maskedText, suite, reason: reponse);
    }
  });

  test('« Employeur » n\'est pas un libellé de personne', () async {
    final sortie = await masque('Code postal;25000\nEmployeur;Quorvaux');
    expect(sortie, contains('Employeur;Quorvaux'), reason: sortie);
  });

  test('sans ligne de preuve, rien ne change', () async {
    final sortie = await masque('Tuteur;Quorvaux\nStatut;actif');
    expect(sortie, contains('Tuteur;Quorvaux'), reason: sortie);
  });

  // Le dossier n'apprend pas tout nom lu dans un formulaire : limite connue,
  // égale sous « Nom ». La règle aligne le rôle sur « Nom », sans la lever.
  test('dossier : la seconde pièce est lue comme après « Nom »', () async {
    for (final nom in noms) {
      final sorties = <String>[];
      for (final libelle in ['Nom', 'Tuteur']) {
        final dossier = Dossier();
        await Ecluse.redact('Code postal;25000\n$libelle;$nom',
            dossier: dossier);
        final r = await Ecluse.redact('Vu $nom lundi.', dossier: dossier);
        sorties.add(r.maskedText.contains(nom) ? 'clair' : 'masqué');
      }
      expect(sorties[1], sorties[0], reason: nom);
    }
  });
}
