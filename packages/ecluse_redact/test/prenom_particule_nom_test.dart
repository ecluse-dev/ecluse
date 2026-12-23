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
    ]) {
      expect(await masque(texte), texte, reason: texte);
    }
  });

  test('mot courant du fichier des prénoms : rien', () async {
    for (final texte in [
      'Salle de BAIN à nettoyer.',
      'Devis DE TRAVAUX reçu.',
      'Santé DU RESIDENT : stable',
      'Salle de SOINS : 12',
      'Devis DE TRANSPORT : 450 euros',
      'Kiné du MALVAUX prévue',
      'Liberté DE QUORVEL reçue',
    ]) {
      expect(await masque(texte), texte, reason: texte);
    }
  });

  test('service, lieu, planning, commune derrière la particule : rien',
      () async {
    for (final mot in [
      'PEDIATRIE', 'PAVILLON', 'CUISINE', 'CRECHE', 'CONGES', 'REPOS', //
      'CODIR', 'PASA', 'AVRIL', 'VESOUL', 'ROCHELLE', 'PONTARLIER',
    ]) {
      for (final particule in ['de', 'DE', 'du', 'de la']) {
        final texte = 'Vu avec Tymea $particule $mot ce matin.';
        // Le prénom seul peut être masqué par une autre règle, pas le mot.
        expect(await masque(texte), contains('$particule $mot ce matin.'),
            reason: texte);
      }
    }
  });
}
