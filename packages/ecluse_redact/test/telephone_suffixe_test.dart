import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1895 : derrière « Joindre au » ou « Contact : », un numéro étranger
/// suivi de « /35 » (un second numéro abrégé) n'avait plus la forme attendue
/// et partait en entier.
void main() {
  const detecteur = TelephoneDetector();
  const indices = [
    'Joindre au ',
    'Joindre la famille au ',
    'Contact : ',
    'Contact - ',
    'Son numéro est le ',
  ];
  const suffixes = ['/35', '-35', ' / 35', ' (35)', '(35)', '/68 69'];

  String deux(Random h) => '${10 + h.nextInt(90)}';
  final formes = <String, String Function(Random)>{
    'français sans « + »': (h) => '33 6 39 98 ${deux(h)} ${deux(h)}',
    'luxembourgeois': (h) =>
        '621 ${100 + h.nextInt(900)} ${100 + h.nextInt(900)}',
    'suisse': (h) => '079 ${100 + h.nextInt(900)} ${deux(h)} ${deux(h)}',
    'belge': (h) => '0470 ${deux(h)} ${deux(h)} ${deux(h)}',
    'allemand': (h) => '0151 ${10000000 + h.nextInt(90000000)}',
  };

  for (final MapEntry(key: nom, value: numero) in formes.entries) {
    for (final suffixe in suffixes) {
      test('$nom, suffixe « $suffixe »', () {
        final hasard = Random(1895);
        var enClair = 0;
        for (var i = 0; i < 200; i++) {
          final indice = indices[i % indices.length];
          final n = numero(hasard);
          final texte = '$indice$n$suffixe pour la suite.';
          final debut = indice.length;
          final couvert = detecteur
              .detect(texte)
              .any((e) => e.start <= debut && e.end >= debut + n.length);
          if (!couvert) enClair++;
        }
        expect(enClair, 0);
      });
    }
  }

  test('sans indice, la forme nationale suivie de « /35 » reste lisible', () {
    expect(detecteur.detect('Lot 621 123 456/35 reçu.'), isEmpty);
    expect(detecteur.detect('Réf 33 6 39 98 12 34/35.'), isEmpty);
  });

  test('derrière un indice, un nombre d’une autre forme reste lisible', () {
    for (final texte in [
      'Contact : 12 34 56 78/35',
      'Son numéro est le 2027/45 781/35',
      'Contact : 481 220 117 903/35',
    ]) {
      expect(detecteur.detect(texte), isEmpty, reason: texte);
    }
  });

  // Sonde de #2598 : le suffixe ne décide jamais si c'est un numéro.
  for (final apres in [
    for (final s in ['-35', '(35)', '/68 69', '-12', '-85'])
      for (final u in ['euros', 'EUR', '€', 'km', 'kg', 'mm', 'ans', 'unités'])
        ' $s $u',
  ]) {
    test('numéro suivi de « $apres » : masqué, le reste lisible', () {
      for (final indice in indices) {
        for (final numero in [
          '33 6 39 98 12 34',
          '621 123 456',
          '0151 12345678',
        ]) {
          final texte = '$indice$numero$apres.';
          final debut = indice.length;
          final lus = detecteur.detect(texte);
          expect(
              lus.any(
                  (e) => e.start <= debut && e.end >= debut + numero.length),
              isTrue,
              reason: texte);
          expect(lus.any((e) => e.end > debut + numero.length + 4), isFalse,
              reason: texte);
        }
      }
    });
  }

  test('le suffixe n’entame ni la date ni l’heure qui suit', () {
    for (final suite in ['12/03/1950', '14:00', '14 h', '12.03.1950']) {
      final texte = 'Contact : 691 123 456/35 $suite';
      final limite = texte.length - suite.length;
      expect(detecteur.detect(texte).every((e) => e.end <= limite), isTrue,
          reason: texte);
    }
  });
}
