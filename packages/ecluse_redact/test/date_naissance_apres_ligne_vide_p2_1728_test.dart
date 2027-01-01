import 'package:ecluse_redact/src/heuristics/date_naissance_detector.dart';
import 'package:test/test.dart';

/// P2-1728 : après une ligne vide, une case sans date, une ligne de blancs ou
/// un intertitre ne doit plus arrêter la colonne de naissance. Données
/// inventées.
void main() {
  const detecteur = DateNaissanceDetector();
  List<String> dates(String t) =>
      [for (final e in detecteur.detect(t)) e.value];

  const apres = ['23/11/1937', '08/01/1941'];

  for (final sep in const ['\t', ';', '|', ',']) {
    final nom = sep == '\t' ? 'tabulation' : sep;
    String r(List<String> c) => '${c.join(sep)}\n';
    final tete = r(['Nom', 'Prénom', 'Date de naissance', 'Chambre']);
    final un = r(['Zorvor', 'Julie', '12/03/1950', '101']);
    final suite = r(['Quelda', 'Hugo', '23/11/1937', '102']) +
        r(['Minvo', 'Emma', '08/01/1941', '103']);

    group('séparateur $nom', () {
      for (final v in const [
        'NC',
        'inconnue',
        '?',
        '1950',
        '04/07/1948 *',
        'date inconnue',
      ]) {
        test('une case « $v » n\'arrête pas la suite', () {
          final t = '$tete$un\n${r(['Tarvo', 'Paul', v, '104'])}$suite';
          expect(dates(t), containsAll(['12/03/1950', ...apres]));
        });
      }

      test('ligne vide juste sous l\'en-tête', () {
        expect(
            dates('$tete\n$un$suite'), containsAll(['12/03/1950', ...apres]));
      });

      test('ligne de blancs', () {
        expect(dates('$tete$un   \n$suite'), containsAll(apres));
      });

      test('intertitre de groupe', () {
        expect(dates('$tete$un\nÉtage 2\n$suite'), containsAll(apres));
        expect(
            dates('$tete$un\nÉtage 2$sep$sep$sep\n$suite'), containsAll(apres));
      });
    });
  }

  const tete = 'Nom;Prénom;Date de naissance;Chambre\n'
      'Zorvor;Julie;12/03/1950;101\n';

  test('second tableau à en-tête : rien', () {
    expect(
        dates('$tete\nRéférence;Objet;Date de visite;Salle\n'
            'REF-1;Lit;05/02/2026;12\n'),
        ['12/03/1950']);
    expect(
        dates('$tete\nVisites\nRéférence;Objet;Date;Salle\n'
            'REF-1;Lit;05/02/2026;12\n'),
        ['12/03/1950']);
  });

  // Une case vide au rang de la naissance ne dit pas si la rangée est un
  // en-tête ou une personne : dans le doute, la suite est masquée.
  test('rangée à case vide au rang : la suite reste masquée (sonde de #2416)',
      () {
    for (final rangee in const [
      'Patient;;Motif',
      'Agent;;Poste',
      'Lit;;Chambre',
      'Total;;Service',
      'Résident;;Salle',
    ]) {
      const csv = 'Nom;Date de naissance;Service\nZorvor;12/03/1950;Lit\n\n';
      expect(dates('$csv$rangee\nQuelda;23/11/1937;Lit\n'),
          ['12/03/1950', '23/11/1937'],
          reason: rangee);
    }
  });

  // « Tours » ou « Laval » sont des communes et des patronymes : sous un CSV à
  // deux colonnes, « Besançon, 05/02/2026 » est donc masqué aussi.
  test('patronyme qui est une grande commune (sonde de #2416)', () {
    const csv = 'Nom,Date de naissance\nZorvor,12/03/1950\n\n';
    for (final nom in const ['Tours', 'TOURS', 'Nice', 'Lyon', 'Paris']) {
      expect(dates('$csv$nom, 23/11/1937\nTarvo,08/01/1941\n'),
          ['12/03/1950', '23/11/1937', '08/01/1941'],
          reason: nom);
      expect(dates('$csv$nom, 23/11/1937\n'), ['12/03/1950', '23/11/1937'],
          reason: nom);
    }
  });

  test('mention d\'absence sur une rangée sans chiffre', () {
    for (final v in const [
      'Date manquante',
      'manquante',
      'absente',
      'non communiqué(e)',
      'Non renseigné(e)',
    ]) {
      expect(dates('$tete\nTarvo;Paul;$v;Lit\nQuelda;Hugo;23/11/1937;102\n'),
          ['12/03/1950', '23/11/1937'],
          reason: v);
    }
  });

  test('une rangée sans date n\'est pas un en-tête (sonde de #2416)', () {
    for (final rangee in const [
      'Lit vacant;Chambre libre;;',
      'Poste vacant;Agent à recruter;;',
      'Total;Résident;;',
      'Salle;Service;;',
      'Nom inconnu;Prénom inconnu;;',
    ]) {
      expect(dates('$tete\n$rangee\nQuelda;Hugo;23/11/1937;102\n'),
          ['12/03/1950', '23/11/1937'],
          reason: rangee);
    }
  });

  test('CSV sans blanc, rangée écrite avec un blanc (sonde de #2416)', () {
    const csv = 'Nom,Date de naissance\nZorvor,12/03/1950\n\n';
    for (final rangee in const [
      'Quelda, 23/11/1937',
      'Quelda Hugo, 23/11/1937',
      'Mme Minvo, 23/11/1937',
    ]) {
      expect(dates('$csv$rangee\n'), ['12/03/1950', '23/11/1937']);
    }
    expect(
        dates('Nom,Prénom,Date de naissance\nZorvor,Julie,12/03/1950\n\n'
            'Quelda, Hugo, 23/11/1937\n'),
        ['12/03/1950', '23/11/1937']);
  });

  test('coût linéaire : intertitres et cases sans date', () {
    final t = tete + 'Quelda;Hugo;04/07/1948;1\n\nÉtage 2\nA;B;NC;2\n' * 3000;
    final sw = Stopwatch()..start();
    expect(detecteur.detect(t), hasLength(3001));
    expect(sw.elapsed, lessThan(const Duration(seconds: 5)));
  });
}
