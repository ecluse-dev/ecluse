import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1843 : quatre écritures d'une date entière partaient en clair derrière
/// une étiquette ou dans une colonne de naissance (mesure P2-1824).
/// Dates et noms inventés.
void main() {
  const detecteur = DateNaissanceDetector();

  List<String> lues(String texte) =>
      [for (final e in detecteur.detect(texte)) e.value];

  const ecritures = [
    '13 01 33',
    '5 1 33',
    '13/janv/1933',
    '13/janv./33',
    '1er/mars/1933',
    '13 du 01 1933',
    '13 du 1 33',
    '19330113',
    '20141231',
  ];

  for (final d in ecritures) {
    test('« $d » derrière une étiquette et en colonne', () {
      for (final avant in [
        'Mme Zelgof, née le ',
        'DDN : ',
        'Date de naissance : ',
        'Nom;Prénom;Date de naissance;Chambre\nZelgof;Ouandrine;',
      ]) {
        final texte = '$avant$d;A';
        expect(lues(texte), [d], reason: texte);
        final e = detecteur.detect(texte).single;
        expect(texte.substring(e.start, e.end), d);
      }
    });
  }

  test('« ch » suivi d\'un numéro est une chambre : la date reste masquée', () {
    expect(lues('DDN : 13 01 33 ch 12'), ['13 01 33']);
    expect(lues('DDN : 13 01 33 chute'), ['13 01 33']);
  });

  test('inchangés', () {
    for (final texte in [
      'Naissance : 13 01 33 ch',
      'Naissance : 45 12 33',
      'Naissance : 13 14 33',
      'DDN : 19331313',
      'DDN : 19330100',
      'DDN : 18330113',
      'DDN : 193301134',
      'Référence 19330113',
      'Lot 13 01 33',
      'Réunion le 13 du mois',
    ]) {
      expect(lues(texte), isEmpty, reason: texte);
    }
  });
}
