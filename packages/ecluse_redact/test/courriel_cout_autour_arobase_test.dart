import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/src/heuristics/email_detector.dart';
import 'package:test/test.dart';

/// P2-1066 — le détecteur de courriel ne cherche qu'autour des « @ » et des
/// formes déguisées. Il est relu des dizaines de fois sur un même long texte :
/// un balayage complet par appel pesait le quart du masquage (P2-1062).
///
/// P2-1759 : les départs essayés sont comptés, sans horloge (le rapport de
/// temps échouait de quelques centièmes sur une machine chargée). Un balayage
/// qui remplacerait la recherche autour des séparateurs n'en compterait aucun
/// et ferait échouer les cas avec adresse ; un balayage ajouté À CÔTÉ d'elle
/// n'est pas vu par ce test.
void main() {
  const detector = EmailDetector();

  (int, List<DetectedEntity>) essais(String texte) {
    var n = 0;
    final lues =
        EmailDetector.compteLesEssais(() => n++, () => detector.detect(texte));
    return (n, lues);
  }

  const phrase = 'La séance (calme) du matin a été suivie sans incident.\n';

  test('long texte sans adresse : aucun départ essayé', () {
    final (n, lues) = essais(phrase * 2000);
    expect(lues, isEmpty);
    expect(n, 0);
  });

  test('une seule adresse : le nombre d’essais ne dépend pas du texte', () {
    const adresse = 'Écrire à zelie.quorvaux@exemple.fr.\n';
    final (court, luesCourt) = essais('$phrase$adresse');
    final (long, luesLong) = essais('${phrase * 2000}$adresse');
    expect(luesCourt, hasLength(1));
    expect(luesLong, hasLength(1));
    expect(long, court);
    // La partie locale, relue par les deux motifs (texte accentué) : jamais
    // plus de 64 départs chacun (RFC 5321).
    expect(long, inInclusiveRange(1, 128));
  });
}
