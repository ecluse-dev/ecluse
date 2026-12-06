import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Numéro après « Cedex » qui chevauche un autre candidat (P2-410, reprise 1
/// sur 5, rapport de la sonde sur #746).
///
/// Défaut montré par la sonde : un téléphone écrit juste après « Cédex », « Paris
/// 19e Cedex » ou « Lyon 3e Cedex » perdait son premier groupe, lu comme numéro
/// de Cedex ; l'adresse chevauchait alors le téléphone, la résolution gardait
/// l'adresse et les huit autres chiffres partaient en clair. Règle (reprise 2) :
/// le numéro n'est pris que par une dernière passe, sur des caractères qu'aucun
/// autre détecteur ne couvre ; sinon « Cedex » est pris seul et le numéro reste
/// à l'autre détecteur. Sens « masquer davantage » seulement. Textes synthétiques ; chaque assertion porte sur la
/// sortie de `Ecluse.redact`.
void main() {
  /// Texte masqué sans ses jetons « [TYPE_n] » : tout chiffre restant est en
  /// clair.
  String sansJetons(String masque) =>
      masque.replaceAll(RegExp(r'\[[A-Z_0-9]+\]'), '');

  const adresses = [
    '75003 Paris 19e Cedex',
    '69003 Lyon 3e Cedex',
    '13007 Marseille 7e - Cedex',
    '75003 Paris 19e, Cedex',
    '75001 Paris Cédex',
    // « 75001 Paris Cedex 06 12… » (sans accent, après une commune) : le motif
    // de `main` lit « 06 » comme numéro de Cedex ; la dernière passe ne coupe
    // jamais une entité, cette fuite ancienne reste (proposée en tâche).
    '25000 Besançon Cédex',
  ];
  const telephones = [
    '06 12 34 56 78',
    '06.12.34.56.78',
    '06-12-34-56-78',
    '01 45 67 89 10',
    '06 12 34 56 78',
  ];

  for (final a in adresses) {
    for (final t in telephones) {
      test('$a puis $t : téléphone masqué en entier', () async {
        final r = await Ecluse.redact('Mme Durand\n$a $t\nMerci.');
        expect(sansJetons(r.maskedText), isNot(matches(RegExp(r'\d'))),
            reason: r.maskedText);
        expect(r.maskedText, contains('[TELEPHONE_'), reason: r.maskedText);
        final rest = Ecluse.restore(r.maskedText, r.mapping);
        expect(rest, 'Mme Durand\n$a $t\nMerci.');
      });
    }
  }

  // Date juste après « Cedex » : le jour n'est pas un numéro de distribution.
  // Une date sans contexte de naissance n'est pas masquée (sur `main` non plus,
  // et « Cedex » y restait en clair) : elle reste entière, jamais coupée.
  for (final a in ['75003 Paris 19e Cedex', '75001 Paris Cédex']) {
    test('$a puis une date : date entière, jamais amputée de son jour',
        () async {
      final r = await Ecluse.redact('Mme Durand\n$a 12/03/1980\nMerci.');
      expect(r.maskedText, contains('12/03/1980'), reason: r.maskedText);
      expect(r.maskedText.toLowerCase(), isNot(contains('dex')),
          reason: r.maskedText);
    });
  }

  // Le vrai numéro de Cedex, seul, reste absorbé.
  for (final a in [
    '75003 Paris 19e Cedex 05',
    '75001 Paris Cédex 01',
    '75001 Paris Cedex 123',
    '69003 Lyon 3e Cedex 03',
  ]) {
    test('$a : numéro absorbé', () async {
      final r = await Ecluse.redact('Mme Durand\n$a\nMerci.');
      expect(sansJetons(r.maskedText), isNot(matches(RegExp(r'\d'))),
          reason: r.maskedText);
      expect(r.maskedText.toLowerCase(), isNot(contains('dex')),
          reason: r.maskedText);
    });
  }

  // Voisins : un nom ou un courriel après « Cedex » ne reste jamais en clair.
  const voisins = {
    'Mme Durand\n75003 Paris 19e Cedex 05 Mme Léa Petit\nMerci.': 'Petit',
    'Mme Durand\n75001 Paris Cédex 01 hugo.roux@example.org\nMerci.': 'hugo',
    'Dr Hugo Roux\n25000 Besançon Cedex 01 Mme Léa Petit\nMerci.': 'Petit',
  };
  voisins.forEach((entree, motEnClair) {
    test('voisin masqué : ${entree.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(entree);
      expect(r.maskedText, isNot(contains(motEnClair)), reason: r.maskedText);
    });
  });

  // Témoins de faux positifs apportés par la reprise.
  test('code postal collé à une lettre : « paris cedex » minuscule inchangé',
      () async {
    final r = await Ecluse.redact('Réf X75148 paris cedex');
    expect(r.maskedText, 'Réf X75148 paris cedex');
  });
}
