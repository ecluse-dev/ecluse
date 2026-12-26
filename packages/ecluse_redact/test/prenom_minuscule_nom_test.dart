import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1182 : prénom en minuscules devant un nom à capitale. Tous les noms sont
/// inventés.
void main() {
  Future<String> rendu(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  test('« prénom Nom » est masqué en entier', () async {
    expect(await rendu('La toilette de josette Brelard est faite.'),
        'La toilette de [NOM_1] est faite.');
    expect(await rendu("J'ai appelé sylvie Corozec ce matin."),
        "J'ai appelé [NOM_1] ce matin.");
  });

  test('patronyme en capitales et prénom composé', () async {
    expect(await rendu('Visite pour marie-josé BRELARD à 14 h.'),
        'Visite pour [NOM_1] à 14 h.');
  });

  test('les positions désignent le prénom et le nom', () async {
    const texte = 'Repas de bernard Quorinier servi.';
    final e = (await Ecluse.redact(texte))
        .entities
        .singleWhere((e) => e.type.name == 'nom');
    expect(texte.substring(e.start, e.end), 'bernard Quorinier');
  });

  test('un mot courant homonyme d\'un prénom reste lisible', () async {
    for (final texte in const [
      'Commande prévue : des iris Sibirica.',
      'Réunion fixée en mai Pontarlier.',
      'Il reste une opale Australienne à vérifier.',
    ]) {
      expect(await rendu(texte), texte, reason: texte);
    }
  });

  test('le nom ne se lit pas à la ligne suivante', () async {
    const texte = 'On revoit sylvie\nDemain il sort.';
    expect(await rendu(texte), texte);
  });

  test('le patronyme lu ainsi n\'est pas appris par le dossier', () async {
    final dossier = Dossier();
    await Ecluse.redact('Merci sylvie Doliprane donné.', dossier: dossier);
    final suite = await Ecluse.redact('Doliprane à 8 h.', dossier: dossier);
    expect(suite.maskedText, 'Doliprane à 8 h.');
  });

  test('un mot qui rouvre la phrase sans point n\'est pas un nom', () async {
    for (final texte in const [
      'Fait par sylvie Toilette complète.',
      'Vu sylvie Elle va bien.',
      'Repas pris par sylvie Puis sieste.',
    ]) {
      expect(await rendu(texte), texte, reason: texte);
    }
  });
}
