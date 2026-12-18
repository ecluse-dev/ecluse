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
}
