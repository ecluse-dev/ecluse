// P2-1856 : « Joindre M. X au … », « Contacts : », « Contact - » et le numéro
// entre parenthèses (sonde de #2522) ; lot, série, facture et commande
// redeviennent lisibles. Numéros tirés au hasard (graine 1856).
import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

final _h = Random(1856);
String _n(int k) => List.generate(k, (_) => _h.nextInt(10)).join();

final List<String Function()> _numeros = [
  () => '07${_n(1)} ${_n(3)} ${_n(2)} ${_n(2)}',
  () => '022 ${_n(3)} ${_n(2)} ${_n(2)}',
  () => '621 ${_n(3)} ${_n(3)}',
  () => '017${_n(1)} ${_n(7)}',
  () => '33 6 ${_n(2)} ${_n(2)} ${_n(2)} ${_n(2)}',
];

const _formes = {
  'Joindre M. X au': [
    'Joindre M. Balzuc au {}, 12 rue des Lilas',
    'Joindre le Dr. Maret au {}',
    'Joignable chez Mme.\u00A0J. Zorvor au {} demain.',
    'JOINDRE ME. NEVRANZ AU {}',
  ],
  'Contacts :': ['Contacts : {}', 'CONTACTS\u00A0: {}.'],
  'Contact -': ['Contact - {}', 'Contact – {}.', 'Contacts — {}'],
  'entre parenthèses': [
    'Contact : ({})',
    'Contacts : ( {} ).',
    'Contact - ({}) le soir',
    'Son numéro est le ({})',
    'Joindre la famille au ({})',
  ],
};

void main() {
  for (final forme in _formes.entries) {
    test('${forme.key} : 0 en clair sur 200', () async {
      var clairs = 0;
      for (var i = 0; i < 200; i++) {
        final numero = _numeros[i % _numeros.length]();
        final cadre = forme.value[i % forme.value.length];
        final texte = cadre.replaceFirst('{}', numero);
        final r = await Ecluse.redact(texte);
        if (r.maskedText.contains(numero.split(' ').last)) clairs++;
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
      expect(clairs, 0);
    });
  }

  test('lot, série, facture, commande : lisibles', () async {
    for (final texte in [
      'Son numéro de lot est le 027 112 233.',
      'Son numéro de série est le 0012345678.',
      'Son numéro de facture est le 000123456.',
      'Son numéro de commande est le 0045128871.',
      'Son NUMÉRO\u00A0DE\u00A0LOT est le 027 112 233.',
      'Le numéro de la facture est 000123456.',
      'Son numéro du lot est 027 112 233.',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte, reason: texte);
    }
  });

  test('derrière un contact, date, année et montant ne sont pas un numéro',
      () async {
    for (final texte in [
      'Contact - 12/03/2026',
      'Contacts : (2026)',
      'Contact - 125 000 €',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText,
          isNot(contains('[TELEPHONE')),
          reason: texte);
    }
  });

  test('numéro de dossier, de portable : toujours masqué', () async {
    for (final texte in [
      'Son numéro de dossier est le 0027 0412 8871.',
      'Son numéro de portable est le 079 230 97 21.',
      'Son numéro de lotissement est le 079 230 97 21.',
      'Numéro de commande : voir. Son numéro est le 079 230 97 21.',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, contains('[TELEPHONE'),
          reason: texte);
    }
  });

  test('sonde : « Joindre M. X, son numéro au travail est le » reste lu',
      () async {
    for (final texte in [
      'Joindre M. Balzuc, son numéro au travail est le 33 6 39 98 48 75',
      'Joindre le Dr. Maret, numéro au cabinet est le 621 955 597',
      'Pour joindre M. Balzuc, le numéro au domicile est le 079 710 49 74.',
      'Joindre J. Zorvor (numéro au foyer est le 621 122 330)',
      'Joindre M. Le Goff, numéro au CHU est le 621 633 875',
      'Joindre M. Balzuc, numéro au standard est le 079 710 49 74',
    ]) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains('[TELEPHONE'), reason: texte);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    }
  });
}
