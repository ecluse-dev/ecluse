import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/vocabulaire_ambigu.dart';
import 'package:ecluse_redact/src/heuristics/vocabulaire_courant.dart';
import 'package:test/test.dart';

/// P2-1344 : un prénom absent des listes devant un NOM en capitales. Personnes
/// inventées.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  group('la paire est masquée', () {
    const cas = {
      'Il dit que Soanig DURAND était là.': 'Il dit que [NOM_1] était là.',
      'Merci de prévenir Ylonia LE GALL.': 'Merci de prévenir [NOM_1].',
      'Voici Kaliko MARTIN.': 'Voici [NOM_1].',
      'Selon Wenzel DUBOIS, tout va bien.': 'Selon [NOM_1], tout va bien.',
    };
    cas.forEach((texte, attendu) {
      test(texte, () async => expect(await masque(texte), attendu));
    });

    test('positions et confiance', () async {
      const texte = 'Hier, Soanig DURAND a appelé.';
      final nom = (await Ecluse.redact(texte)).entities.single;
      expect((nom.start, nom.end), (6, 19));
      expect(nom.confidence, 0.5);
    });
  });

  group('rien de plus n\'est masqué', () {
    const cas = [
      'Unité TILLEUL fermée.', // mot de lieu
      'Bilan SANTÉ demain.', // mot ordinaire aussi nom
      'Nous avons reçu Réf SIRIUS.', // trois lettres
      'La demande concerne Logement SOCIAL.', // deux mots ordinaires
    ];
    for (final texte in cas) {
      test(texte, () async => expect(await masque(texte), texte));
    }
  });

  test('derrière une initiale, le nom déjà lu n\'est pas découpé', () async {
    final sortie = await masque('Pierre L. Petit ALLARD Rose\tpour.');
    expect(sortie, isNot(contains('. [')));
    expect(sortie, isNot(contains('Petit')));
  });

  test('un logiciel inconnu pris à tort n\'est pas appris au dossier',
      () async {
    final dossier = Dossier();
    await Ecluse.redact('Orbis PHOENIX est en panne.', dossier: dossier);
    final suite =
        await Ecluse.redact('Le PHOENIX redémarre.', dossier: dossier);
    expect(suite.maskedText, 'Le PHOENIX redémarre.');
  });

  test('les deux listes générées sont disjointes', () {
    expect(motsOrdinairesAussiNoms.intersection(vocabulaireCourant), isEmpty);
    expect(motsOrdinairesAussiNoms, contains('bilan'));
  });
}
