import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1833 : « nés le 03/06/2015 et le 22/10/2018 » laissait les deux dates en
/// clair. Dates inventées.
void main() {
  const detecteur = DateNaissanceDetector();

  List<String> lues(String texte) =>
      [for (final e in detecteur.detect(texte)) e.value];

  test('pluriel et seconde date derrière « et le »', () {
    for (final avant in [
      'Ses enfants, nés le ',
      'Ses filles, nées le ',
      'Enfants né(e)s le ',
      'Enfant(s) né(e) le ',
      'NÉS LE ',
      'Les jumeaux nés à Besançon le ',
    ]) {
      final texte = '${avant}03/06/2015 et le 22/10/2018.';
      expect(lues(texte), ['03/06/2015', '22/10/2018'], reason: texte);
    }
    expect(lues('nées le 3 mars 2015 et le 5 avril 2018'),
        ['3 mars 2015', '5 avril 2018']);
    expect(lues('nés le 03/06/2015\net le 22/10/2018'),
        ['03/06/2015', '22/10/2018']);
  });

  test('aucune seconde date hors du pluriel né', () {
    expect(lues('Réunis le 03/06/2025 et le 22/10/2025.'), isEmpty);
    expect(lues('Les aînés le 03/06/2025 et le 22/10/2025.'), isEmpty);
    expect(lues('Née le 03/06/1940 et le 22/10/2025 admise.'), ['03/06/1940']);
    expect(lues('nés le 03/06/2015. Réunion et le 22/10/2025'), ['03/06/2015']);
  });
}
