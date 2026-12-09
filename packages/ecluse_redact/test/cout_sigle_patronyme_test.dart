import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// Coût du sigle porté comme patronyme (P2-452).
///
/// Pourquoi : « Mme Claire MAS » répété passait de 1 s à 9 s en doublant
/// l'entrée de 256 à 512 Kio (32 s à 1 Mio) depuis P2-439. Le filet
/// `_sigleTouchePar` relançait quatre détecteurs sur TOUT le texte à chaque
/// occurrence : coût quadratique. Le test compare deux tailles (voir
/// `support/cout.dart`), sans borne en millisecondes.
void main() {
  String rep(String unite, int octets) {
    final b = StringBuffer();
    while (b.length < octets) {
      b.write(unite);
    }
    return b.toString().substring(0, octets);
  }

  const detecteur = NameDetector();

  for (final unite in [
    'Mme Claire MAS ',
    'Mme Claire MAS\n',
    'Mme Claire MAS est venue. ',
  ]) {
    test(
        'NameDetector : croissance linéaire de 128 à 512 Kio '
        '(${unite.trim().replaceAll('\n', '⏎')})', () async {
      // Mise en température des tables paresseuses.
      detecteur.detect(rep(unite, 4096));
      await expectCroissanceLineaire(
        (n) => detecteur.detect(rep(unite, n)),
        n: 128 * 1024,
        raison: 'sigle porté comme patronyme',
        essais: 1,
      );
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
