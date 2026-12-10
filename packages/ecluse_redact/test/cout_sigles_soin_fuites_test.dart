import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// Coût des lectures ajoutées par P2-462 (espaces insécables autour du sigle et
/// dans les guillemets, mot outil devant le sigle) : croissance linéaire sur
/// une entrée répétée.
void main() {
  String rep(String unite, int octets) {
    final b = StringBuffer();
    while (b.length < octets) {
      b.write(unite);
    }
    return b.toString().substring(0, octets);
  }

  const detecteur = EtablissementDetector();
  for (final unite in [
    'suivi au CMP « Les Tilleuls » ',
    'suivi au HAD Vesoul ',
    'Au CMP de Lure, ',
    'Rendez-vous SSR Vesoul. ',
    'HAD     ',
  ]) {
    test('croissance linéaire de 32 à 128 Kio (${unite.trim()})', () async {
      detecteur.detect(rep(unite, 4096));
      await expectCroissanceLineaire(
        (n) => detecteur.detect(rep(unite, n)),
        n: 32 * 1024,
        raison: 'sigles du soin',
        essais: 2,
      );
    });
  }
}
