import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1114 : les restes de P2-1092 (« carte de M. Nom », « carte à débiter »,
// montant voisin, « - » entre deux groupes, valeur à la ligne après le
// libellé). Numéros et noms fabriqués.

String _chiffres(Random alea) =>
    '4${List.generate(15, (_) => alea.nextInt(10)).join()}';

String _groupes(String s, List<int> tailles, [String sep = ' ']) {
  var i = 0;
  return [for (final t in tailles) s.substring(i, i += t)].join(sep);
}

/// Ce qui reste lisible hors des jetons.
String _hors(String masque) => masque.replaceAll(RegExp(r'\[[A-Z_]+\d+\]'), '');

Future<int> _clairs(String Function(String) phrase,
    {List<int> tailles = const [4, 4, 4, 4], String sep = ' '}) async {
  final alea = Random(1114);
  var clair = 0;
  for (var i = 0; i < 200; i++) {
    final carte = _groupes(_chiffres(alea), tailles, sep);
    final r = await Ecluse.redact(phrase(carte));
    if (_hors(r.maskedText).contains(RegExp(r'\d{4}'))) clair++;
  }
  return clair;
}

void main() {
  for (final libelle in [
    'Carte de Mme Claire Martin : ',
    'Carte de M. Paul Durand : ',
    'Carte de Mlle Morel ',
    'La carte de Monsieur Le Goff est la ',
    'Sa carte, à débiter : ',
    'Carte à prélever : ',
    'Carte bancaire :\n',
    'Visa :\r\n',
  ]) {
    test('${libelle.replaceAll(RegExp(r'[\r\n]+'), '⏎')} : 0 en clair',
        () async {
      expect(await _clairs((c) => '$libelle$c.'), 0);
    });
  }

  test('« - » entre deux groupes : 0 en clair', () async {
    expect(await _clairs((c) => 'Visa : $c.', sep: ' - '), 0);
  });

  for (final suite in [' 250 €', ' 1 250 €', ' 40 euros']) {
    test('montant « $suite » derrière la carte : 0 en clair, montant entier',
        () async {
      for (final tailles in const [
        [4, 4, 4, 4],
        [3, 5, 2, 6],
      ]) {
        expect(
            await _clairs((c) => 'Carte bancaire : $c$suite', tailles: tailles),
            0);
      }
      final r = await Ecluse.redact('Visa : 4532 0151 1283 0366$suite');
      expect(r.maskedText, endsWith(suite));
    });
  }

  test('« européens » n’est pas une devise', () async {
    expect(await _clairs((c) => 'Visa : $c européens'), 0);
  });

  test('témoins autour de la règle : rien de masqué comme carte', () async {
    for (final t in [
      'Carte de M. Durand à refaire avant 2027.',
      'Carte de Mme Morel : valable 2024 2025 2026 2027',
      'La carte de la région compte 12 000 000 000 000 habitants',
      'Carte de France : 1234 5678 9012 3456',
      'Carte à débiter : voir le relevé 01.2026 02.2026 03.2026',
      'Visa : 2024 - 2025 - 2026 - 2027',
      'Visa : solde 1 250 000 000 000 dollars',
      'Carte bancaire : 1 000 000 000 000 000 €',
      'Carte bancaire :\n\n1234 5678 9012 3456',
      'Carte bancaire\n1234 5678 9012 3456',
      'Carte à débiter : 1 200 €',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(contains('CARTE_BANCAIRE')), reason: t);
    }
  });
}
