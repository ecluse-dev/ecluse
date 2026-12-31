import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1709 : dans une énumération, les voisins de deux noms déjà masqués le sont
/// aussi (spec P2-1674). Personnes inventées.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  test('deux prénoms masqués : le patronyme voisin l’est aussi', () async {
    final sortie = await masque('Voir le point avec Julie, Karim et Loiseau.');
    expect(sortie, isNot(contains('Loiseau')));
    expect(sortie, startsWith('Voir le point avec '));
    expect(sortie, endsWith('.'));
  });

  test('« Nom, Prénom » lu d’un bloc compte pour deux éléments', () async {
    final sortie = await masque(
        'Absents à la réunion : Quenardel, Szymczak, Tanguy, Rivière.');
    expect(sortie, isNot(contains('Quenardel')));
    expect(sortie, isNot(contains('Rivière')));
    expect(sortie, startsWith('Absents à la réunion : '));
  });

  test('un seul nom dans la liste : les choses restent lisibles', () async {
    final sortie = await masque('Prévoir Julie, Gants et Compresses.');
    expect(sortie, contains('Gants et Compresses.'));
  });

  test('une formule de tête reste lisible', () async {
    for (final formule in ['Merci', 'Bonjour']) {
      final sortie = await masque('$formule, Julie, Karim et Loiseau.');
      expect(sortie, startsWith('$formule, '));
      expect(sortie, isNot(contains('Loiseau')));
    }
  });

  test('le voisin ajouté n’est pas appris par le dossier', () async {
    final dossier = Dossier();
    addTearDown(dossier.fermer);
    final un =
        await Ecluse.redact('Voir Julie, Karim et Loiseau.', dossier: dossier);
    expect(un.maskedText, isNot(contains('Loiseau')));
    final deux =
        await Ecluse.redact('Le dossier Loiseau est prêt.', dossier: dossier);
    final seul = await Ecluse.redact('Le dossier Loiseau est prêt.');
    expect(deux.maskedText, seul.maskedText);
  });
}
