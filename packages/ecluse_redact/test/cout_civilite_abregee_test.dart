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

  // Petite taille en Kio propre à chaque motif (P2-1892) : le grand essai, quatre
  // fois plus long, reste au-dessus de 1 s.
  for (final (unite, kio) in [
    ('12 rue du M. Paul MAS ', 11),
    ('12 rue du M. Paul MAS\n', 13),
    ('Clinique Dr. Claire DUPONT ', 21),
    ('12 rue du M. ', 19),
    ('Foyer M. M. M. M. Paul ', 14),
    ('Clinique Dr. P. P. P. P. ', 16),
  ]) {
    test(
        'Ecluse.redact : croissance linéaire de $kio à ${4 * kio} Kio '
        '(${unite.trim().replaceAll('\n', '⏎')})', () async {
      await Ecluse.redact(rep(unite, 4096));
      await expectCroissanceLineaire(
        (n) => Ecluse.redact(rep(unite, n)),
        n: kio * 1024,
        raison: 'civilité abrégée',
        essais: 2,
      );
    });
  }
}
