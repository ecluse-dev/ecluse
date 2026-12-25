import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1113 : les libellés restants de la mesure de P2-1104 dont la valeur est
/// d'ordinaire une personne, en formulaire et en colonne. Données synthétiques.
void main() {
  const noms = [
    'Quorvaux', 'Zelmande', 'Drutande', 'Penvoreau', 'Harzuzzi', //
    'Vauquiet', 'Mirvande', 'Olgriquet', 'Tasquoreau', 'Brammuzzi',
  ];
  const libelles = [
    'Rédigé par', 'Signé par', 'Demandeur', 'Demandeuse', 'Responsable', //
    'RESPONSABLE LÉGAL', 'Responsable légale', 'Chauffeur', 'Chauffeuse',
    'Accompagnateur', 'Accompagnatrice', 'Médecin', 'Psychologue',
    'Kinésithérapeute', 'Kiné', 'Infirmier', 'Infirmière', 'Infirmier(e)',
    'Aide-soignant', 'Aide-soignante', 'Éducateur', 'Éducatrice',
    'Éducateur référent', 'Éducatrice référente', 'Famille', 'Proche',
    'Enfant', 'Fils', 'Fille', 'Frère', 'Sœur', 'Soeur', 'Époux', 'Épouse',
    'Titulaire', 'Coordinateur', 'Coordinatrice', 'Intervenant',
    'Intervenante', 'Mandant', 'Héritier', 'Héritière',
  ];
  const reponses = [
    'Oui', 'Non', 'Aucun', 'En vacances', 'En attente', 'Non renseigné', //
    'À définir', 'Voir dossier', 'Accueil', 'Secrétariat', 'Direction',
    'Service social', 'Équipe de nuit', 'Cadre de santé', 'Absent',
    'Présente', 'Prévenue', 'Informée', 'Décédé', 'Libérale', 'De garde',
    'Lui-même', 'Elle-même', 'Coordonnateur', 'Traitant', 'Ambulancier',
    'Suppléant', 'Aîné', 'Éloignée', 'Contactée', 'Occupé', 'Indisponible',
    'Neuroleptique', 'Antalgique', 'Intérimaire', 'Chef de service',
    'Favorable',
  ];

  Future<String> masque(String texte, {Dossier? dossier}) async {
    final r = await Ecluse.redact(texte, dossier: dossier);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText;
  }

  for (final libelle in libelles) {
    test('« $libelle » : aucun nom en clair', () async {
      for (final sep in [';', '\t', '|']) {
        for (final nom in noms) {
          for (final texte in [
            'Code postal${sep}25000\n$libelle$sep$nom\nStatut${sep}actif\n\n'
                'Vu $nom lundi.',
            'Nom$sep$libelle${sep}Ville\nMalvaux$sep$nom${sep}Dole\n\n'
                'Vu $nom lundi.',
          ]) {
            expect(await masque(texte), isNot(contains(nom)), reason: texte);
          }
        }
      }
    });

    test('« $libelle » : une réponse ordinaire ne change rien', () async {
      for (final reponse in reponses) {
        final suite = 'Point fait : $reponse. Suite à voir : $reponse.';
        for (final avant in [
          'Code postal;25000\n$libelle;$reponse\nStatut;actif',
          'Nom;$libelle;Statut\nMalvaux;$reponse;actif',
        ]) {
          final dossier = Dossier();
          final un = await masque(avant, dossier: dossier);
          expect(un, contains(reponse), reason: avant);
          expect(await masque(suite, dossier: dossier), suite, reason: avant);
        }
      }
    });
  }

  // Des mots de tous les jours sont aussi des patronymes : ils restent masqués.
  test('patronyme homonyme d’un mot courant : masqué', () async {
    for (final nom in [
      'Cousin', 'Voisin', 'Neveu', 'Parent', 'Cadet', 'Jumeau', 'Légal', //
      'Coupé', 'Héritier',
    ]) {
      for (final texte in [
        'Code postal;25000\nDemandeur;$nom\nStatut;actif',
        'Nom;Responsable;Ville\nMalvaux;$nom;Dole',
      ]) {
        expect(await masque(texte), isNot(contains(nom)), reason: texte);
      }
    }
  });

  // La liste propre aux libellés ajoutés ne retire rien aux libellés d'avant.
  test('un libellé d’avant garde sa lecture', () async {
    for (final mot in ['Favorable', 'Calme', 'Logistique']) {
      const texte = 'Code postal;25000\nContact;{}\nStatut;actif';
      expect(await masque(texte.replaceFirst('{}', mot)), isNot(contains(mot)));
    }
  });
}
