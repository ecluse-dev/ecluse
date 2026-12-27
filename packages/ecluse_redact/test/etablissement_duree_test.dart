import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1412 : « à l’ESAT trois semaines » est une durée, pas un nom
/// d'établissement. Personnes et lieux inventés.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  for (final texte in const [
    'Il reste à l’ESAT trois semaines.',
    'Il reste à l’EHPAD deux mois.',
    'Il reste à la clinique 4 jours.',
    'Il reste au centre hospitalier un an.',
  ]) {
    test('reste lisible : $texte', () async {
      expect(await masque(texte), texte);
    });
  }

  const masques = {
    'La Résidence Les Trois Semaines ouvre.': 'La [ETABLISSEMENT_1] ouvre.',
    'Il va à l’ESAT Les Trois Semaines.': 'Il va à l’[ETABLISSEMENT_1].',
    'Il va à l’ESAT Trois Semaines.': 'Il va à l’[ETABLISSEMENT_1].',
    // Le nom lu avec la durée reste couvert.
    'il reste à l’ehpad trois semaines saint-vauzor.':
        'il reste à l’[ETABLISSEMENT_1].',
  };
  masques.forEach((texte, attendu) {
    test('masqué : $texte', () async {
      expect(await masque(texte), attendu);
    });
  });

  test('positions : le nom qui suit la durée reste masqué', () async {
    const texte = 'Il reste à l’ESAT trois semaines chez Soanig DURAND.';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, 'Il reste à l’ESAT trois semaines chez [NOM_1].');
    final nom = r.entities.single;
    expect(texte.substring(nom.start, nom.end), 'Soanig DURAND');
  });
}
