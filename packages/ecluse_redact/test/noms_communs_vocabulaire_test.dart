import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/vocabulaire_courant.dart';
import 'package:test/test.dart';

/// P2-1404 : « Imprimante LEXMARK », un nom commun devant des capitales n'est
/// pas un prénom. Marques et personnes inventées.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  for (final mot in const ['Imprimante', 'Gélule', 'Transporteur', 'Routeur']) {
    final texte = 'Nous avons reçu $mot ZORVIAL ce matin.';
    test('reste lisible : $texte', () async {
      expect(await masque(texte), texte);
    });
  }

  test('la paire à prénom inconnu reste masquée', () async {
    expect(await masque('Merci de prévenir Ylonia LE GALL.'),
        'Merci de prévenir [NOM_1].');
    expect(
        await masque('Imprimante de Soanig DURAND.'), 'Imprimante de [NOM_1].');
  });

  test('les noms communs versés comptent au singulier et au pluriel', () {
    expect(vocabulaireCourant, containsAll(['gelule', 'gelules', 'routeur']));
  });

  test('un nom commun qui est aussi un nom de l’Insee n’est pas versé', () {
    expect(vocabulaireCourant, isNot(contains('marteau')));
  });
}
