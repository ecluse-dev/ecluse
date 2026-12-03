import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Bornes des adresses, côté « trop court » (P2-344, décision du 3 décembre,
/// point 26). Un nom de commune ne finit jamais sur un mot de liaison (« ET »,
/// « EN », « L », « D », « SAINT », « MONT »…) : quand le nom lu s'arrête là,
/// c'est que le plafond de mots l'a coupé, et la fin du nom restait en clair,
/// ce qui est une fuite partielle (carte de précision de P2-341 : 288 adresses
/// du corpus « écritures hors référentiel »).
///
/// Formes de communes fautives ou inconnues du référentiel, codes postaux
/// fabriqués : aucune donnée réelle.
void main() {
  const avant = 'COURRIER À ADRESSER À :\n';
  const apres = '\nMERCI DE VOTRE RETOUR.';

  Future<String> masque(String ligne) async {
    final texte = '$avant$ligne$apres';
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    expect(r.maskedText, startsWith(avant), reason: r.maskedText);
    expect(r.maskedText, endsWith(apres), reason: r.maskedText);
    return r.maskedText
        .substring(avant.length, r.maskedText.length - apres.length);
  }

  group('le nom coupé sur un mot de liaison est masqué en entier', () {
    const lignes = [
      // Exemples de la carte de P2-341 (fautes de frappe : pas un nom exact).
      '02442 FLAVIBNY LE GRAND ET BEAURAIN',
      '02494 BHUYS ET MORIN EN BRIE',
      '02087 MONCZAU LE NEUF ET FAUCOUZY',
      '02237 SAINT ERME OUNRE ET RAMECOURT',
      // Apostrophe perdue (« L ILE », « D AURELLE »).
      '12345 SAINT PIERRE ET L ILEX',
      // « MONT » et « SAINT » en fin de plafond.
      '12345 LA CHAPELLE SUR MONT BLANCX',
    ];
    for (final ligne in lignes) {
      test(ligne, () async {
        expect(await masque(ligne), '[ADRESSE_1]');
      });
    }

    test('avec le numéro et la voie', () async {
      expect(await masque('3 RUE DES LILAS\n02494 BHUYS ET MORIN EN BRIE'),
          '[ADRESSE_1]');
    });

    test('en casse mixte', () async {
      expect(await masque('02494 Bhuys Et Morin En Brie'), '[ADRESSE_1]');
    });

    test('la suite de la ligne reste lisible', () async {
      expect(await masque('02494 BHUYS ET MORIN EN BRIE, BATIMENT B'),
          '[ADRESSE_1], BATIMENT B');
    });
  });

  group('inchangé : rien de plus masqué qu\'avant', () {
    const lignes = {
      // Le plafond tombe sur un mot qui n'est pas de liaison : sans lexique des
      // communes, rien ne dit que la suite fait partie du nom (limite connue,
      // `LIMITES.md`).
      //
      // P2-351 : un nom qui a atteint le plafond de quatre mots **et** que
      // suit une liaison puis un mot à majuscule initiale est prolongé
      // (`adresse_commune_au_plafond_test.dart`). Ce n'est plus « inchangé » :
      // « D AURELLEX » et « LES DIZY » sont désormais masqués avec l'adresse.
      // Le coût (texte ordinaire derrière un nom de quatre mots) est chiffré
      // dans `bench/ETAT.md`.
      // « DU », « DE », « DES », « AU », « AUX » ne prolongent pas (pinned par
      // `adresse_commune_longue_cedex_test.dart`).
      '25000 BESANÇON ET ENVIRONS DU GRAND EST': '[ADRESSE_1] GRAND EST',
      // Le nom s'arrête avant le plafond : rien à prolonger.
      '70000 VESOUL SERVICE DES ADMISSIONS BATIMENT B': '[ADRESSE_1] B',
      '70000 Vesoul et Besançon': '[ADRESSE_1] et Besançon',
      '70000 VESOUL - SERVICE DES ADMISSIONS':
          '[ADRESSE_1] - SERVICE DES ADMISSIONS',
    };
    for (final MapEntry(key: ligne, value: attendu) in lignes.entries) {
      test(ligne, () async {
        expect(await masque(ligne), attendu);
      });
    }

    test('P2-351 : liaison après le plafond, mot de commune à majuscule',
        () async {
      expect(await masque('07591 SAINT LAURENT LES BAINS LAVAL D AURELLEX'),
          '[ADRESSE_1]');
      expect(await masque('02638 LA VILKE AUX BOIS LES DIZY'), '[ADRESSE_1]');
    });

    test('le mot de liaison suivi d\'un saut de ligne ne prend pas la ligne',
        () async {
      expect(
          await masque('02494 BHUYS ET MORIN EN\nBRIE'), '[ADRESSE_1]\nBRIE');
    });
  });
}
