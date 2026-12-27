import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1327 : « l'arrêt maladie de Julie Quorvaux » nomme une personne, pas une
/// maladie. Données synthétiques.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  group('prénom connu suivi d’un nom derrière « maladie de »', () {
    const textes = [
      'L’arrêt maladie de Julie Quorvaux court.',
      "L'arrêt maladie de Julie QUORVAUX court.",
      'Le congé de maladie de Paul Zelgof.',
      'La maladie de Paul Zelgof évolue.',
      'Les troubles de Julie Quorvaux.',
      'Les signes de Julie Quorvaux sont nets.',
      'Arrêt maladie de Julie\u00A0Quorvaux-Zelgof.',
      'Arrêt maladie de Julie de Quorvaux.',
      "Arrêt maladie de Julie d'Orval.",
      'Arrêt maladie de Julie van der Zelgof.',
      'Arrêt maladie de Julie Le Zelgof.',
    ];
    for (final texte in textes) {
      test(texte, () async {
        final sortie = await masque(texte);
        for (final nom in ['Quorvaux', 'QUORVAUX', 'Zelgof', 'Orval']) {
          expect(sortie, isNot(contains(nom)));
        }
      });
    }
  });

  test('un mot ordinaire derrière le prénom ne fait pas un nom', () async {
    expect(await masque('La maladie de Marie Actuellement stable.'),
        contains('Actuellement'));
  });

  // Les éponymes faits d'un prénom et d'un nom (« Pierre Marie ») étaient déjà
  // masqués avant cette règle : ils ne sont pas vérifiés ici.
  group('les éponymes restent lisibles', () {
    const eponymes = [
      'Alzheimer', 'Parkinson', 'Crohn', 'Charcot', 'Charcot-Marie-Tooth', //
      'Creutzfeldt-Jakob', 'Huntington', 'Paget', 'Raynaud', 'Verneuil', //
      'Horton', 'Basedow', 'Hashimoto', 'Cushing', 'Gaucher', 'Fabry', 'Pompe',
      'Lyme', 'Kahler', 'Waldenström', //
      'Hodgkin', 'Biermer', 'Dupuytren', 'La Peyronie', 'Ménière', //
      'Scheuermann', 'Osgood-Schlatter', 'Still', 'Behçet', 'Berger', //
      'Pick', 'Steinert', 'Friedreich', 'Recklinghausen', 'Osler', //
      'Rendu-Osler', 'Kaposi', 'Chagas', 'Hansen', 'Little', 'Bouillaud', //
      'Buerger', 'Guillain-Barré', 'Gilles de la Tourette', //
    ];
    for (final eponyme in eponymes) {
      test(eponyme, () async {
        for (final texte in [
          'Il a la maladie de $eponyme depuis 2019.',
          'Un syndrome de $eponyme est évoqué.',
        ]) {
          expect(await masque(texte), texte);
        }
      });
    }
  });
}
