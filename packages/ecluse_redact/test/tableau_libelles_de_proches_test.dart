import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1104 : quinze autres libellés de formulaire et colonnes de tableau qui
/// désignent une personne. Données synthétiques.
void main() {
  const noms = [
    'Quorvaux', 'Zelmande', 'Drutande', 'Penvoreau', 'Harzuzzi', //
    'Vauquiet', 'Mirvande', 'Olgriquet', 'Tasquoreau', 'Brammuzzi',
  ];
  const libelles = [
    'Représentant légal', 'Représentante légale', 'Tuteur légal', //
    'Contact', 'Personne contact', 'Contact d’urgence', 'Aidant', 'Aidante',
    'Aidant principal', 'Proche aidant', 'Assistant social',
    'ASSISTANTE SOCIALE', 'Médecin coordonnateur', 'Accompagnant',
    'Accompagnant(e)', 'Visiteur', 'Visiteuse', 'Interlocuteur',
    'Interlocutrice', 'Signataire', 'Rédacteur', 'Rédactrice',
  ];
  const reponses = [
    'Oui', 'Non', 'En vacances', 'Accueil', 'Service technique', 'Aucun', //
    'À définir', 'Famille', 'Secrétariat', 'Direction', 'Astreinte',
    'Standard', 'Infirmerie', 'Cadre de santé', 'Équipe de nuit',
    'Voir dossier', 'Mairie', 'Absent', 'Psychologue', 'Médecin de garde',
    'Pompiers', 'SAMU', 'Gendarmerie', 'Téléphone', 'Sur place',
    'Bureau des entrées', 'Transport sanitaire', 'Pharmacie', 'Bénévole',
    'Voisinage', 'Lingerie', 'Animation', 'Restauration', 'Intérim',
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
}
