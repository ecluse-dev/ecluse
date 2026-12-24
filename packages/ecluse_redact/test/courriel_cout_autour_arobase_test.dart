import 'package:ecluse_redact/src/heuristics/email_detector.dart';
import 'package:test/test.dart';

/// P2-1066 — le détecteur de courriel ne cherche qu'autour des « @ » et des
/// formes déguisées. Il est relu des dizaines de fois sur un même long texte :
/// un balayage complet par appel pesait le quart du masquage (P2-1062).
void main() {
  const detector = EmailDetector();

  /// Le motif de balayage complet, comme étalon : le seuil est un rapport de
  /// temps, pour ne pas dépendre de la charge de la machine.
  final balayage = RegExp(
    r'[\p{L}0-9_%+-][\p{L}\p{M}0-9._%+-]{0,63}'
    r'(?:@|[ \t]*[\[(][ \t]*(?:[Aa][Tt]|[Aa][Rr][Oo][Bb][Aa][Ss][Ee])'
    r'[ \t]*[\])][ \t]*)'
    r'(?:[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?\.)+[A-Za-z]{2,}',
    unicode: true,
  );

  int meilleurTemps(void Function() passe) {
    var meilleur = 1 << 62;
    for (var i = 0; i < 5; i++) {
      final chrono = Stopwatch()..start();
      passe();
      final t = chrono.elapsedMicroseconds;
      if (t < meilleur) meilleur = t;
    }
    return meilleur;
  }

  void coutBorne(String texte, int attendues) {
    expect(detector.detect(texte), hasLength(attendues));
    final etalon = meilleurTemps(() => balayage.allMatches(texte).length);
    final mesure = meilleurTemps(() => detector.detect(texte));
    expect(mesure * 4, lessThan(etalon),
        reason: 'détecteur $mesure µs, balayage complet $etalon µs');
  }

  const phrase = 'La séance (calme) du matin a été suivie sans incident.\n';

  test('long texte sans adresse : bien moins cher qu\'un balayage', () {
    coutBorne(phrase * 2000, 0);
  });

  test('long texte avec une seule adresse : même borne', () {
    coutBorne('${phrase * 2000}Écrire à zelie.quorvaux@exemple.fr.\n', 1);
  });
}
