import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-925 : « 18 Grande Rue », « 4 petite rue » restaient en clair, le numéro
/// devant toucher le type de voie.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('numéro, adjectif, type de voie : masqués', () async {
    const voies = [
      '18 Grande Rue', '4 petite rue', '18 GRANDE RUE', '7 Vieux Chemin', //
      '3 ancienne route', '12 Grand-Rue', "5 Grand'Rue", '9 grand-place',
      '2 bis Haute Allée', '6, basse impasse', '11 Grande Place',
      '8 grande place',
    ];
    for (final voie in voies) {
      expect(await masque('Il habite $voie.'), 'Il habite [ADRESSE_1].',
          reason: voie);
    }
  });

  test('avec code postal, ou un nom de voie', () async {
    for (final adresse in [
      '18 Grande Rue, 25000 Besançon',
      '18 grande rue des lilas 25000 Besançon',
      '4 petite rue de la Fontaine',
      '18 GRANDE RUE DE LA FONTAINE',
    ]) {
      expect(await masque('Il habite $adresse.'), 'Il habite [ADRESSE_1].',
          reason: adresse);
    }
  });

  test('une adresse voisine reste masquée', () async {
    final masquee = await masque(
        'Voir 112 chemin de la Fontaine 93 Grande Rue, 75281 Dole.');
    expect(masquee, isNot(contains('Fontaine')));
    expect(masquee, isNot(contains('Grande')));
  });

  test('sans numéro, ou autre sens en minuscules : inchangé', () async {
    const temoins = [
      'La grande rue est fermée.',
      'Il a fait un petit passage au service.',
      'Il reste 1 nouvelle place en ESAT.',
      'Il reste 1 nouvelle place pour juin.',
      'Au lit 3 petit passage à 8 h.',
      'Elle a suivi 3 nouveau cours depuis mai.',
      'Il y a 2 grandes places libres.',
    ];
    for (final texte in temoins) {
      expect(await masque(texte), texte);
    }
  });
}
