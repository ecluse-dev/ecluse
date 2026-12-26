import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1163 : « réside à Nancy. » et « 12 boulevard Pasteur » ne sont pas des
/// personnes. Phrases fabriquées.
void main() {
  Future<List<String>> noms(String texte) async => [
        for (final e in (await Ecluse.redact(texte)).entities)
          if (e.type.name == 'nom') e.value,
      ];

  test('commune après un verbe de résidence, puis ponctuation ou date',
      () async {
    for (final texte in const [
      'Il réside à Nancy.',
      'Elle habite à Nancy depuis 2019.',
      'Elle est née à Nancy le 3 mai.',
      'Elle vit à Nancy, seule.',
    ]) {
      expect(await noms(texte), isEmpty, reason: texte);
    }
  });

  test('voie numérotée : le nom de la voie n\'est pas une personne', () async {
    for (final texte in const [
      'Livrer au 12 boulevard Pasteur.',
      'Au 3 bis rue Yaroslav.',
    ]) {
      expect(await noms(texte), isEmpty, reason: texte);
    }
  });

  test('tout le reste demeure un nom (cas de la sonde de #1742)', () async {
    for (final (texte, nom) in const [
      ('Il habite à Nancy chez sa fille.', 'Nancy'),
      ('J\'ai parlé à Nancy.', 'Nancy'),
      ('Elle vit à Lucy sa montre et la lui rendit.', 'Lucy'),
      ('Visite faite, infirmière à Lucy de la noter.', 'Lucy'),
      ('Trouvé errant en pleine rue Yaroslav est ramené.', 'Yaroslav'),
      ('Mme Orvel vit sur place Yaroslav aussi.', 'Yaroslav'),
    ]) {
      expect(await noms(texte), contains(nom), reason: texte);
    }
  });
}
