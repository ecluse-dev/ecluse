import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1641 : une ligne courte sous un tableau (pied de page) ne doit pas se
/// recoller à la dernière rangée, dont la date partait en clair. Données
/// inventées.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  for (final sep in const ['\t', ';', '|']) {
    final nom = sep == '\t' ? 'tabulation' : sep;
    final table = '${['Nom', 'Prénom', 'Date de naissance'].join(sep)}\n'
        '${['Zorvor', 'Julie', '12/03/1950'].join(sep)}\n'
        '${['Quelda', 'Hugo', '24/07/1948'].join(sep)}\n';
    for (final pied in const ['1', '12', '1/2', '8 résidents']) {
      test('séparateur $nom, pied « $pied » : aucune date en clair', () async {
        final sortie = await masque('$table$pied\n');
        expect(sortie, isNot(contains('12/03/1950')));
        expect(sortie, isNot(contains('24/07/1948')));
        // Avec « 12 », les chiffres recollés font aussi un numéro de
        // téléphone : le pied peut être masqué avec la date (union).
        if (pied == '1') expect(sortie, contains('[DATE_NAISSANCE_2]\n1\n'));
      });
    }

    test('séparateur $nom : un identifiant coupé en fin de ligne reste masqué',
        () async {
      // NIR inventé à clé juste, coupé avant sa clé.
      const corps = '2550814168025';
      final cle = (97 - int.parse(corps) % 97).toString().padLeft(2, '0');
      final t = '${['Objet', 'Numéro'].join(sep)}\n'
          '${['Lit', '2 55 08 14 168 025'].join(sep)}\n$cle\n';
      final sortie = await masque(t);
      expect(sortie, isNot(contains('2 55 08 14 168 025')));
    });
  }

  test('une date coupée en fin de ligne reste masquée (sonde de #2417)',
      () async {
    for (final suite in const ['212 : Quelda Hugo', '3. Quelda Hugo']) {
      for (final coupee in const ['12/03/\n1950', '12/\n03/1950']) {
        final sortie =
            await masque('Nom;Date de naissance\nZorvor;$coupee\n$suite\n');
        expect(sortie, isNot(contains('1950')), reason: '$coupee $suite');
      }
    }
  });

  test('une ligne courte entre deux rangées ne crée pas de refus', () async {
    final sortie = await masque('Nom;Prénom;Date de naissance\n'
        'Zorvor;Julie;12/03/1950\n8 résidents\nQuelda;Hugo;24/07/1948\n');
    expect(sortie, isNot(contains('24/07/1948')));
  });

  test('un numéro de page centré compte sans ses blancs', () async {
    final sortie = await masque('Nom;Date de naissance\nQuelda;24/07/1948\n'
        '                              1/2\n');
    expect(sortie, isNot(contains('24/07/1948')));
  });
}
