import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-752 : « Prof. » et « Prof » devant un nom capitalisé laissaient le nom
/// en clair, alors que « Dr », « Pr », « Mgr », « Me » et « Professeur » le
/// masquaient (constat de la mesure P2-746). Les noms sont inventés.
void main() {
  const masques = <String, String>{
    'Le Prof. Quenelle passe.': 'Quenelle',
    'le prof Quenelle passe': 'Quenelle',
    'Prof Quenelle passe': 'Quenelle',
    'Prof. Zorglub Quenelle vient.': 'Quenelle',
    'Prof. Zorglub Quenelle vient demain.': 'Zorglub',
    'LE PROF. QUENELLE PASSE': 'QUENELLE',
    'Rdv avec le prof. Quenelle mardi.': 'Quenelle',
    'Voir Prof Quenelle, service de cardiologie.': 'Quenelle',
  };
  masques.forEach((texte, valeur) {
    test('masqué : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(valeur)), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  });

  // Sur-masquage de « prof » nom commun : mesuré dans la PR, ces formes
  // restent intactes.
  const intacts = [
    'Le prof est malade.',
    'Mon prof de maths est absent.',
    'Les profs arrivent demain.',
    'Le Prof. est absent.',
  ];
  for (final texte in intacts) {
    test('aucun nom : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, texte, reason: r.maskedText);
    });
  }

  // Reprise (décision 185, verdict bloquant de la sonde) : ce que `main`
  // masquait doit rester masqué. Liste de couples texte → valeurs qui ne
  // doivent plus apparaître en clair.
  const repris = <String, List<String>>{
    'Prof. Dr. Zorglub Quenelle': ['Quenelle', 'Zorglub'],
    'Adressé par le Prof. Dr. Quenelle, cardiologue.': ['Quenelle'],
    'Prof. Mme. Quenelle': ['Quenelle'],
    'Prof. Pr. Le Gall': ['Gall'],
    'Profession : Prof\nDr. Quenelle, médecin traitant': ['Quenelle'],
    'Profession prof\nDr. Quenelle, médecin traitant': ['Quenelle'],
    'Nom : Quenelle Prof\nPrénom : Zorglub': ['Quenelle', 'Zorglub'],
    'Nom : QUENELLE Prof.\nPrénom : Sophie': ['QUENELLE', 'Sophie'],
    'Vus : Prof Zorglub Quenelle Mme Tarte ce matin.': ['Quenelle', 'Tarte'],
    'Vus : Prof Zorglub Quenelle Dr Tarte ce matin.': ['Quenelle', 'Tarte'],
    'Vus : Prof Quenelle Zorglub Monsieur Tarte ce matin.': [
      'Quenelle',
      'Tarte'
    ],
    'Vus : Prof Quenelle Dr. Tarte ce matin.': ['Quenelle', 'Tarte'],
    'Vus : Prof Quenelle\tDr. Tarte ce matin.': ['Quenelle', 'Tarte'],
  };
  repris.forEach((texte, valeurs) {
    test('repris, rien en clair : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      for (final v in valeurs) {
        expect(r.maskedText, isNot(contains(v)), reason: r.maskedText);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  });

  // Faux positifs de la sonde : « prof » en fin de ligne ne prend pas la ligne
  // suivante pour un nom.
  const intactsLigne = [
    'Elle est prof\nAucun traitement en cours.',
    'Le métier est prof\nSituation familiale : célibataire',
  ];
  for (final texte in intactsLigne) {
    test('fin de ligne intacte : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, texte, reason: r.maskedText);
    });
  }
}
