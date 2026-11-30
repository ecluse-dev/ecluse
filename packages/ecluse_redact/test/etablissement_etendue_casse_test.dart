import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-336 : en casse de phrase, l'étendue d'un masquage d'établissement ne
/// déborde plus sur « le mardi » ni « depuis mars ».
///
/// Cause (P2-330, P2-333) : le texte d'ombre capitalise chaque mot hors mots
/// neutres ; « EHPAD le mardi » devient « EHPAD le Mardi » et le détecteur
/// d'établissement lit « le Mardi » comme la suite du nom. Chemin mesuré :
/// `Ecluse.redact`. Textes synthétiques.
void main() {
  Future<RedactResult> masque(String t) => Ecluse.redact(t);

  List<String> valeursEtab(RedactResult r, String t) => [
        for (final e in r.entities)
          if (e.type == EntityType.etablissement) t.substring(e.start, e.end),
      ];

  test('« l\'EHPAD le mardi » : rien n\'est masqué', () async {
    const t = 'Ouvrir les consignes dans l\'EHPAD le mardi.';
    expect((await masque(t)).entities, isEmpty);
  });

  test('« depuis mars » n\'est pas masqué derrière un nom', () async {
    const t = 'Suivi à l\'EHPAD\nBELLEVUE depuis mars.';
    final r = await masque(t);
    for (final v in valeursEtab(r, t)) {
      expect(v.toLowerCase(), isNot(contains('depuis')));
      expect(v.toLowerCase(), isNot(contains('mars')));
    }
  });

  test('« EHPAD BELLEVUE » reste masqué', () async {
    const t = 'Suivi à l\'EHPAD BELLEVUE depuis mars.';
    final r = await masque(t);
    final v = valeursEtab(r, t);
    expect(v, isNotEmpty);
    expect(v.join(), contains('BELLEVUE'));
    expect(v.join().toLowerCase(), isNot(contains('depuis')));
  });

  test('un nom en minuscules reste masqué après le jour', () async {
    const t = 'Rdv avec m. julien chevrier à l\'EHPAD le mardi.';
    final r = await masque(t);
    expect(r.maskedText, isNot(contains('chevrier')));
  });

  group('borneEtablissement : étendue gardée', () {
    int garde(String v) => MinusculesRecapitaliseDetector.borneEtablissement(v);
    test('rogne jour, mois et « depuis » en fin de nom', () {
      expect(garde('EHPAD Bellevue le Mardi'), 'EHPAD Bellevue'.length);
      expect(garde('EHPAD Bellevue Depuis Mars'), 'EHPAD Bellevue'.length);
      expect(garde('EHPAD Bellevue Depuis'), 'EHPAD Bellevue'.length);
      expect(garde('EHPAD Bellevue en Mars'), 'EHPAD Bellevue'.length);
    });
    test('il ne reste que le type : rien', () {
      expect(garde('EHPAD le Mardi'), 0);
      expect(garde('EHPAD en Mars'), 0);
    });
    test('dans le doute, le masquage est gardé', () {
      const cas = [
        'EHPAD Mars',
        'EHPAD de Mars',
        'EHPAD Bellevue de Mars',
        'EHPAD Saint-Mars',
        'EHPAD Bellevue',
        'Centre Hospitalier Les Tilleuls',
      ];
      for (final v in cas) {
        expect(garde(v), v.length, reason: v);
      }
    });
  });
}
