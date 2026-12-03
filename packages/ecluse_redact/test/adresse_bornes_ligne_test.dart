import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Bornes des adresses, côté « trop long » (P2-344, décision du 3 décembre,
/// point 26). Quand le « type de voie » est un mot de la commune (« LE
/// PASSAGE », « CHEMIN D AISEY »), l'adresse était étendue jusqu'au vrai code
/// postal et emportait la ligne suivante : un seul masquage pour deux lignes
/// (92 adresses du corpus `commune_voie`, carte de P2-341). Le retour à la
/// ligne est une borne sûre **à une condition** : la ligne suivante est, en
/// entier, un « code postal + commune » masqué de toute façon.
///
/// Codes postaux fabriqués, aucune donnée réelle.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  group('la ligne suivante est masquée à part', () {
    test('commune « LE PASSAGE CEDEX », texte en casse ordinaire', () async {
      expect(
          await masque('Courrier à adresser à :\n38567 LE PASSAGE CEDEX 8\n'
              '78726 AIGREMONT\nMerci de votre retour.'),
          'Courrier à adresser à :\n[ADRESSE_1]\n[ADRESSE_2]\n'
          'Merci de votre retour.');
    });

    test('texte en capitales, ligne suivante qui n\'est pas une commune',
        () async {
      // Sans référentiel, « EXEMPLAIRES EN ATTENTE » est indiscernable d'une
      // commune : il reste masqué, mais sur son propre masquage.
      expect(
          await masque('COURRIER À ADRESSER À :\n38315 LE PASSAGE CEDEX 4\n'
              '15319 EXEMPLAIRES EN ATTENTE\nMERCI DE VOTRE RETOUR.'),
          'COURRIER À ADRESSER À :\n[ADRESSE_1]\n[ADRESSE_2]\n'
          'MERCI DE VOTRE RETOUR.');
    });

    test('commune dont le nom commence par un type de voie, sans CEDEX',
        () async {
      expect(
          await masque('Courrier à adresser à :\n80646 LA CHAUSSEE '
              'TIRANCOURT\n46917 CAVAGNAC\nMerci de votre retour.'),
          'Courrier à adresser à :\n[ADRESSE_1]\n[ADRESSE_2]\n'
          'Merci de votre retour.');
    });
  });

  group('rien ne repasse en clair', () {
    test('ligne suivante qui n\'est pas un « code postal + commune »',
        () async {
      // « 10000 UI » est une posologie : la garde des unités l'écarte, le
      // motif de voie garde donc la ligne comme avant.
      final m = await masque(
          'Courrier :\n38567 LE PASSAGE CEDEX 8\n10000 UI par jour\nMerci.');
      expect(m, isNot(contains('38567')));
      expect(m, isNot(contains('PASSAGE')));
    });

    test('voie ordinaire : adresse sur deux lignes, un seul masquage',
        () async {
      expect(
          await masque('Adresse :\n12 CHEMIN DES VIGNES\n70000 VESOUL\nMerci.'),
          'Adresse :\n[ADRESSE_1]\nMerci.');
    });

    test('code postal d\'une commune à mot de voie, une seule ligne', () async {
      expect(await masque('Adresse :\n80120 Rue Cedex 1\nMerci.'),
          'Adresse :\n[ADRESSE_1]\nMerci.');
    });
  });
}
