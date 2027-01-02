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

  test('derrière un lieu, la date entière gagne sur « mois année »', () {
    const communes = [
      'Dole', 'Paris', 'Besançon', 'Lons-le-Saunier', 'Saint Claude', //
      'Vesoul', 'Gray', 'Arbois',
    ];
    const dates = [
      '12 mars 1933', '1er mars 1933', 'premier mai 1950', '3 mai 1950', //
      '7 juil. 1929', 'douze mars 1933', 'vingt et un mars 1933', //
      '12 MARS 1933', '12\u00a0mars 1933', '12  mars 1933', '12\tmars 1933',
    ];
    for (final commune in communes) {
      for (final lien in ['né à $commune le ', 'née à $commune ']) {
        for (final date in dates) {
          final texte = '$lien$date, chambre 4.';
          expect(lues(texte), [date], reason: texte);
        }
      }
    }
  });

  test('les autres lieux de la sonde', () {
    for (final (avant, date) in [
      ('né aux Rousses le ', '7 juil. 1929'),
      ('né au CHU le ', '12 mars 1933'),
      ('NÉ À DOLE LE ', '12 MARS 1933'),
      ('né à Dole en ', 'douze mars 1950'),
      ('Mme Zorvor, née à Dole le ', '12 mars 1933'),
    ]) {
      expect(lues('$avant$date'), [date], reason: '$avant$date');
    }
  });

  test('les longues suites de blancs restent linéaires', () async {
    final chrono = Stopwatch()..start();
    for (final blanc in ['\t', ' ']) {
      final b = blanc * 20000;
      const DateNaissanceDetector().detect('né en${b}x${b}janvier 1933');
      const DateNaissanceDetector().detect('12$b/$b janvier 1933');
    }
    // Avant la correction : plusieurs minutes.
    expect(chrono.elapsed, lessThan(const Duration(seconds: 20)));
  });

  test('un mois et une année plus loin ne remplacent pas la date complète', () {
    for (final date in ['12031933', '19330312', '12-mars-1933', '12/03/1933']) {
      for (final suite in [
        ' en mars 2024',
        ' le 03/2024',
        ' entrée mars 2024',
        ' (mars 2024)',
        ';03/2024',
        ' | 03/2024',
      ]) {
        for (final lieu in ['à Dole', 'à Saint-Claude', 'au Maroc']) {
          expect(lues('née $lieu $date$suite.'), [date], reason: '$date$suite');
        }
      }
    }
  });
}
