import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-648 (mesure P2-635) : un jeton déformé par un séparateur (`[NOM-1]`,
/// `[NOM:1]`, `[NOM#1]`) ou par un crochet tronqué (`[NOM_1`, `NOM_1]`) restait
/// dans le texte sans qu'aucun signal ne le dise (924 et 439 cas « fausse
/// laissée » au banc). Le rapport de `restoreAvecRapport` doit les nommer, par
/// type et numéro seulement, jamais par valeur. Le texte restauré ne change pas
/// (rien n'est deviné : refus explicite plutôt que restauration approximative).
void main() {
  late TableDeCorrespondance carte;
  setUp(() async {
    final r = await Ecluse.redact('Jean Dupont a appelé le 01 99 00 12 34.');
    carte = r.mapping;
  });

  group('séparateur à la place du soulignement : signalé', () {
    for (final sep in ['-', ':', '#']) {
      test('[NOM${sep}1]', () {
        final (texte, jetons) =
            Ecluse.restoreAvecRapport('[NOM${sep}1] a appelé.', carte);
        expect(texte, '[NOM${sep}1] a appelé.');
        expect(jetons, [const JetonNonRestaure('NOM', '1')]);
      });
    }

    test('variante [NOM-1.2]', () {
      final (_, jetons) =
          Ecluse.restoreAvecRapport('[NOM-1.2] a appelé.', carte);
      expect(jetons, [const JetonNonRestaure('NOM', '1.2')]);
    });

    test('libellé composé [DATE_NAISSANCE:1]', () {
      final (_, jetons) =
          Ecluse.restoreAvecRapport('né le [DATE_NAISSANCE:1]', carte);
      expect(jetons, [const JetonNonRestaure('DATE_NAISSANCE', '1')]);
    });
  });

  group('crochet tronqué : signalé', () {
    test('crochet fermant perdu : [NOM_1', () {
      final (texte, jetons) =
          Ecluse.restoreAvecRapport('[NOM_1 a appelé.', carte);
      expect(texte, '[NOM_1 a appelé.');
      expect(jetons, [const JetonNonRestaure('NOM', '1')]);
    });

    test('crochet fermant perdu en fin de texte, avec variante : [NOM_1.2', () {
      final (_, jetons) = Ecluse.restoreAvecRapport('Appel de [NOM_1.2', carte);
      expect(jetons, [const JetonNonRestaure('NOM', '1.2')]);
    });

    test('crochet ouvrant perdu : NOM_1] (déjà signalé, non-régression)', () {
      final (_, jetons) = Ecluse.restoreAvecRapport('NOM_1] a appelé.', carte);
      expect(jetons, [const JetonNonRestaure('NOM', '1')]);
    });
  });

  group('aucun faux positif', () {
    test('jeton correct : restauré, rien à signaler', () {
      final (texte, jetons) =
          Ecluse.restoreAvecRapport('[NOM_1] a appelé.', carte);
      expect(texte, 'Jean Dupont a appelé.');
      expect(jetons, isEmpty);
    });

    test('un jeton correct puis une valeur restaurée ne sont pas signalés', () {
      final (_, jetons) =
          Ecluse.restoreAvecRapport('[NOM_1] puis [TELEPHONE_1] fin', carte);
      expect(jetons, isEmpty);
    });

    test('mots ordinaires entre crochets ou avec tiret : rien', () {
      final (_, jetons) = Ecluse.restoreAvecRapport(
          '[Note-1] et [voir:2] et nom-1 et [nom] et [Annexe 1', carte);
      expect(jetons, isEmpty);
    });

    test(
        'jeton correct d\'une autre personne dans le texte déformé : un seul signal',
        () {
      final (_, jetons) =
          Ecluse.restoreAvecRapport('[NOM#1] et [NOM_1]', carte);
      expect(jetons, [const JetonNonRestaure('NOM', '1')]);
    });
  });

  test('le rapport ne porte jamais de valeur de la table', () {
    final (_, jetons) =
        Ecluse.restoreAvecRapport('[NOM-1] [NOM_1 [TELEPHONE:1]', carte);
    for (final j in jetons) {
      expect('${j.type}${j.numero}', isNot(contains('Dupont')));
      expect('${j.type}${j.numero}', isNot(contains('01 99')));
    }
    expect(jetons.length, 3);
  });
}
