// P2-1406 : sur une longue suite d'initiales, chaque « m. » faisait relire tout
// le texte qui précède (40 000 « M. » : 12 s, temps quadruplé au doublement).
import 'package:ecluse_redact/src/heuristics/nom_minuscules_detector.dart';
import 'package:test/test.dart';

void main() {
  const detecteur = NomMinusculesDetector();

  test('coût linéaire sur une suite d’initiales', () {
    // 160 000 caractères : environ 12 s avant correction, 0,3 s après.
    final texte = 'M. ' * 53333;
    final montre = Stopwatch()..start();
    detecteur.detect(texte);
    expect(montre.elapsedMilliseconds, lessThan(4000));
  }, timeout: const Timeout(Duration(minutes: 2)));

  // Les gardes réécrites lisent toujours ce qui précède la civilité.
  Iterable<String> lus(String texte) =>
      detecteur.detect(texte).map((e) => e.value);

  test('un nom derrière une civilité est toujours lu', () {
    expect(lus('vu avec m. durand ce matin'), contains('m. durand'));
    expect(lus('vu avec mr.durand ce matin'), contains('mr.durand'));
  });

  test('des mètres ou une adresse restent lisibles', () {
    for (final texte in [
      'à 5 m.environ de la porte',
      'à 5 \u00A0\u202F m.environ de la porte',
      'voir www.mr.durand pour le détail',
      'fichier a_m.durand joint',
    ]) {
      expect(lus(texte), isNot(anyElement(contains('durand'))), reason: texte);
      expect(lus(texte), isNot(anyElement(contains('environ'))), reason: texte);
    }
  });
}
