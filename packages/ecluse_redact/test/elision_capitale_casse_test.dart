import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// Fonction interne au paquet : importée par son chemin source.
import 'package:ecluse_redact/src/heuristics/casse.dart';

/// P2-333 : une capitale collée à une élision (« l'EHPAD », « d'IME »)
/// ne fait plus basculer un texte en casse ordinaire.
///
/// Pourquoi : `casseDuTexte` lisait « l'EHPAD » comme un mot qui mêle
/// minuscule et capitale non initiale, donc comme un nom propre. Le texte
/// passait en casse ordinaire, les détecteurs des textes sans majuscule ne
/// s'appliquaient plus et un nom écrit en minuscules restait en clair, sans
/// avertissement (P2-332, `agent/specs/P2-332.md` : 240 noms sur 240 pour
/// chaque forme `l'`, `d'`, `qu'`, `jusqu'` devant un sigle). Le mot est
/// désormais jugé sans son élision, comme l'est déjà un sigle neutre.
///
/// Chemin : `Ecluse.redact` pour les noms, `casseDuTexte` pour la casse.
/// Textes synthétiques, écrits pour ce test.
void main() {
  group('casseDuTexte : élision devant un sigle', () {
    for (final apos in ["'", '’']) {
      for (final elision in ['l', 'd', 'qu', 'jusqu']) {
        test('« $elision$apos» + sigle : casse de phrase conservée', () {
          expect(
              casseDuTexte('Rdv avec m. julien chevrier à $elision${apos}EHPAD '
                  'lundi.'),
              CasseTexte.minuscules);
        });
      }
    }
  });

  group('casseDuTexte : ce qui reste ordinaire', () {
    test('élision devant un mot à initiale capitale hors début de phrase', () {
      expect(casseDuTexte("Rdv avec m. julien chevrier à l'Hôpital lundi."),
          CasseTexte.ordinaire);
    });
    test('mot à capitale sans élision', () {
      expect(casseDuTexte('Rdv avec m. julien chevrier à Hôpital lundi.'),
          CasseTexte.ordinaire);
    });
    test('capitale non initiale dans un mot sans élision (« McDonald »)', () {
      expect(casseDuTexte('Rdv avec m. julien chevrier chez McDonald lundi.'),
          CasseTexte.ordinaire);
    });
    test('élision puis capitale interne (« l\'iPhone » : pas un sigle)', () {
      expect(casseDuTexte("Rdv avec m. julien chevrier, l'iPhone lundi."),
          CasseTexte.ordinaire);
    });
    test('élision en début de phrase suivie d\'un mot capitalisé', () {
      expect(casseDuTexte("L'Hôpital a appelé. rdv avec julien chevrier."),
          CasseTexte.minuscules);
    });
  });

  group('Ecluse.redact : le nom en minuscules est masqué', () {
    for (final elision in ['l', 'd', 'qu', 'jusqu']) {
      for (final apos in ["'", '’']) {
        test('« $elision$apos» + sigle', () async {
          final t = 'Rdv avec m. julien chevrier à $elision${apos}EHPAD lundi.';
          final r = await Ecluse.redact(t);
          expect(r.maskedText, isNot(contains('chevrier')), reason: t);
          expect(r.maskedText, isNot(contains('julien')), reason: t);
          expect(r.warnings.join(), contains('ne portent pas de majuscule'),
              reason: t);
        });
      }
    }
  });

  group('coût connu (P2-333)', () {
    test(
        '« l\'EHPAD le mardi » : masqué comme établissement, avec avertissement',
        () async {
      // Avant P2-333, ce texte passait en casse ordinaire et sortait inchangé.
      // Il est maintenant traité comme « 1'EHPAD le mardi » (P2-330) : masqué à
      // tort, mais avec l'avertissement de casse de phrase, et sans fuite de nom.
      // Le corriger est la tâche P2-331, pas celle-ci.
      final r =
          await Ecluse.redact("Ouvrir les consignes dans l'EHPAD le mardi.");
      expect(r.entities, hasLength(1));
      expect(r.warnings.join(), contains('ne portent pas de majuscule'));
    });
  });
}
