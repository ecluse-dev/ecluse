import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1779 : signature en minuscules sous « merci », dans un message qu'une
/// ligne « Objet : » fait lire en casse ordinaire. Noms inventés.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  test('le nom signé sous « merci » est masqué', () async {
    for (final merci in ['merci', 'Merci', 'merci,']) {
      for (final apres in ['', '\natelier, équipe de nuit']) {
        final r = await masque(
            'Objet : acompte\n\nje confirme\n$merci\njimmy quorliux$apres');
        expect(r, isNot(contains('quorliux')), reason: '$merci$apres');
        expect(r, isNot(contains('jimmy')), reason: '$merci$apres');
      }
    }
  });

  test('ce qui suit « merci » sans nommer personne reste lisible', () async {
    for (final suite in [
      'service technique', 'bonne journée', 'de votre retour', //
      'équipe de nuit', 'bien cordialement', 'à tous', 'bon courage',
      'd avance', 'aides soignantes', 'doliprane donné', 'pansement refait',
    ]) {
      final t = 'Objet : note\n\nje confirme\nmerci\n$suite';
      expect(await masque(t), t);
    }
  });

  test('deux lignes derrière les deux mots : ce n’est pas une signature',
      () async {
    const t = 'Objet : note\n\nmerci\njimmy quorliux\nà demain\npour la suite';
    expect(await masque(t), t);
  });
}
