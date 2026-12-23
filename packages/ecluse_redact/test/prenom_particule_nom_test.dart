import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-959 : « Prénom de NOM », prénom connu du seul fichier de l'INSEE,
/// patronyme en capitales. Données synthétiques.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  const prenoms = ['Tymea', 'Souleymane', 'Kaïs', 'Lyam'];
  const noms = ['MALVAUX', 'QUORVEL', 'PERROT', 'GUIMARD', 'VASSEUR'];
  const particules = [
    'de', 'De', 'DE', 'du', 'Du', 'DU', 'de la', 'De La', 'van', 'Van',
    'VAN', //
  ];

  test('patronyme en capitales : 0 en clair', () async {
    for (final particule in particules) {
      for (var i = 0; i < 20; i++) {
        final sep = const [' ', '\u00A0', '\u202F', '  '][i % 4];
        final nom = noms[i % noms.length];
        final texte = 'Vu avec ${prenoms[i % 4]}$sep$particule$sep$nom hier.';
        expect(await masque(texte), isNot(contains(nom)), reason: texte);
      }
    }
  });

  test('nom à trait d\'union ou apostrophe : entier', () async {
    for (final nom in ['MALVAUX-PERROT', 'O’BRIEN']) {
      expect(await masque('Tymea de $nom parle'), '[NOM_1] parle');
    }
  });

  test('commune, mot du service, sigle : rien de nouveau', () async {
    for (final texte in [
      'Tymea de Vesoul parle',
      'Tymea de la Rochelle parle',
      'Tymea DE LA CHAPELLE parle',
      'Tymea DU SERVICE parle',
      'Tymea du Service parle',
      'Tymea DU SECTEUR parle',
      'Tymea DE NUIT parle',
      'Tymea DU MATIN parle',
      'Tymea DU CMP parle',
      'Tymea DE BESANCON parle',
      'Tymea de CHU parle',
    ]) {
      expect(await masque(texte), texte, reason: texte);
    }
  });
}
