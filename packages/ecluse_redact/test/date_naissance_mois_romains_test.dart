import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1756 : un mois en chiffres romains laissait la date de naissance en clair
// (mesure P2-1742). Dates inventées.

Future<String> _masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  group('mois en chiffres romains derrière une étiquette de naissance', () {
    const dates = [
      '12.III.1950',
      '7.X.1936',
      '1-I-48',
      '28/VIII/1966',
      '3 XII 1929',
      '1er IV 1940',
      '9. XI. 1957',
    ];
    for (final date in dates) {
      for (final texte in [
        'M. Zelgof, né le $date.',
        'Date de naissance : $date\nChambre calme.',
        'DDN $date, chambre 4.',
        'Nom;Date de naissance\nZelgof;$date\n',
      ]) {
        test(texte, () async {
          final lu = await _masque(texte);
          expect(lu, contains('[DATE_NAISSANCE_1]'));
          expect(lu, isNot(contains(date)));
        });
      }
    }

    test('un numéro de chapitre ou une date sans étiquette restent lisibles',
        () async {
      for (final texte in [
        'Voir le chapitre 12.III.2 du projet.',
        'Né le chapitre 12.III.2, le service a grandi.',
        'Réunion du 12.III.2026.',
        'DDN : voir annexe 2 XV 2020.',
      ]) {
        expect(await _masque(texte), texte);
      }
    });
  });
}
