import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-927 : une salutation ou « c'est » ne part pas avec le nom voisin. Le
/// nom, lui, reste masqué. Personnes inventées.
void main() {
  const prenoms = [
    'Marine', 'Julien', 'Nadia', 'Hugo', 'Claire', //
    'Lucien', 'Paul', 'Sophie', 'Thomas', 'Julie',
  ];

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  group('salutation en tête de ligne', () {
    for (final s in ['Coucou', 'Hello', 'Cher', 'Chère', 'Re']) {
      test('« $s » reste lisible, le prénom reste masqué', () async {
        for (final p in prenoms) {
          for (final avant in ['', 'Bien reçu.\n', 'Bien reçu. ']) {
            final sortie = await masque('$avant$s $p,');
            expect(sortie, contains('$s [NOM_'), reason: '$s $p');
            expect(sortie, isNot(contains(p)), reason: '$s $p');
          }
        }
      });
    }

    test('en capitales ou au milieu d\'une phrase, comportement inchangé',
        () async {
      // « CHER » et « RE » sont aussi des patronymes : toujours masqués.
      for (final texte in ['CHER Julien,', 'RE Paul,', 'Voir Re Paul,']) {
        final sortie = await masque(texte);
        expect(sortie, isNot(contains('CHER')), reason: texte);
        expect(sortie, isNot(contains('RE ')), reason: texte);
        expect(sortie, isNot(contains('Re ')), reason: texte);
      }
    });
  });

  group('« c\'est »', () {
    const suites = [
      'le neveu de la directrice.',
      'un collègue.',
      'fait.',
      'très bien.',
      'à revoir.',
    ];

    for (final apostrophe in ["'", '’']) {
      test('n\'est pas repris comme un nom (c${apostrophe}est)', () async {
        final cest = 'c${apostrophe}est';
        for (final p in prenoms.take(8)) {
          for (final suite in suites) {
            final sortie = await masque(
                'Il est parti, $cest $p.\nHugo arrive lundi, $cest $suite');
            expect(sortie, contains(', $cest $suite'), reason: '$p $suite');
            expect(sortie, contains(', $cest [NOM_'), reason: '$p $suite');
            expect(sortie, isNot(contains(p)), reason: '$p $suite');
          }
        }
      });
    }

    test('en minuscules, le prénom seul est masqué', () async {
      // « marine » et « claire », mots courants, restaient déjà en clair ici.
      for (final p in prenoms.where((p) => p != 'Marine' && p != 'Claire')) {
        final sortie = await masque('il est parti, c\'est ${p.toLowerCase()}.');
        expect(sortie, matches(r"^il est parti, c'est \[NOM_\d+\]\.$"),
            reason: p);
      }
    });

    test('un nom suivi de « c\'est » reste masqué', () async {
      final sortie = await masque(
          "dossier suivi, sophie c'est noté.\nsinon c'est à revoir.");
      expect(sortie, isNot(contains('sophie')));
      expect(sortie, contains("sinon c'est à revoir."));
    });
  });
}
