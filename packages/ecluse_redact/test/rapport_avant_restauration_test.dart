import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-432 (audit de sécurité run-1, 7 décembre) : deux voies par lesquelles
/// une valeur réelle sortait là où elle ne devait pas.
///
/// 1. Le rapport des jetons non restaurés était calculé sur le texte **déjà
///    restauré** : une sortie du modèle `[[NOM_1]_3]` devenait
///    `[Nom Factice_3]`, et le rapport portait un `type` contenant la valeur,
///    contre l'invariant de [JetonNonRestaure].
/// 2. Un ajout manuel non secret qui recouvrait entièrement une détection
///    `secret` la remplaçait : le secret, masqué vers le LLM, devenait
///    restaurable localement malgré `restoreSecrets: false`.
///
/// Données synthétiques ; le secret est fabriqué à l'exécution.
final String _secret =
    'ghp_${'aB3dE6gH9jK2mN5pQ8sT1vW4yZ7cF0hJ3kL6' * 2}'.substring(0, 4 + 36);

TableDeCorrespondance _table(Map<String, String> m) =>
    TableDeCorrespondance.depuis(m);

void _sansValeur(List<JetonNonRestaure> rapport, String valeur) {
  for (final j in rapport) {
    expect(j.type, isNot(contains(valeur)));
    expect(j.numero, isNot(contains(valeur)));
    expect(j.toString(), isNot(contains(valeur)));
  }
}

void main() {
  group('1. rapport calculé avant restauration', () {
    test('[[NOM_1]_3] : aucun type ne contient la valeur', () {
      final (texte, rapport) = Ecluse.restoreAvecRapport(
          'Voir [[NOM_1]_3].', _table({'[NOM_1]': 'Nom Factice'}));
      // Le jeton connu est restauré comme avant : le texte rendu ne change pas.
      expect(texte, 'Voir [Nom Factice_3].');
      _sansValeur(rapport, 'Nom Factice');
      _sansValeur(rapport, 'Factice');
    });

    test(
        'valeur restaurée de la forme d\'un jeton sans crochets : '
        'pas signalée', () {
      // Une valeur qui ressemble à `NIR_2` n'est pas un jeton laissé par le
      // modèle : la signaler exposerait sa forme dans le rapport.
      final (texte, rapport) = Ecluse.restoreAvecRapport(
          'Dossier [NOM_1].', _table({'[NOM_1]': 'Réf NIR_2'}));
      expect(texte, 'Dossier Réf NIR_2.');
      expect(rapport, isEmpty);
    });

    test(
        'valeur restaurée de la forme d\'un jeton entre crochets : '
        'pas signalée', () {
      final (texte, rapport) = Ecluse.restoreAvecRapport(
          'Note [NOM_1].', _table({'[NOM_1]': '[CODE_7]'}));
      expect(texte, 'Note [CODE_7].');
      expect(rapport, isEmpty);
    });

    test('valeur collée à un reste de jeton : rien de la valeur', () {
      final (_, rapport) = Ecluse.restoreAvecRapport(
          '[NOM_1]_4] et NOM_[NOM_1]', _table({'[NOM_1]': 'Claire Factice'}));
      _sansValeur(rapport, 'Factice');
    });

    test('comportement inchangé pour les jetons réellement non restaurés', () {
      final (texte, rapport) = Ecluse.restoreAvecRapport(
          '[NOM_1] voit [NOM_9], NOM_1 et [NAME_2].',
          _table({'[NOM_1]': 'Claire Factice'}));
      expect(texte, 'Claire Factice voit [NOM_9], NOM_1 et [NAME_2].');
      expect(rapport, [
        const JetonNonRestaure('NOM', '9'),
        const JetonNonRestaure('NAME', '2'),
        const JetonNonRestaure('NOM', '1'),
      ]);
    });

    test('variante par repli : toujours signalée, sans valeur', () {
      final (texte, rapport) = Ecluse.restoreAvecRapport(
          '[NOM_1.3] arrive.', _table({'[NOM_1]': 'Claire Factice'}));
      expect(texte, 'Claire Factice arrive.');
      expect(rapport, [const JetonNonRestaure('NOM', '1.3', parRepli: true)]);
    });
  });

  group('2. ajout manuel recouvrant un secret', () {
    test('ajout de type nom recouvrant entièrement un secret : refusé',
        () async {
      final t = 'clé $_secret fin';
      final p = await Apercu.propose(t);
      final s = p.entites.firstWhere((e) => e.type == EntityType.secret);
      for (final type in [EntityType.nom, EntityType.email]) {
        await expectLater(
          Apercu.applique(
            p,
            DecisionApercu(ajouts: [AjoutManuel(s.start, s.end, type)]),
            texteAEnvoyer: t,
          ),
          throwsA(isA<ApercuException>()
              .having((e) => e.toString(), 'message', contains('secret'))
              .having((e) => e.toString(), 'sans valeur',
                  isNot(contains(_secret)))),
        );
      }
    });

    test('ajout plus large que le secret : refusé aussi', () async {
      final t = 'clé $_secret fin';
      final p = await Apercu.propose(t);
      await expectLater(
        Apercu.applique(
          p,
          DecisionApercu(ajouts: [AjoutManuel(0, t.length, EntityType.nom)]),
          texteAEnvoyer: t,
        ),
        throwsA(isA<ApercuException>()),
      );
    });

    test('sans ajout : le secret n\'est pas dans la table restaurable',
        () async {
      final t = 'clé $_secret fin';
      final p = await Apercu.propose(t);
      final r =
          await Apercu.applique(p, const DecisionApercu(), texteAEnvoyer: t);
      expect(r.maskedText, isNot(contains(_secret)));
      expect(Ecluse.restore(r.maskedText, r.mapping), isNot(contains(_secret)));
    });

    test('ajout recouvrant une détection non secrète : toujours accepté',
        () async {
      const t = 'Mme Sophie Verdier arrive.';
      final p = await Apercu.propose(t);
      final r = await Apercu.applique(
        p,
        DecisionApercu(ajouts: [AjoutManuel(0, 18, EntityType.nom)]),
        texteAEnvoyer: t,
      );
      expect(r.maskedText, '[NOM_1] arrive.');
    });
  });
}
