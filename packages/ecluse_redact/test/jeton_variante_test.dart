import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:test/test.dart';

/// Format de jeton « même numéro + variante » (P2-400, spec P2-399, décisions
/// 59 et 60). Chemin mesuré : `Ecluse.redact` puis `Ecluse.restore` /
/// `restoreAvecRapport`. Textes synthétiques.
void main() {
  group('numérotation', () {
    test('première écriture [NOM_1], deuxième [NOM_1.2], troisième [NOM_1.3]',
        () async {
      const texte = 'Mme Sophie Verdier arrive. Mme Verdier part. '
          'Sophie Verdier revient.';
      final r = await Ecluse.redact(texte);
      expect(
          r.maskedText, '[NOM_1] arrive. [NOM_1.2] part. [NOM_1.3] revient.');
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });

    test('même surface répétée : même jeton', () async {
      const texte = 'Mme Verdier arrive. Mme Verdier part.';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, '[NOM_1] arrive. [NOM_1] part.');
      expect(r.mapping.length, 1);
    });

    test('deux surfaces qui diffèrent d\'un caractère : deux jetons', () async {
      const texte = 'VERDIER Sophie arrive. Verdier Sophie part.';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains('[NOM_1]'));
      expect(r.maskedText, contains('[NOM_1.2]'));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });

    test('deux personnes : [NOM_2] ; un couple : [NOM_1] et [NOM_2]', () async {
      final a = await Ecluse.redact('Mme Sophie Loyer. Mme Laure Loyer.');
      expect(a.maskedText, '[NOM_1]. [NOM_2].');
      final b = await Ecluse.redact('M. Chevrier et Mme Chevrier sont venus.');
      expect(b.maskedText, '[NOM_1] et [NOM_2] sont venus.');
    });

    test('un autre type n\'a jamais de variante', () async {
      final r = await Ecluse.redact(
          'Tél 06 12 34 56 78. Puis 06 12 34 56 78. Puis 06.12.34.56.78.');
      expect(RegExp(r'_\d+\.\d+\]').hasMatch(r.maskedText), isFalse,
          reason: r.maskedText);
    });

    test('dossier à deux documents : la variante est celle du document',
        () async {
      final d = Dossier(regle: RegleNoms.inclusion);
      await Ecluse.redact('Mme Sophie Verdier arrive.', dossier: d);
      final r2 = await Ecluse.redact('Mme Verdier rappelle.', dossier: d);
      final r3 = await Ecluse.redact('Mme Verdier rappelle.', dossier: d);
      expect(r2.maskedText, '[NOM_1.2] rappelle.');
      expect(r3.maskedText, '[NOM_1.2] rappelle.');
      expect(r2.mapping.entrees, [('[NOM_1.2]', 'Mme Verdier')]);
    });

    test('règle identiteComplete : l\'écriture identique garde son jeton',
        () async {
      final d = Dossier();
      await Ecluse.redact('Mme Sophie Verdier arrive.', dossier: d);
      final r = await Ecluse.redact('Mme Sophie Verdier rappelle.', dossier: d);
      expect(r.maskedText, '[NOM_1] rappelle.');
      final r2 = await Ecluse.redact('VERDIER Sophie rappelle.', dossier: d);
      expect(r2.maskedText, '[NOM_1.2] rappelle.');
    });
  });

  group('restauration', () {
    final table = TableDeCorrespondance.depuis({
      '[NOM_1]': 'VERDIER, Sophie',
      '[NOM_1.2]': 'Mme VERDIER',
      '[NOM_2]': 'Hugo Roux',
      '[NOM_12]': 'Léa Petit',
      '[NOM_1.20]': 'Z',
    });

    test('jeton connu', () {
      expect(Ecluse.restore('[NOM_1.2] et [NOM_1]', table),
          'Mme VERDIER et VERDIER, Sophie');
    });

    test('[NOM_1.2] n\'est pris ni pour [NOM_1], ni [NOM_12], ni [NOM_1.20]',
        () {
      expect(Ecluse.restore('[NOM_1.2]', table), 'Mme VERDIER');
      expect(Ecluse.restore('[NOM_12]', table), 'Léa Petit');
      expect(Ecluse.restore('[NOM_1.20]', table), 'Z');
      expect(Ecluse.restore('[NOM_1]', table), 'VERDIER, Sophie');
    });

    test('tolérance conservée : casse, blancs, échappement Markdown', () {
      expect(Ecluse.restore('[nom_1.2]', table), 'Mme VERDIER');
      expect(Ecluse.restore('[ NOM_1.2 ]', table), 'Mme VERDIER');
      expect(Ecluse.restore(r'\[NOM\_1.2\]', table), 'Mme VERDIER');
    });

    test(
        'variante inconnue dont la base est connue : valeur de la base + '
        'signalement par repli', () {
      final (texte, rapport) =
          Ecluse.restoreAvecRapport('Voir [NOM_1.3] et [NOM_2].', table);
      expect(texte, 'Voir VERDIER, Sophie et Hugo Roux.');
      expect(rapport, [const JetonNonRestaure('NOM', '1.3', parRepli: true)]);
      expect(rapport.single.toString(), 'NOM_1.3');
    });

    test('variante inconnue sans base : jeton laissé et signalé', () {
      final (texte, rapport) =
          Ecluse.restoreAvecRapport('Voir [NOM_7.2].', table);
      expect(texte, 'Voir [NOM_7.2].');
      expect(rapport, [const JetonNonRestaure('NOM', '7.2')]);
    });

    for (final jeton in ['[NOM_1.1]', '[NOM_1.02]']) {
      test('$jeton : variante inconnue, repli par la base et signalement', () {
        final (texte, rapport) = Ecluse.restoreAvecRapport(jeton, table);
        expect(texte, 'VERDIER, Sophie');
        expect(rapport.single.parRepli, isTrue);
      });
    }

    test('[ADRESSE_1.2] : jamais de repli, laissé et signalé', () {
      final t =
          TableDeCorrespondance.depuis({'[ADRESSE_1]': '12 rue des Lilas'});
      final (texte, rapport) = Ecluse.restoreAvecRapport('[ADRESSE_1.2]', t);
      expect(texte, '[ADRESSE_1.2]');
      expect(rapport, [const JetonNonRestaure('ADRESSE', '1.2')]);
    });

    test('espace autour du point : non toléré, laissé et signalé', () {
      for (final jeton in ['[NOM_1. 2]', '[NOM_1 .2]']) {
        final (texte, rapport) = Ecluse.restoreAvecRapport(jeton, table);
        expect(texte, jeton);
        expect(rapport, hasLength(1), reason: jeton);
        expect(rapport.single.parRepli, isFalse);
      }
    });

    test('variante sans crochets : signalée', () {
      final (_, rapport) = Ecluse.restoreAvecRapport('voir NOM_1.5 ici', table);
      expect(rapport, [const JetonNonRestaure('NOM', '1.5')]);
    });

    test(
        'voie séquentielle : une valeur contenant [NOM_1.3] n\'est pas '
        'réinterprétée', () {
      final t = TableDeCorrespondance.depuis({
        '[NOM_1]': 'Sophie [NOM_1.3]',
        '[NOM_2]': 'Hugo',
      });
      final (texte, rapport) =
          Ecluse.restoreAvecRapport('[NOM_2] puis [NOM_1.3] puis [NOM_1]', t);
      expect(texte, 'Hugo puis Sophie [NOM_1.3] puis Sophie [NOM_1.3]');
      expect(rapport.where((j) => j.parRepli), hasLength(1));
    });

    test('aucun jeton à variante laissé sans signalement', () {
      for (final jeton in ['[NOM_9.3]', '[NOM_1.1]', '[ADRESSE_1.2]']) {
        final (texte, rapport) = Ecluse.restoreAvecRapport('x $jeton y', table);
        final signale = rapport.isNotEmpty;
        final reste = texte.contains(jeton);
        expect(!reste || signale, isTrue, reason: jeton);
      }
    });
  });

  group('jetons littéraux dans le texte d\'origine', () {
    for (final litteral in ['[NOM_1]', '[NOM_1.2]', '[NOM_3.2]']) {
      test('$litteral n\'est égal à aucun jeton émis', () async {
        final texte = 'Brouillon : « $litteral ». Mme Sophie Verdier arrive. '
            'Mme Verdier part. M. Hugo Roux aussi.';
        final r = await Ecluse.redact(texte);
        // Le littéral est masqué par un jeton neuf dont la valeur est le
        // littéral (P2-400, reprise 1) : un jeton émis peut porter le même
        // nom que lui sans qu'ils se confondent.
        expect(r.mapping['[LITTERAL_1]'], litteral);
        expect(r.maskedText, startsWith('Brouillon : « [LITTERAL_1] ».'));
        // Le littéral du texte n'est restauré par la valeur de personne.
        final restaure = Ecluse.restore(r.maskedText, r.mapping);
        expect(restaure, texte);
      });
    }

    test(
        'un littéral déjà attribué dans un dossier : protégé, restauré à '
        'l\'identique', () async {
      final d = Dossier();
      await Ecluse.redact('Mme Sophie Verdier arrive. Mme Verdier part.',
          dossier: d);
      const texte = 'Rappel : [NOM_1.2] a écrit.';
      final r = await Ecluse.redact(texte, dossier: d);
      expect(r.maskedText, 'Rappel : [LITTERAL_1] a écrit.');
      expect(d.restore(r.maskedText), texte);
      expect(r.warnings.any((w) => w.contains('NOM_1.2')), isFalse);
    });
  });

  group('aperçu', () {
    late EcluseReference ref;
    setUpAll(() async {
      ref =
          EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
      await ref.preload();
    });
    const texte = 'Mme Sophie Verdier arrive. Mme Verdier part. '
        'Sophie Verdier revient.';

    test('Apercu.risque puis applique = applique seul (numéros de variante)',
        () async {
      final seul = Dossier();
      final avec = Dossier();
      final p1 = await Apercu.propose(texte, dossier: seul);
      final r1 = await Apercu.applique(p1, const DecisionApercu(),
          texteAEnvoyer: texte, dossier: seul);
      final p2 = await Apercu.propose(texte, dossier: avec);
      await Apercu.risque(p2, riskReference: ref, dossier: avec);
      await Apercu.risque(p2, riskReference: ref, dossier: avec);
      final r2 = await Apercu.applique(p2, const DecisionApercu(),
          texteAEnvoyer: texte, dossier: avec);
      expect(r2.maskedText, r1.maskedText);
      expect(r2.maskedText, contains('[NOM_1.3]'));
    });

    test('refuser la première mention déplace [NOM_1] sur la suivante',
        () async {
      final p = await Apercu.propose(texte);
      final premiere =
          p.entites.firstWhere((e) => e.type.name == 'nom' && e.start == 0);
      final r = await Apercu.applique(
          p, DecisionApercu(refusees: {premiere.id}),
          texteAEnvoyer: texte);
      expect(r.maskedText, contains('[NOM_1]'));
      expect(r.maskedText, isNot(contains('[NOM_1.3]')));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  });

  group('fuites', () {
    test('toString du rapport et de la table : jamais une valeur', () async {
      final r = await Ecluse.redact('Mme Sophie Verdier. Mme Verdier.');
      expect(r.mapping.toString(), isNot(contains('Verdier')));
      final (_, rapport) = Ecluse.restoreAvecRapport('[NOM_1.9]', r.mapping);
      expect(rapport.single.toString(), isNot(contains('Verdier')));
      expect(rapport.single.toString(), 'NOM_1.9');
    });
  });

  group('voisins (décision 41) : seule la variante change', () {
    const textes = [
      'Mme Sophie Verdier, 12 rue des Lilas 25000 Besançon. Mme Verdier '
          'rappelle.',
      'Dr Nadia Costa (EHPAD Les Tilleuls) puis Costa, tél 06 12 34 56 78.',
      'M. Hugo Roux, hugo.roux@example.org. Roux confirme avec Mme Durand.',
      'Pr Nadia Costa, 25000 Besançon. Le Pr Costa et M. Jean Dupont.',
      'Dubreuil Thomas (né le 12/03/1950). Thomas Dubreuil, 70000 Vesoul.',
    ];
    for (final texte in textes) {
      test(texte.substring(0, 24), () async {
        final r = await Ecluse.redact(texte);
        final sansVariante =
            r.maskedText.replaceAll(RegExp(r'\.\d+(?=\])'), '');
        // Aucune donnée voisine en clair.
        for (final v in [
          'Verdier',
          'Lilas',
          'Besançon',
          'Costa',
          'Roux',
          'Durand',
          'Dubreuil',
          'Dupont',
          '06 12',
          'example.org',
          '1950',
          'Vesoul'
        ]) {
          expect(r.maskedText, isNot(contains(v)),
              reason: '$v : ${r.maskedText}');
        }
        expect(sansVariante, isNotEmpty);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });
}
