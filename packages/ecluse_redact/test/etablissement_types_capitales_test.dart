import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-537 : un type écrit en capitales suivi d'un nom fait de mots d'usage
/// (« RÉSIDENCE CHEZ NOUS ») est masqué en entier, comme « Maison de retraite
/// Chez Nous » l'était déjà. Chemin testé : `Ecluse.redact` (ce que reçoit le
/// LLM). Données synthétiques.
void main() {
  const types = [
    'MAISON DE RETRAITE',
    'RÉSIDENCE',
    'RESIDENCE',
    'FOYER',
    'CLINIQUE',
  ];
  const noms = [
    'CHEZ NOUS',
    'AVEC VOUS',
    'CHEZ SOI',
    'LES TILLEULS',
    'HORIZON'
  ];

  group('type en capitales + nom', () {
    for (final t in types) {
      for (final n in noms) {
        test('$t $n', () async {
          final r = await Ecluse.redact('Elle vit à la $t $n depuis 2020.');
          expect(r.maskedText, isNot(contains(n)));
          expect(r.maskedText, contains('depuis 2020'));
        });
      }
    }
  });

  group('emplois génériques laissés en clair', () {
    for (final texte in [
      'Le FOYER FISCAL est déclaré.',
      'Sa RÉSIDENCE PRINCIPALE est à vendre.',
      'La RÉSIDENCE SECONDAIRE est louée.',
      'Une CLINIQUE VÉTÉRINAIRE ouvre.',
      'Le FOYER FISCAL de Pauline Girardot est à Besançon.',
      'La RÉSIDENCE MME FERRANDOU est fermée.',
    ]) {
      test(texte, () {
        expect(const EtablissementDetector(lectureAjoutee: true).detect(texte),
            isEmpty);
      });
    }
  });

  test('le type en capitales ne démarre pas dans un nom de voie', () {
    expect(
        const EtablissementDetector(lectureAjoutee: true)
            .detect('Elle habite 12 rue du FOYER CHEZ NOUS.'),
        isEmpty);
  });

  test('la lecture de main (sans lecture ajoutée) ne change pas', () {
    expect(
        const EtablissementDetector()
            .detect('RÉSIDENCE CHEZ NOUS et FOYER AVEC VOUS'),
        isEmpty);
  });

  test('le nom en capitales s\'arrête devant un mot outil', () {
    final e = const EtablissementDetector(lectureAjoutee: true)
        .detect('CLINIQUE DU PARC À COMPTER DU 12/05');
    expect(e.single.value, 'CLINIQUE DU PARC');
    final f = const EtablissementDetector(lectureAjoutee: true)
        .detect('FOYER AVEC VOUS ET CHEZ SOI');
    expect(f.single.value, 'FOYER AVEC VOUS');
  });

  test('un nom déjà lu n\'est pas relu : un seul établissement', () {
    final e = const EtablissementDetector(lectureAjoutee: true)
        .detect('Résidence Chez Nous');
    expect(e, hasLength(1));
  });
}
