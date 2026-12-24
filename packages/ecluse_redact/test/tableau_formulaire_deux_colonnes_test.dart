import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1065, seconde règle : un formulaire à deux colonnes (libellé à gauche,
/// valeur à droite) n'est pas un tableau. Données synthétiques.
void main() {
  const noms = [
    'Quorvaux', 'Zelmande', 'Drutande', 'Penvoreau', 'Harzuzzi', //
    'Vauquiet', 'Mirvande', 'Olgriquet', 'Tasquoreau', 'Brammuzzi',
  ];
  const libelles = [
    'Nom', 'Nom client', 'Nom du client', 'Nom_Adhérent', 'Patient', 'Agent', //
    'Résident', 'Bénéficiaire',
  ];

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText;
  }

  for (final libelle in libelles) {
    test('« $libelle » : valeur masquée, libellés lisibles', () async {
      for (final sep in [';', '\t', '|']) {
        for (final nom in noms) {
          final texte = '$libelle$sep$nom\nVille${sep}Besançon\n'
              'Statut${sep}actif\n\nVu $nom lundi.';
          final sortie = await masque(texte);
          expect(sortie, isNot(contains(nom)), reason: texte);
          expect(sortie, contains('$libelle$sep'), reason: texte);
          expect(sortie, contains('\nVille$sep'), reason: texte);
          expect(sortie, contains('\nStatut$sep'), reason: texte);
        }
      }
    });
  }

  test('une réponse d\'attente n\'apprend aucun nom', () async {
    for (final reponse in ['En attente', 'Non renseigné', 'À préciser']) {
      final sortie = await masque('Nom client;$reponse\nVille;Besançon\n\n'
          'Dossier en attente, non renseigné, à préciser.');
      expect(sortie, contains(';$reponse\nVille;'), reason: sortie);
      expect(sortie, contains('en attente, non renseigné, à préciser'),
          reason: sortie);
    }
  });

  test('un vrai tableau à deux colonnes reste lu comme un tableau', () async {
    for (final entete in ['Nom;Ville', 'Nom client;Prénom', 'Nom;Valeur']) {
      final sortie =
          await masque('$entete\n${noms[0]};Lieu\nVille;Lieu\n${noms[1]};x');
      expect(sortie, isNot(contains(noms[0])), reason: sortie);
      expect(sortie, isNot(contains(noms[1])), reason: sortie);
    }
    // Un patronyme à gauche, même seul sous l'en-tête : pas un formulaire.
    final sortie = await masque('Nom client;Quorvaux\n${noms[1]};Lieu');
    expect(sortie, isNot(contains(noms[1])), reason: sortie);
  });
}
