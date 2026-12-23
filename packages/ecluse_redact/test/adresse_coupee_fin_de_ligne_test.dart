import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-921 : adresse coupée par une fin de ligne (règle V1 + C1 de
/// `agent/specs/P2-880.md`). Adresses synthétiques.
void main() {
  Future<String> redige(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  Future<void> masque(String texte, String mot) async =>
      expect(await redige(texte), isNot(contains(mot)), reason: texte);

  test('voie coupée après le type de voie ou le mot de liaison', () async {
    await masque('Habite 12 rue\ndes Zanloquins 25000 Besançon.', 'Zanloquins');
    await masque('Habite 12 rue des\nZanloquins 25000 Besançon.', 'Zanloquins');
    await masque('Habite 3 bis, avenue de la\nZanloquine.', 'Zanloquine');
    await masque("Habite 8 chemin de\nl'Orbillet.", 'Orbillet');
    await masque('Habite 12 rue\r\ndes Zanloquins.', 'Zanloquins');
  });

  test('code postal coupé de la commune, voie numérotée sur la ligne',
      () async {
    await masque(
        'Habite 12 rue des Lilas 25000\nZanloquinville.', 'Zanloquinville');
    await masque(
        'Habite 12 rue des Lilas, 25000\nZanloquinville.', 'Zanloquinville');
  });

  test('sans voie numérotée, les lignes restent séparées', () async {
    for (final t in [
      'Code postal : 25000\nZanloquin à revoir.',
      'Référence du lot 25000\nLivraison prévue.',
      'Voir la rue\nbarrée depuis lundi.',
      'Il a suivi 3 cours\nPatient à revoir.',
      'Prévoir 2 passage\nMerci de confirmer.',
    ]) {
      final sortie = await redige(t);
      expect(sortie, contains('\n${t.split('\n')[1]}'), reason: t);
    }
  });
}
