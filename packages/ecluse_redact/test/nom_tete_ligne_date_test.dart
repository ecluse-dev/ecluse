import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Nom seul en tête de ligne suivi d'une date (P2-531, mesure P2-525) : sur
/// `main`, « Dubois - 04/11/1948 - 78 ans », « DUPONT - 1er mars 1952 » et
/// « de la Fontaine - 02/02/1949 » laissaient le nom en clair alors que la date
/// était masquée. Règle de forme (décision 105, principe 0) : un mot ou une
/// courte chaîne de mots capitalisés en tête de ligne, puis un séparateur, puis
/// une date. Elle sur-masque « Bilan - D - N ans » ; c'est assumé : la fuite
/// d'un nom pèse plus.
///
/// Noms inventés ou génériques, aucune donnée réelle. Chemin : `Ecluse.redact`.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  group('le nom en tête de ligne est masqué', () {
    const noms = [
      'Dubois',
      'DUPONT',
      'Martin-Girard',
      'de la Fontaine',
      'D\'Arbois',
      'Zorglub',
      'ZORGLUB',
      'Van Der Berg',
      'Zorglub Quenelle',
    ];
    const dates = [
      '12/03/1950',
      '1951-07-02',
      '1er mars 1952',
      '12 mars 1950',
    ];
    for (final nom in noms) {
      for (final date in dates) {
        test('$nom - $date', () async {
          final sortie = await masque('$nom - $date - 76 ans');
          for (final mot in nom.split(RegExp('[ \'-]'))) {
            if (mot.length < 3 || const {'de', 'la', 'Van'}.contains(mot)) {
              continue;
            }
            expect(sortie, isNot(contains(mot)), reason: sortie);
          }
        });
      }
    }
    test('sur la deuxième ligne d\'un texte', () async {
      final sortie = await masque('Liste\nDubois - 04/11/1948\nBernard');
      expect(sortie, isNot(contains('Dubois')), reason: sortie);
    });
  });

  group('rien n\'est démasqué : une donnée voisine reste masquée', () {
    final cas = <(String, List<String>)>[
      (
        'Zorglub Quenelle - 12/03/1950 - 76 ans - suivi à l\'EHPAD Les Lilas, '
            '25000 Besançon',
        ['Zorglub', 'Quenelle', 'Lilas', '25000']
      ),
      (
        'Dubois - 04/11/1948 - 78 ans. Fille : Marie Lambert, '
            'tel 06 12 34 56 78',
        ['Dubois', 'Lambert', '06 12 34 56 78']
      ),
      (
        'DUPONT - 1er mars 1952 - 74 ans - Résidence Les Tilleuls 70000 Vesoul',
        ['DUPONT', 'Tilleuls', '70000']
      ),
      (
        'Martin-Girard - 1951-07-02 - 75 ans - frère : Paul Girard',
        ['Martin', 'Girard']
      ),
      (
        'de la Fontaine - 02/02/1949 - 77 ans - hébergée au foyer Soleil',
        ['Fontaine']
      ),
    ];
    for (final (texte, donnees) in cas) {
      test(texte, () async {
        final sortie = await masque(texte);
        for (final d in donnees) {
          expect(sortie, isNot(contains(d)), reason: sortie);
        }
      });
    }
  });

  group('un identifiant suivi d\'une date n\'est pas un nom', () {
    test('IBAN précédé d\'un libellé, puis une date', () async {
      final r = await Ecluse.redact(
          'Compte FR5809878768581350534941960, 11.12.2026 noté au dossier.');
      expect(r.mapping.jetons.where((j) => j.startsWith('[IBAN')), isNotEmpty,
          reason: r.maskedText);
      expect(r.mapping.jetons.where((j) => j.startsWith('[NOM')), isEmpty,
          reason: r.maskedText);
    });
  });

  group('mots écartés par les listes existantes', () {
    for (final t in [
      'Lundi - 12/03/2016 - 10 ans',
      'Mars - 12/03/2016',
      'Besançon - 12/03/2016',
    ]) {
      test(t, () async {
        final sortie = await masque(t);
        final mot = t.split(' ').first;
        expect(sortie, contains(mot), reason: sortie);
      });
    }
    test('pas de date : la règle ne s\'exerce pas', () async {
      const t = 'Dubois - suivi régulier';
      expect(await masque(t), t);
    });
    test('l\'ancienne sortie reste : deux noms sur deux lignes', () async {
      final sortie = await masque('Bernard - 12/03/1950\nLambert - 14/05/1960');
      expect(sortie, isNot(contains('Bernard')));
      expect(sortie, isNot(contains('Lambert')));
    });
  });
}
