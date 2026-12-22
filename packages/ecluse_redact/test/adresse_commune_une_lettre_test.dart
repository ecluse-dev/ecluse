import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-688 (famille F8 de P2-660) : en capitales sans « CEDEX », une commune de
/// la table réduite (« nom exact », P2-214) écrite avec **une lettre fautive ou
/// omise** laissait la fin de son nom en clair (option 2 de
/// `agent/specs/P2-215.md`). Le nom lu à une lettre près est masqué en entier,
/// seulement s'il compte au moins huit lettres. Chemin mesuré : `Ecluse.redact`
/// (ce que reçoit le LLM) puis `restore`. Noms de communes publics, codes
/// postaux fabriqués.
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

  group('une lettre fautive ou omise : masquée en entier', () {
    for (final ligne in [
      '08622 LA CEUVILLE EN TOURNE A FUY',
      '08154 LA NEUILLE EN TOURNE A FUY',
      '08205 SAIWT LAMBERT ET MONT DE JEUX',
      '08527 SAINT LMBERT ET MONT DE JEUX',
      '09377 SAINT JEAN D AIGUES VNVES',
      '09341 SAINT JEAN D AIGUE VIVES',
      '14496 NOTRE DADE D ESTREES CORBON',
      '23331 LA MAZIERE AUX BOSS HOMMES',
      '23017 LA MAZIERE AUX BNS HOMMES',
      '16347 BORS (CANTON DE WHARENTE SUD)',
    ]) {
      test(ligne, () async {
        expect(await masque(ligne), '[ADRESSE_1]');
      });
    }

    test('le nom s\'arrête à sa fin : la suite de la ligne reste lisible',
        () async {
      expect(await masque('08622 LA CEUVILLE EN TOURNE A FUY, BATIMENT B'),
          '[ADRESSE_1], BATIMENT B');
    });
  });

  group('inchangé : le masquage d\'avant, mot pour mot', () {
    for (final (ligne, attendu) in <(String, String)>[
      // Deux lettres d'écart : pas lu, la fin reste en clair comme avant.
      ('08622 LA CEUVILLE EN TOURNE A FXX', '[ADRESSE_1] A FXX'),
      // Texte ordinaire derrière un code postal : pas une commune.
      (
        '99307 REGLE EFFECTUE LUNDI MATIN SANS RETARD',
        '[ADRESSE_1] SANS RETARD'
      ),
      (
        '25000 BESANCON VEUILLEZ AGREER MONSIEUR LE DIRECTEUR',
        // P2-913 : « MONSIEUR LE DIRECTEUR » est lu comme un nom (sans
        // l'adresse aussi) ; ce que l'adresse n'en couvre pas reste couvert.
        '[ADRESSE_1] [NOM_1]'
      ),
    ]) {
      test(ligne, () async {
        expect(await masque(ligne), attendu);
      });
    }
  });
}
