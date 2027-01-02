import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// Coût linéaire des détecteurs propres aux textes sans majuscule ou sans
/// minuscule (P2-119 à P2-124), mesuré par P2-128.
void main() {
  const minuscules = 'rdv avec m. julien chevrier au 7 impasse des '
      'charmilles, 70160 port sur saone, puis ehpad marie curie. ';
  // Répétitions propres à chaque motif (P2-1892), réduites pour les deux plus
  // lents.
  for (final (nom, motif, taille) in [
    ('minuscules', minuscules, 100),
    (
      'capitales',
      'RDV AVEC M. JULIEN CHEVRIER AU 7 IMPASSE DES CHARMILLES, '
          '70160 PORT SUR SAONE, PUIS EHPAD MARIE CURIE. ',
      75
    ),
    ('faux amis', 'la plaie est rose pâle et 70000 euros hors taxes ', 300),
    (
      'casse de phrase (P2-138)',
      'Rdv avec m. julien chevrier au ssiad de gray. Suivi par perrot '
          'olivier. ',
      300
    ),
    (
      'casse ordinaire longue sans nom propre (P2-138)',
      'Le patient va bien. La nuit a été calme. ',
      300
    ),
  ]) {
    test('texte $nom : coût linéaire', () async {
      await expectCroissanceLineaire(
        (n) => Ecluse.redact(List.filled(n, motif).join()),
        n: taille,
      );
    });
  }
}
