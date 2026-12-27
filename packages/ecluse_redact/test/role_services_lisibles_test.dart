import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1417 : sous un formulaire prouvé, « Contentieux » ou « Guichet Unique »
/// derrière un rôle n'est pas un nom. Données synthétiques.
void main() {
  Future<String> masque(String role, String valeur) async {
    final texte = '$role : $valeur\nTéléphone : 03 81 00 00 00';
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText.split('\n').first;
  }

  const services = [
    'Pédiatrie', 'Contentieux', 'Sinistres', 'Achats', 'Admissions', //
    'Kinésithérapie', 'Ergothérapie', 'Podologue', 'Conseiller', 'Syndic',
    'Délégation Régionale', 'Plateforme Territoriale', 'Relations Usagers',
    'L\'accueil', 'Guichet Unique', 'Numéro Vert', 'Croix Rouge',
    'Comité de direction', 'Secours Populaire',
    'Mutualité Française', 'Pôle Autonomie',
    'Unité Alzheimer', 'Bâtiment B', 'CONTENTIEUX', 'GUICHET UNIQUE',
  ];

  test('services et organismes lisibles', () async {
    for (final role in const ['Référent', 'Contact']) {
      for (final v in services) {
        expect(await masque(role, v), '$role : $v');
      }
    }
  });

  test('les noms restent masqués, même faits des mêmes mots', () async {
    const noms = [
      'Quorvaux', 'ZELMANDE', 'Rouge', 'Croix', 'Vert', //
      'Croix Quorvaux', 'Guichet Quorvaux', 'Conseiller Quorvaux',
      'Secours Zelmande', 'Contentieux Quorvaux', 'Rouge Croix',
    ];
    for (final role in const ['Référent', 'Contact']) {
      for (final nom in noms) {
        final sortie = await masque(role, nom);
        expect(sortie, isNot(endsWith(nom.split(' ').last)), reason: nom);
      }
    }
  });
}
