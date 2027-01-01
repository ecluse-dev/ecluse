import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1756 : derrière une étiquette de naissance, un jour écrit en toutes
// lettres laissait la date entière en clair (mesure P2-1742). Dates inventées.

Future<String> _masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  group('jour en toutes lettres derrière une étiquette de naissance', () {
    const dates = [
      'douze mars mille neuf cent cinquante',
      'douze mars 1950',
      'premier août mille neuf cent trente',
      '1er janvier mille neuf cent',
      'vingt-huit octobre mille neuf cent quatre-vingt-dix-huit',
      'trente et un décembre deux mille trois',
      'vingt et un mai deux mille',
      'dix-sept juin 72',
    ];
    for (final date in dates) {
      for (final texte in [
        'Mme Zelgof, née le $date.',
        'Mme Zelgof, née $date.',
        'Date de naissance : $date\nChambre calme.',
        'DDN $date, chambre 4.',
        'Nom;Date de naissance\nZelgof;$date\n',
      ]) {
        test(texte, () async {
          final lu = await _masque(texte);
          expect(lu, contains('[DATE_NAISSANCE_1]'));
          for (final mot in date.split(' ')) {
            expect(lu, isNot(matches('(?<![\\wÀ-ÿ])$mot(?![\\wÀ-ÿ])')));
          }
        });
      }
    }

    test('sans étiquette de naissance, la date reste lisible', () async {
      for (final texte in [
        'Réunion le douze mars mille neuf cent cinquante.',
        'Entrée le premier août 2020.',
        'Nom;Date de révision\nChaudière;douze mars 2026\n',
        'Le projet est né en vingt et un mai deux mille dans le service.',
      ]) {
        expect(await _masque(texte), isNot(contains('DATE_NAISSANCE')));
      }
    });
  });
}
