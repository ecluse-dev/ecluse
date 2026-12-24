import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1093, seconde règle : dans un tableau qui a une colonne de noms, une
/// colonne de rôle (« Tuteur », « Médecin traitant »…) désigne aussi des
/// personnes. Données synthétiques.
void main() {
  const noms = [
    'Quorvaux', 'Zelmande', 'Drutande', 'Penvoreau', 'Harzuzzi', //
    'Vauquiet', 'Mirvande', 'Olgriquet', 'Tasquoreau', 'Brammuzzi',
  ];
  const roles = [
    'Tuteur', 'Curatrice', 'Mandataire judiciaire', 'Médecin traitant', //
    'Référent', 'Infirmière référente', 'Personne de confiance',
    'Personne à prévenir', 'Conjoint', 'Père', 'Mère',
  ];

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(
      Ecluse.restore(r.maskedText, r.mapping),
      texte,
      reason: 'restauration inexacte',
    );
    return r.maskedText;
  }

  for (final role in roles) {
    test('« $role » en colonne : les noms sont masqués', () async {
      for (final sep in [';', '\t', '|']) {
        for (final nom in noms) {
          final texte = 'Nom$sep$role${sep}Ville\n'
              'Malvaux$sep$nom${sep}Dole\nAllard${sep}Dr $nom${sep}Vesoul\n\n'
              'Vu $nom lundi.';
          final sortie = await masque(texte);
          expect(sortie, isNot(contains(nom)), reason: texte);
          // « Ville » n'est pas vérifié : derrière « Père », une civilité, il
          // est masqué sur `main` comme ici.
          expect(sortie, startsWith('Nom$sep$role$sep'), reason: texte);
        }
      }
    });
  }

  test('une réponse qui n\'est pas un nom n\'apprend rien', () async {
    for (final reponse in ['Oui', 'Non', 'à définir', 'Aucun', 'En attente']) {
      const suite = 'Oui, non, à définir, aucun, en attente.';
      final sortie = await masque(
        'Nom;Référent;Ville\n'
        'Malvaux;$reponse;Dole\n\n$suite',
      );
      expect(sortie, contains(';$reponse;'), reason: sortie);
      expect(sortie, endsWith(suite), reason: sortie);
    }
  });

  test('sans colonne de noms, rien ne change', () async {
    final sortie = await masque('Tuteur;Ville\nQuorvaux;Dole');
    expect(sortie, contains('Quorvaux'), reason: sortie);
  });

  test('un tableau irrégulier n\'ajoute aucun refus', () async {
    await masque('Référent ; point du jour\nMalvaux;a;b\nAllard;c');
  });
}
