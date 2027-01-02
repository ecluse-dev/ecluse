import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1853 : mois et année derrière une étiquette de naissance sont masqués,
/// l'année seule reste lisible (décision du mainteneur). Dates inventées.
void main() {
  const detecteur = DateNaissanceDetector();

  List<String> lues(String texte) =>
      [for (final e in detecteur.detect(texte)) e.value];

  for (final d in [
    'janvier 1933',
    'janv. 1933',
    'Jan 1933',
    'août 2014',
    '01/1933',
    '1/1933',
  ]) {
    test('« $d » derrière une étiquette et en colonne', () {
      for (final avant in [
        'Mme Zelgof, née le ',
        'Mme Zelgof, née en ',
        'Né à Dole en ',
        'DDN : ',
        'Date de naissance : ',
        'Nom;Prénom;Date de naissance;Chambre\nZelgof;Ouandrine;',
        'Naissance;',
      ]) {
        if (avant == 'Naissance;' && d.isEmpty) continue;
        final texte = '$avant$d;A';
        expect(lues(texte), [d], reason: texte);
        final e = detecteur.detect(texte).single;
        expect(texte.substring(e.start, e.end), d);
      }
    });
  }

  test('inchangés', () {
    for (final texte in [
      'Suivi depuis janvier 2024.',
      'Née en 1933.',
      'DDN : 1933',
      'DDN : 13/1933',
      'DDN : 01/33',
      'Réunion de janvier 2024 : compte rendu.',
      'Lot 01/1933',
      'Nom;Entrée le\nZelgof;janvier 2024',
    ]) {
      expect(lues(texte), isEmpty, reason: texte);
    }
  });
}
