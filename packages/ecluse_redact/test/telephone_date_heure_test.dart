import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1270 : une date, puis une heure à la ligne (ou derrière un blanc), étaient
/// lues comme un numéro de téléphone : « Nuit du 04/10/2026⏎01h10 » donnait
/// « Nuit du [TELEPHONE_1]h10 ». Toutes les valeurs sont inventées.
void main() {
  const lisibles = [
    'Nuit du 04/10/2026\n01h10 Ronde.',
    'Nuit du 04/10/2026\r\n01:10 Ronde.',
    'Nuit du 04/10/2026 01h10 Ronde.',
    'Le 09.03.2026\n02 h 00 Retour.',
    'Le 01-12-2025\n06h Lever.',
    'Le 04/10/2026\u00A023h45',
  ];
  for (final texte in lisibles) {
    test('lisible : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, texte);
    });
  }

  const numeros = {
    'Le 04/10/2026\n06 39 98 41 27.': '06 39 98 41 27',
    'Tél 04 10 20 26 01': '04 10 20 26 01',
    '04.10.20.26.01 heures de visite': '04.10.20.26.01',
    'Joignable au 04 10 20 26 01 hier': '04 10 20 26 01',
    'Appeler le 04/10/2026 01 23': '04/10/2026 01',
    // Sonde de #1881 : un numéro annoncé, ou écrit avec des espaces.
    'Tél 04/10/2026 01h à 18h': '04/10/2026 01',
    'Portable 06 12 2045 18h': '06 12 2045 18',
    'Appeler le 06.12.2019 15 H': '06.12.2019 15',
    'Mobile n° 06/12/2019 15h': '06/12/2019 15',
    'Mme Zavrillec 06 12 2019 15h': '06 12 2019 15',
    'Décédé le 04/10/1956 08h30 à la maternité.': '04/10/1956 08',
  };
  for (final MapEntry(key: texte, value: numero) in numeros.entries) {
    test('toujours masqué : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(numero)), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }
}
