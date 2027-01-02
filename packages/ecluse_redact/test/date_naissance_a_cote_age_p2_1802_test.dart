// P2-1802 : une date de naissance écrite à côté d'un âge, sans mot de
// naissance ni date de référence, partait en clair. Données inventées.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

List<String> _dates(String texte) => [
      for (final e in const DateNaissanceDetector().detect(texte)) e.value,
    ];

void main() {
  group('une date compatible avec l’âge voisin est masquée', () {
    for (final (forme, date) in [
      ('78 ans, du {d}', '12/03/1948'),
      ('Patiente de 78 ans ({d}).', '12/03/48'),
      ('Résident de 78 ans, {d}.', '12.03.1948'),
      ('Mme Zorvor, 78 ans ({d}), entrée lundi.', '12/03/48'),
      ('M. Zorvor, {d}, 78 ans', '12-03-1948'),
      ('M. Zorvor (78 ans, {d})', '12/03/1948'),
      ('Zorvor, {d} (78 ans)', '12 mars 1948'),
      ('Femme de 78 ans du {d}', '12/03/48'),
      ('H 78 ans {d}', '12/03/1948'),
      ('Enfant Zorvor ({d}), 7 ans', '12/03/2019'),
      ('{d} (78 ans)', '1948-03-12'),
      ('Visite de M. Zorvor, {d}, 78 ans.', '12/03/1948'),
    ]) {
      test(forme, () {
        final texte = forme.replaceAll('{d}', date);
        final trouve = const DateNaissanceDetector().detect(texte);
        expect(trouve.map((e) => e.value), [date]);
        expect(trouve.single.start, texte.indexOf(date));
        expect(trouve.single.end, texte.indexOf(date) + date.length);
      });
    }
  });

  group('rejets', () {
    for (final texte in [
      '3 ans de suivi, 12/03/2024',
      'Opéré à 54 ans (12/03/2002).',
      'Rendez-vous le 12/03/2026, patiente de 78 ans.',
      'Vue le 12/03/2026 (78 ans).',
      'Depuis 10 ans, 12/03/2016.',
      'Garantie 10 ans (12/03/2016).',
      'Bail de 25 ans du 12/03/2001.',
      'Recul de 20 ans (12/03/2006).',
      'Contrat de 3 ans du 12/03/2024.',
      'Convention 3 ans, 12/03/2024.',
      'Formation de 2 ans du 01/09/2025.',
      'Bilan du 12/03/2024, 3 ans.',
      '78 ans. Le 12/03/1948, la maison a été vendue.',
      '78 ans ; 12/03/1948',
      '78 ans (31/02/1948)',
      'Le 14/03/1958, 68 ans.',
      'Mme Zorvor, entrée 04/11/2001, 25 ans.',
      'M. et Mme Zorvor, 12/06/1976, 50 ans.',
      'École Jules Ferry, 19-12-1981, 44 ans.',
      'École Jules Ferry, 44 ans (19-12-1981).',
      'Espace Bébés, 09/07/1997, 29 ans.',
      'Madame la directrice, 12/03/2016, 10 ans.',
    ]) {
      test(texte, () => expect(_dates(texte), isEmpty));
    }
  });

  test('coût linéaire : des milliers d’âges sans date', () {
    final texte = 'Mme Zorvor, 78 ans, ' * 5000;
    final chrono = Stopwatch()..start();
    expect(_dates(texte), isEmpty);
    expect(chrono.elapsed, lessThan(const Duration(seconds: 5)));
  });
}
