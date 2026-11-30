import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// Fonction interne au paquet : importée par son chemin source.
import 'package:ecluse_redact/src/heuristics/casse.dart';

/// P2-338 : « Me », « Mgr » et « Prof. » (point facultatif) écrits avec leur
/// capitale, suivis d'un mot en minuscules, ne font plus basculer un texte en
/// casse ordinaire (même mécanisme que P2-335 pour « Dr », « Mme », « M. »).
///
/// Pourquoi : `casseDuTexte` lisait ces titres comme des noms propres. Le
/// texte passait en casse ordinaire et un nom écrit en minuscules restait
/// entièrement en clair, sans avertissement (mesuré avant correction, chemin
/// `Ecluse.redact`, 120 documents sur 120 par forme, graines 42 à 44).
///
/// Chemin : `casseDuTexte` pour la casse, `Ecluse.redact` pour les noms.
/// Textes synthétiques, écrits pour ce test.
void main() {
  group('casseDuTexte : « Me », « Mgr », « Prof. » sont neutres', () {
    const cas = {
      'Me': 'Rdv avec Me julien chevrier demain.',
      'Mgr': 'Rdv avec Mgr julien chevrier demain.',
      'Prof.': 'Rdv avec Prof. julien chevrier demain.',
      'Prof': 'Rdv avec Prof julien chevrier demain.',
    };
    cas.forEach((forme, texte) {
      test('« $forme » : casse de phrase conservée', () {
        expect(casseDuTexte(texte), CasseTexte.minuscules, reason: texte);
      });
    });
  });

  group('casseDuTexte : ce qui reste ordinaire', () {
    test('un titre suivi d\'un nom à capitale', () {
      for (final t in [
        'Rdv avec Me Dupont demain.',
        'Rdv avec Mgr Durand demain.',
        'Rdv avec Prof. Durand demain.',
        'Rdv avec M. Chevrier demain.',
      ]) {
        expect(casseDuTexte(t), CasseTexte.ordinaire, reason: t);
      }
    });
    test('« me » pronom en minuscules : pas de capitale, rien ne change', () {
      expect(casseDuTexte('il me dit que julien chevrier vient.'),
          CasseTexte.minuscules);
    });
    test('« Me » seul en fin de texte, sans mot en minuscules après', () {
      expect(
          casseDuTexte('Rdv avec julien chevrier, Me'), CasseTexte.ordinaire);
    });
    test('un mot qui ressemble à un titre sans l\'être', () {
      expect(casseDuTexte('Rdv avec julien chevrier, Mes demain.'),
          CasseTexte.ordinaire);
      expect(casseDuTexte('Rdv avec julien chevrier, Profs demain.'),
          CasseTexte.ordinaire);
    });
    test('un autre mot à capitale garde la casse ordinaire', () {
      expect(casseDuTexte('Rdv avec Me julien chevrier à Dijon.'),
          CasseTexte.ordinaire);
    });
  });

  group('Ecluse.redact : « Prof. » (avec point) : le nom est masqué', () {
    const textes = [
      'Rdv avec Prof. julien chevrier demain.',
      'Rappeler Prof. julien chevrier avant mardi.',
    ];
    for (final t in textes) {
      test(t, () async {
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains('chevrier')), reason: t);
        expect(r.maskedText, isNot(contains('julien')), reason: t);
        expect(r.warnings.join(), contains('ne portent pas de majuscule'),
            reason: t);
      });
    }
  });

  group(
      'Ecluse.redact : « Me », « Mgr », « Prof » : casse rendue, reste ouvert',
      () {
    // Avant P2-338 : texte en casse ordinaire, nom entièrement en clair, sans
    // avertissement. Après : casse de phrase, avertissement, prénom masqué.
    // **Reste ouvert** : le détecteur des noms en minuscules ne connaît ni
    // « me », ni « mgr », ni « prof » sans point comme civilité (liste propre, `nom_minuscules_
    // detector.dart`) ; le patronyme reste en clair (mesuré : 34 à 40 % des
    // caractères du nom, groupe témoin en minuscules compris). Documenté dans
    // `LIMITES.md` § 5.2.4 ; ce test fige l'état pour qu'une correction le
    // fasse changer exprès.
    const textes = [
      'Rdv avec Me julien chevrier demain.',
      'Rdv avec Mgr julien chevrier demain.',
      'Rappeler Prof julien chevrier avant mardi.',
    ];
    for (final t in textes) {
      test(t, () async {
        final r = await Ecluse.redact(t);
        expect(r.warnings.join(), contains('ne portent pas de majuscule'),
            reason: t);
        expect(r.maskedText, isNot(contains('julien')), reason: t);
        expect(r.maskedText, contains('chevrier'), reason: 'reste ouvert: $t');
      });
    }
  });
}
