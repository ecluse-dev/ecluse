import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1119 : « Tuteur : Quorvaux » sous une ligne « Nom : Allard » restait en
/// clair, faute de civilité et de prénom. Données synthétiques.
void main() {
  const noms = [
    'Quorvaux', 'Zelmande', 'Drutande', 'Penvoreau', 'Harzuzzi', //
    'Vauquiet', 'Mirvande', 'Olgriquet', 'Tasquoreau', 'Brammuzzi',
  ];
  const libelles = [
    'Tuteur', 'Tutrice', 'Curateur', 'Curatrice', 'Mandataire', //
    'Médecin traitant', 'Référent(e)', 'Personne de confiance',
    'Personne à prévenir', 'Conjoint', 'Père', 'Mère', 'Représentant légal',
    'Contact', 'Aidant principal', 'Assistante sociale', 'Responsable',
    'Famille', 'Médecin', 'TUTEUR',
  ];

  Future<String> masque(String texte, {Dossier? dossier}) async {
    final r = await Ecluse.redact(texte, dossier: dossier);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText;
  }

  test('200 formulaires : aucun nom en clair, libellés lisibles', () async {
    var clairs = 0;
    var i = 0;
    for (final libelle in libelles) {
      for (final nom in noms) {
        final deux = const [' : ', ': ', '\u00A0: ', '\u202F:\u00A0'][i % 4];
        final puce = const ['', '- ', ''][i % 3];
        final entre = i % 5 == 0 ? '\n\n' : '\n';
        i++;
        final texte = '${puce}Nom${deux}Allard$entre$puce$libelle$deux$nom';
        final sortie = await masque(texte);
        if (sortie.contains(nom)) clairs++;
        expect(sortie, contains('$libelle$deux'), reason: texte);
      }
    }
    expect(clairs, 0);
  });

  test('ligne « Nom » après, titre, remarque, pièce suivante', () async {
    for (final nom in noms) {
      for (final texte in [
        'Tuteur : $nom\nNom : Allard',
        'Nom : Allard\nTuteur : $nom (frère)\nVille : Besançon',
        'Nom : Allard\n**Tuteur :** $nom',
        'Nom et prénom : Allard Paul\nContact : $nom, sa fille, très '
            'disponible en semaine et le week-end après dix-huit heures',
      ]) {
        expect(await masque(texte), isNot(contains(nom)), reason: texte);
      }
      final dossier = Dossier();
      await masque('Nom : Allard\nTuteur : $nom', dossier: dossier);
      expect(await masque('Vu $nom lundi.', dossier: dossier),
          isNot(contains(nom)));
    }
  });

  test('une réponse ordinaire ne change rien, pièce suivante comprise',
      () async {
    const reponses = [
      'Oui', 'Non', 'à définir', 'À nommer', 'Aucun', 'Inconnu', 'Décédé', //
      'Néant', 'Sa fille', 'Son fils', 'En attente', 'Non désigné', 'Famille',
      'Retraité', 'désigné par le juge', 'cardiologue', 'Cardiologue',
      'refuse', 'Absent', 'présent au rendez-vous', 'Service social',
      'En vacances', 'Pas joignable', 'Juge', 'Accueil', 'Service technique',
      'Secrétariat', 'Direction', 'Astreinte', 'Équipe de nuit', 'Mairie',
      'Voir dossier', 'Psychologue', 'Médecin de garde', 'SAMU', 'Sur place',
    ];
    for (final reponse in reponses) {
      for (final libelle in ['Tuteur', 'Référent', 'Contact', 'Famille']) {
        final dossier = Dossier();
        final un = await masque('Nom : Allard\n$libelle : $reponse',
            dossier: dossier);
        expect(un, contains('$libelle : $reponse'), reason: un);
        final suite = 'Point fait : $reponse. Suite à voir : $reponse.';
        expect(await masque(suite, dossier: dossier), suite, reason: un);
      }
    }
  });

  test('hors d\'un formulaire, rien ne change', () async {
    for (final texte in [
      'Tuteur : Quorvaux',
      'Nom : Allard\nRéunion tenue ce matin.\nTuteur : Quorvaux',
      'Code postal : voir plus loin\nTuteur : Quorvaux',
    ]) {
      expect(await masque(texte), contains('Tuteur : Quorvaux'),
          reason: texte);
    }
  });
}
