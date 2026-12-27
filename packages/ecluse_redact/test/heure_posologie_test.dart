// P2-1384 (garde G2 de P2-1355) : un intervalle de prise (« toutes les 4 à 6
// heures ») reste lisible avec le masquage étendu des heures. Phrases inventées.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<String> _masque(String t) async =>
    (await Ecluse.redact(t, etendu: {FamilleEtendue.heures})).maskedText;

const _medicaments = [
  'un comprimé',
  'un sachet',
  'une gélule',
  'la dose',
  '1 g'
];
const _intervalles = [
  'toutes les 4 à 6 heures',
  'toutes les 6 à 8 heures',
  'toutes les 4 à 6 h',
  'toutes les 4-6 heures',
  'à 6 à 8 heures d’intervalle',
  'avec un intervalle de 4 à 6 heures',
  'espacées de 6 à 8 heures',
  '4 à 6 heures après la prise',
  'pendant 12 à 24 heures',
  'chaque 6 à 8 heures',
];

void main() {
  test('50 posologies restent lisibles', () async {
    for (final m in _medicaments) {
      for (final i in _intervalles) {
        final t = 'Prendre $m $i.';
        expect(await _masque(t), t);
      }
    }
  });

  test('une plage d’horaires reste masquée', () async {
    for (final (t, heure) in const [
      ('Passage de 14 à 16 heures.', '16 heures'),
      ('Passage vers 8 à 9 heures.', '9 heures'),
      ('Le kiné vient à 14 heures.', '14 heures'),
      ('Permanence de 9 à 17 h.', '17 h'),
      ('Permanence 9 à 17 h.', '17 h'),
      ('Elle fait 8 à 17 h.', '17 h'),
      ('Accueil de 8 h à 18 heures.', '18 heures'),
    ]) {
      final m = await _masque(t);
      expect(m, isNot(contains(heure)), reason: t);
      expect(m, contains('[HEURE_'), reason: t);
    }
  });

  test('l’option éteinte ne change rien', () async {
    const t = 'Passage de 14 à 16 heures.';
    expect((await Ecluse.redact(t)).maskedText, t);
  });
}
