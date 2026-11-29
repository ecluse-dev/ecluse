import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// Fonction interne au paquet : importée par son chemin source.
import 'package:ecluse_redact/src/heuristics/casse.dart';

/// P2-335 : un jour, un mois ou un titre écrit avec sa capitale (« Lundi »,
/// « Mars », « Dr », « Dr. », « Mme », « M. ») ne fait plus basculer un texte
/// en casse ordinaire.
///
/// Pourquoi : `casseDuTexte` lisait ces mots comme des noms propres. Le texte
/// passait en casse ordinaire, les détecteurs des textes sans majuscule ne
/// s'appliquaient plus et un nom écrit en minuscules restait entièrement en
/// clair, sans avertissement (P2-334, `agent/specs/P2-334.md` : 120 documents
/// sur 120 pour chacune de ces cinq formes). Ces mots ne sont pas des noms
/// propres : ils sont neutres pour le seul calcul de la casse, comme un sigle.
///
/// Chemin : `Ecluse.redact` pour les noms, `casseDuTexte` pour la casse.
/// Textes synthétiques, écrits pour ce test.
void main() {
  group('casseDuTexte : jour, mois et titre à capitale sont neutres', () {
    const cas = {
      'jour': 'Rdv avec m. julien chevrier, Lundi à 14h.',
      'mois': 'Rdv avec m. julien chevrier en Mars.',
      'Dr': 'Rdv avec Dr julien chevrier demain.',
      'Dr.': 'Rdv avec Dr. julien chevrier demain.',
      'Mme': 'Rdv avec Mme julie chevrier demain.',
      'M.': 'Rdv avec M. julien chevrier demain.',
    };
    cas.forEach((forme, texte) {
      test('« $forme » : casse de phrase conservée', () {
        expect(casseDuTexte(texte), CasseTexte.minuscules, reason: texte);
      });
    });
  });

  group('casseDuTexte : ce qui reste ordinaire', () {
    test('une commune à capitale (piste B/C de P2-334, non traitée ici)', () {
      expect(casseDuTexte('Rdv avec m. julien chevrier à Dijon lundi.'),
          CasseTexte.ordinaire);
    });
    test('un type d\'établissement à capitale (non traité ici)', () {
      expect(casseDuTexte('Rdv avec julien chevrier au Centre hospitalier.'),
          CasseTexte.ordinaire);
    });
    test('un titre suivi d\'un nom à capitale', () {
      expect(
          casseDuTexte('Rdv avec Dr Chevrier demain.'), CasseTexte.ordinaire);
      expect(
          casseDuTexte('Rdv avec M. Chevrier demain.'), CasseTexte.ordinaire);
    });
    test('un jour accompagné d\'un vrai nom propre', () {
      expect(casseDuTexte('Rdv avec Julien Chevrier Lundi.'),
          CasseTexte.ordinaire);
    });
    test('initiales : « M. J. » reste ordinaire', () {
      expect(casseDuTexte('M. J. est venu.'), CasseTexte.ordinaire);
    });
    test('un mot qui ressemble à un titre sans l\'être (« Dre », « Mmes »)',
        () {
      expect(casseDuTexte('Rdv avec julien chevrier, Dre demain.'),
          CasseTexte.ordinaire);
    });
  });

  group('Ecluse.redact : le nom en minuscules est masqué', () {
    const textes = [
      'Rdv avec m. julien chevrier, Lundi à 14h.',
      'Visite prévue en Mars pour julien chevrier.',
      'Rdv avec Dr julien chevrier demain.',
      'Rdv avec Dr. julien chevrier demain.',
      'Rdv avec Mme julie chevrier demain.',
      'Rdv avec M. julien chevrier demain.',
    ];
    for (final t in textes) {
      test(t, () async {
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains('chevrier')), reason: t);
        expect(r.maskedText, isNot(contains('julien')), reason: t);
        expect(r.maskedText, isNot(contains('julie')), reason: t);
        expect(r.warnings.join(), contains('ne portent pas de majuscule'),
            reason: t);
      });
    }
  });

  group('Ecluse.redact : les formes non traitées restent ouvertes', () {
    test('une commune à capitale : état inchangé, documenté dans LIMITES', () {
      // Piste B/C de P2-334 : décision du mainteneur, pas de cette tâche.
      expect(casseDuTexte('Rdv avec m. julien chevrier à Dijon.'),
          CasseTexte.ordinaire);
    });
  });
}
