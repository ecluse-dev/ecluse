import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1710 : les autres lignes d'un planning « S49 Nom » (spec P2-1675).
/// Personnes inventées.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  String planning(List<String> mots, {String saut = '\n'}) => [
        'Astreintes décembre',
        for (var i = 0; i < mots.length; i++) 'S${49 + i} ${mots[i]}',
      ].join(saut);

  for (final saut in ['\n', '\r\n']) {
    test('une ligne masquée entraîne les autres (saut ${saut.length})',
        () async {
      final sortie = await masque(
          planning(['Quorvaux', 'Julie', 'Zelgof', 'Brelan'], saut: saut));
      for (final nom in ['Quorvaux', 'Julie', 'Zelgof', 'Brelan']) {
        expect(sortie, isNot(contains(nom)));
      }
      expect(sortie, contains('S49 '));
      expect(sortie.split(saut), hasLength(5));
    });
  }

  test('aucune ligne reconnue : le planning reste tel quel', () async {
    final texte = planning(['Quorvaux', 'Zelgof']);
    expect(await masque(texte), texte);
  });

  test('rubriques et repos restent lisibles', () async {
    final sortie =
        await masque(planning(['Julie', 'Repos', 'Libre', 'Inventaire']));
    expect(sortie, contains('S50 Repos'));
    expect(sortie, contains('S51 Libre'));
    expect(sortie, contains('S52 Inventaire'));
  });

  test('un bloc séparé par une ligne vide ne compte pas', () async {
    final sortie =
        await masque('S49 Julie\nS50 Karim\n\nS51 Zelgof\nS52 Quorvaux');
    expect(sortie, contains('S51 Zelgof\nS52 Quorvaux'));
  });

  test('la ligne ajoutée n’est pas apprise par le dossier', () async {
    final dossier = Dossier();
    addTearDown(dossier.fermer);
    final un =
        await Ecluse.redact(planning(['Julie', 'Zelgof']), dossier: dossier);
    expect(un.maskedText, isNot(contains('Zelgof')));
    const suite = 'Le dossier Zelgof est prêt.';
    expect((await Ecluse.redact(suite, dossier: dossier)).maskedText,
        (await Ecluse.redact(suite)).maskedText);
  });
}
