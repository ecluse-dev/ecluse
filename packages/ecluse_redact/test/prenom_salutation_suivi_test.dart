import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-946 : « bonjour julien pour info » laissait le prénom en clair (20 / 20
/// par forme), la règle de salutation exigeant une ponctuation derrière lui et
/// la règle « prénom + mot » refusant un mot outil.
void main() {
  const prenoms = [
    'julien', 'sophie', 'marc', 'nadia', 'thomas', //
    'lucie', 'paul', 'emma', 'karim', 'yanis',
  ];
  const fauxAmis = ['pierre', 'rose', 'claire', 'marine', 'victoire'];
  const formes = [
    ('bonjour ', ' pour info'),
    ('salut ', ' et merci'),
    ('hello ', ' je te rappelle'),
  ];

  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  for (final (avant, apres) in formes) {
    test('« $avant… $apres » : le prénom est masqué, la suite reste', () async {
      for (final prenom in [...prenoms, ...fauxAmis]) {
        expect(await masque('$avant$prenom$apres'), '$avant[NOM_1]$apres');
      }
    });
  }

  test('« merci », « cher » + prénom ordinaire + mot outil : masqué', () async {
    expect(await masque('merci julien pour ton retour'),
        'merci [NOM_1] pour ton retour');
    expect(await masque('cher marc je reviens vers vous'),
        'cher [NOM_1] je reviens vers vous');
  });

  test('« merci », « cher » + mot courant + mot outil : inchangé', () async {
    for (final texte in [
      'merci rose et vert sont les couleurs',
      'merci pierre par pierre on avance',
      'merci marine est le service',
      'merci victoire et défaite se valent',
      'le loyer est cher et le budget serré',
    ]) {
      expect(await masque(texte), texte);
    }
  });

  test('salutation sans prénom : inchangée', () async {
    for (final texte in [
      'bonjour à tous et merci',
      'merci pour ton retour',
      'hello team pour info',
    ]) {
      expect(await masque(texte), texte);
    }
  });
}
