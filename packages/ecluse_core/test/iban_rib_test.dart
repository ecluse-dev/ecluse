// P2-1407 : un RIB français à clé juste partait en clair (131 sur 200,
// P2-1351). Tous les numéros sont fabriqués ici, clé calculée.
import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

const _lettres = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
const _valeurs = '12345678912345678923456789';

/// Banque, guichet, compte et clé d'un RIB fabriqué.
List<String> _rib(Random r, {bool lettre = false, int ecart = 0}) {
  String chiffres(int n) => [for (var i = 0; i < n; i++) r.nextInt(10)].join();
  final banque = chiffres(5), guichet = chiffres(5);
  var compte = chiffres(11);
  if (lettre) {
    compte =
        '${compte.substring(0, 4)}${_lettres[r.nextInt(26)]}${compte.substring(5)}';
  }
  final enChiffres = compte.split('').map((c) {
    final i = _lettres.indexOf(c);
    return i < 0 ? c : _valeurs[i];
  }).join();
  final reste = (89 * int.parse(banque) +
          15 * int.parse(guichet) +
          3 * int.parse(enChiffres)) %
      97;
  var cle = 97 - reste;
  if (ecart != 0) cle = (cle - 1 + ecart) % 97 + 1;
  return [banque, guichet, compte, '$cle'.padLeft(2, '0')];
}

void main() {
  const detecteur = IbanDetector(cartes: true);
  const separateurs = ['', ' ', '-', '  ', '\u00A0', '\u202F', '\t'];

  test('clé juste : lu en entier, collé, à blancs et à tirets', () {
    final r = Random(1407);
    for (var i = 0; i < 700; i++) {
      final rib = _rib(r, lettre: i % 5 == 0).join(separateurs[i % 7]);
      final texte = 'RIB : $rib, merci.';
      final lus = detecteur.detect(texte);
      expect(lus.map((e) => e.value), contains(rib), reason: 'n° $i');
      final e = lus.firstWhere((e) => e.value == rib);
      expect(e.type, EntityType.iban);
      expect(texte.substring(e.start, e.end), rib);
      expect(e.confidence, 1.0);
    }
  });

  test('clé fausse sans libellé : rien', () {
    final r = Random(1407);
    for (var i = 0; i < 200; i++) {
      final rib = _rib(r, ecart: 1 + r.nextInt(96)).join(separateurs[i % 3]);
      expect(detecteur.detect('Reçu : $rib ce matin.'), isEmpty,
          reason: 'n° $i');
    }
  });

  test('pas au milieu d’une suite plus longue, ni sur deux lignes', () {
    final r = Random(7);
    final rib = _rib(r);
    for (final texte in [
      '9${rib.join()}',
      '${rib.join()}9',
      'A${rib.join()}',
      rib.join('\n'),
      // Groupé autrement qu'un RIB.
      '${rib.join()} '.replaceAllMapped(RegExp('.{4}'), (m) => '${m[0]} '),
    ]) {
      expect(detecteur.detect(texte), isEmpty, reason: texte);
    }
  });

  test('sans l’option des coordonnées bancaires, comportement d’avant', () {
    final rib = _rib(Random(3)).join(' ');
    expect(const IbanDetector().detect('RIB $rib'), isEmpty);
  });
}
