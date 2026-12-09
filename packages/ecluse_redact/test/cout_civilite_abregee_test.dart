import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// Coût de l'étape « nom derrière une civilité abrégée » (P2-450). Elle lit
/// la fin de chaque adresse ou établissement résolu et une ligne au plus : le
/// coût reste linéaire sur une entrée répétée (leçon de #793 : une lecture du
/// reste du texte à chaque occurrence donnait un temps quadratique).
void main() {
  String rep(String unite, int octets) {
    final b = StringBuffer();
    while (b.length < octets) {
      b.write(unite);
    }
    return b.toString().substring(0, octets);
  }

  for (final unite in [
    '12 rue du M. Paul MAS ',
    '12 rue du M. Paul MAS\n',
    'Clinique Dr. Claire DUPONT ',
    '12 rue du M. ',
    'Foyer M. M. M. M. Paul ',
    'Clinique Dr. P. P. P. P. ',
  ]) {
    test(
        'Ecluse.redact : croissance linéaire de 32 à 128 Kio '
        '(${unite.trim().replaceAll('\n', '⏎')})', () async {
      await Ecluse.redact(rep(unite, 4096));
      await expectCroissanceLineaire(
        (n) => Ecluse.redact(rep(unite, n)),
        n: 32 * 1024,
        raison: 'civilité abrégée',
        essais: 2,
      );
    });
  }
}
