import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Un patronyme à capitale derrière un métier, sans civilité (P2-901) :
/// « L'infirmière Marchetti a fait le pansement. » restait en clair (10 / 10,
/// `agent/specs/P2-891.md` § 4). Noms inventés.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText;
  }

  const nom = 'Quorvaux';
  const phrases = [
    "L'infirmière Quorvaux a fait le pansement.",
    'L’infirmier Quorvaux passe demain.',
    "L'aide-soignante Quorvaux est là.",
    'La cadre de santé Quorvaux valide.',
    'Le psychologue Quorvaux voit la famille.',
    "L'éducateur spécialisé Quorvaux accompagne.",
    "L'assistante sociale Quorvaux appelle.",
    'L’avocat Quorvaux plaide.',
    'La DRH Quorvaux signe.',
    'Infirmière Quorvaux, poste de nuit.',
    'INFIRMIER Quorvaux.',
    'Le médecin QUORVAUX est passé.',
    "L'infirmière\u00A0Quorvaux est là.",
    'L’infirmière Quorvaux-Sabennec est là.',
    'Le kiné Le Quorvaux vient.',
  ];
  for (final phrase in phrases) {
    test('masqué : $phrase', () async {
      final sortie = await masque(phrase);
      expect(sortie.toLowerCase(), isNot(contains(nom.toLowerCase())),
          reason: sortie);
    });
  }

  test('seul le nom est masqué', () async {
    expect(await masque("L'infirmière Quorvaux rappelle."),
        "L'infirmière [NOM_1] rappelle.");
  });

  const temoins = [
    "L'infirmière Coordinatrice passe.",
    'Médecin Traitant : à prévenir.',
    'Médecin Généraliste en ville.',
    'La Directrice Adjointe signe.',
    'Infirmière Diplômée d’État.',
    'Le psychologue Lundi est absent.',
    'La secrétaire Mardi reviendra.',
    'Le médecin Janvier ou Février.',
    'Le médecin Besançon centre.',
    'Infirmier EHPAD de jour.',
    'La psychologue CMP rappelle.',
    "L'éducateur IME intervient.",
    'Le médecin Service des urgences.',
    'Infirmière Clinique Saint-Vincent.',
    'Le cadre de santé Pôle gériatrie.',
    "L'avocat Général requiert.",
    'La directrice Ressources Humaines.',
    'Le médecin de Garde.',
  ];
  for (final phrase in temoins) {
    test('témoin intact : $phrase', () async {
      final sortie = await masque(phrase);
      expect(sortie, isNot(contains('[NOM_')), reason: sortie);
    });
  }
}
