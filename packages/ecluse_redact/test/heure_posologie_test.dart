import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1413 : « toutes les 4 à 6 heures » reste lisible avec l'option
/// « heures » ; un numéro nu devant « à 14 heures » ne démasque rien.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte, etendu: const {FamilleEtendue.heures}))
          .maskedText;

  for (final texte in const [
    'Un comprimé toutes les 4 à 6 heures.',
    'Surveiller toutes les 8 à 12 h.',
    'Toutes les 2 à 3 heures, proposer à boire.',
  ]) {
    test('reste lisible : $texte', () async {
      expect(await masque(texte), texte);
    });
  }

  const masques = {
    'RDV le 12 à 14 heures.': 'RDV le 12 à [HEURE_1].',
    'Chambre 4 à 8 heures.': 'Chambre 4 à [HEURE_1].',
    'Rappeler au 06 39 98 00 12 à 14 heures.':
        'Rappeler au [TELEPHONE_1] à [HEURE_1].',
    'Kiné chaque 8 à 9 h.': 'Kiné chaque 8 à [HEURE_1].',
    'Toutes les 14 à 16 h : visite.': 'Toutes les 14 à [HEURE_1] : visite.',
    'Passage de 14 à 16 heures.': 'Passage de [HEURE_1].',
    'Toutes les 4 à 6 heures 30.': 'Toutes les 4 à [HEURE_1].',
  };
  masques.forEach((texte, attendu) {
    test('masqué : $texte', () async {
      expect(await masque(texte), attendu);
    });
  });

  test('positions : l\'heure qui suit la posologie reste lue', () async {
    const texte = 'Toutes les 4 à 6 heures, puis à 14 heures.';
    final r = await Ecluse.redact(texte, etendu: const {FamilleEtendue.heures});
    final e = r.entities.single;
    expect(texte.substring(e.start, e.end), '14 heures');
  });
}
