import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Régression relevée par la sonde sur #1563 (décision 275) : le lieu-dit
/// redevenait lisible devant une voie nommée en minuscules, avec une espace
/// insécable ou une particule en minuscules.
void main() {
  for (final (texte, lieu) in const [
    ('lieu-dit Les Vauges, 4 place de l’église', 'Vauges'),
    ('Lieu-dit Les Vauges\n2 place de la mairie', 'Vauges'),
    ('Lieu-dit La Roche Brune, 5 passage des écoles', 'Roche'),
    ('Hameau de la Combe Folle\n8 cours de la gare', 'Combe'),
    ('lieu-dit Les Vauges, 3 place aux Herbes', 'Vauges'),
    ('lieu-dit Mars\u00A0Fontaine\n70000 Vesoul', 'Mars'),
    ('lieu-dit Mars la Tour\n70000 Vesoul', 'Mars'),
    ('lieu-dit Le\u00A0Mai\n70000 Vesoul', 'Mai'),
  ]) {
    test('masqué : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(lieu)));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  for (final texte in const [
    'Atelier au lieu-dit Habituel, 2 cours de gym par semaine.',
    'Sortie au Hameau Gourmand jeudi : 1 place restante.',
  ]) {
    test('lisible : $texte', () async {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    });
  }
}
