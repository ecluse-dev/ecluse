// P2-1838 : numéro national étranger, ou « 33 » sans « + », derrière
// « Joindre au », « Contact : » et « Son numéro est le » (mesure P2-1817).
// Numéros tirés au hasard (graine 1838), jamais d'une source réelle.
import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

final _h = Random(1838);
String _n(int k) => List.generate(k, (_) => _h.nextInt(10)).join();

const _cadres = [
  'Joindre la famille au {} demain.',
  'Contact : {}.',
  'Son numéro est le {}, à rappeler.',
  'JOINDRE AU\u00A0{}',
  'Contact\u00A0: {}',
  'Mon numéro de portable est {}',
];

final Map<String, String Function()> _variantes = {
  'Suisse mobile': () => '07${_n(1)} ${_n(3)} ${_n(2)} ${_n(2)}',
  'Suisse fixe': () => '022 ${_n(3)} ${_n(2)} ${_n(2)}',
  'Luxembourg': () => '621 ${_n(3)} ${_n(3)}',
  'Allemagne mobile': () => '017${_n(1)} ${_n(7)}',
  'Allemagne fixe': () => '030 ${_n(8)}',
  'Belgique fixe': () => '02 ${_n(3)} ${_n(2)} ${_n(2)}',
  '33 sans plus': () => '33 6 ${_n(2)} ${_n(2)} ${_n(2)} ${_n(2)}',
  '(33) sans plus': () => '(33) 6 ${_n(2)} ${_n(2)} ${_n(2)} ${_n(2)}',
};

void main() {
  for (final variante in _variantes.entries) {
    test('${variante.key} : 0 en clair sur 200', () async {
      var clairs = 0;
      for (var i = 0; i < 200; i++) {
        final numero = variante.value();
        final texte = _cadres[i % _cadres.length].replaceFirst('{}', numero);
        final r = await Ecluse.redact(texte);
        final fin = numero.split(' ').last;
        if (r.maskedText.contains(fin)) clairs++;
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
      expect(clairs, 0);
    });
  }

  test('ce qui n’a pas la forme d’un numéro national reste lisible', () async {
    for (final texte in [
      'Contact : 01 02 2026.',
      'Contact : 12/03/2026 14h30',
      'Contact : 06 250 000 €',
      'Joindre au plus vite les 2 parents.',
      'Joindre au dossier les pièces 12 et 14.',
      'Son numéro est le 2026 0412 8871.',
      'Contact : 621 patients.',
      'Son numéro de chambre est le 214.',
      'Joindre au courrier le devis de 125 000 euros.',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText,
          isNot(contains('[TELEPHONE')),
          reason: texte);
    }
  });
}
