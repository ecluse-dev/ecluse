import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:ecluse_reid/ecluse_reid.dart';
import 'package:test/test.dart';

/// Application explicite des suggestions de généralisation (P2-92, option B
/// de `agent/specs/P2-03.md`). Le moteur ne généralise jamais seul ; quand
/// l'appelant applique, le changement est irréversible, les jetons et la
/// table ne bougent pas, et tout ce qui est douteux est refusé en bloc.
const _texte = 'Mme Sophie Verdier, 74 ans, habite à Thionville. Le Dr Martin, '
    'pneumologue, la suit.';

void main() {
  late EcluseReference ref;
  setUpAll(() async {
    ref = EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
    await ref.preload();
  });

  test('généralisation répétée : pas de bouclage à 104 ans', () async {
    // Mesure P2-93 (#262) : « 104 ans » devenait « 100-104 ans », relu
    // « 104 ans », puis « 100-100-104 ans », etc. Corrigé par P2-102.
    const texte = 'Mme Odile Marchetti, 104 ans, vit à Thionville.';
    var r = await Ecluse.redact(texte, riskReference: ref);
    var tours = 0;
    while (r.risque!.suggestions.isNotEmpty && tours < 10) {
      final retenue = r.risque!.suggestions.first;
      r = appliquerGeneralisations(r, [retenue], reference: ref);
      tours++;
    }
    expect(tours, lessThan(10), reason: r.maskedText);
    expect(r.maskedText, isNot(matches(RegExp(r'\d+-\d+-\d+'))));
  });

  group('préposition devant un département (P2-132)', () {
    Future<RedactResult> lieuGeneralise(String texte) async {
      final r = await Ecluse.redact(texte, riskReference: ref);
      final lieu = r.risque!.suggestions
          .firstWhere((s) => s.candidat.to?.type == QiType.lieu);
      return appliquerGeneralisations(r, [lieu], reference: ref);
    }

    test('« à Rioz » → « dans le département 70 »', () async {
      final g = await lieuGeneralise('Elle a 103 ans et habite à Rioz.');
      expect(g.maskedText, 'Elle a 103 ans et habite dans le département 70.');
    });

    test('« de Rioz » → « du département 70 »', () async {
      final g = await lieuGeneralise('Elle a 103 ans et vient de Rioz.');
      expect(g.maskedText, 'Elle a 103 ans et vient du département 70.');
    });

    test('département relu après réécriture', () async {
      final g = await lieuGeneralise('Elle a 103 ans et habite à Rioz.');
      expect(g.risque!.evaluation.spans.where((s) => s.type == QiType.lieu),
          isNotEmpty);
    });
  });

  group('palier région (P2-448)', () {
    // « département 2A » : bande élevée, la région Corse (2A + 2B) double la
    // population : le candidat département → région est proposé.
    Future<RedactResult> versRegion(String texte) async {
      final r = await Ecluse.redact(texte, riskReference: ref);
      final s = r.risque!.suggestions.firstWhere((s) =>
          s.candidat.to?.type == QiType.lieu && s.candidat.to!.level == 2);
      return appliquerGeneralisations(r, [s], reference: ref);
    }

    test('« à département 2A » → « dans la région Corse »', () async {
      final g = await versRegion('Elle a 103 ans et habite à département 2A.');
      expect(g.maskedText, 'Elle a 103 ans et habite dans la région Corse.');
    });

    test('« de département 2A » → « de la région Corse »', () async {
      final g = await versRegion('Elle a 103 ans et vient de département 2A.');
      expect(g.maskedText, 'Elle a 103 ans et vient de la région Corse.');
    });

    test('« dans le département 2A » → « dans la région Corse »', () async {
      final g =
          await versRegion('Elle a 103 ans et habite dans le département 2A.');
      expect(g.maskedText, 'Elle a 103 ans et habite dans la région Corse.');
    });

    test('« du département 2A » → « de la région Corse »', () async {
      final g = await versRegion('Elle a 103 ans et vient du département 2A.');
      expect(g.maskedText, 'Elle a 103 ans et vient de la région Corse.');
    });

    test('sans préposition : le libellé seul', () async {
      final g = await versRegion('Elle a 103 ans. Lieu : département 2A.');
      expect(g.maskedText, 'Elle a 103 ans. Lieu : région Corse.');
    });

    test('région relue : le rapport recalculé la voit au palier 2', () async {
      final g = await versRegion('Elle a 103 ans et habite à département 2A.');
      final lieux = g.risque!.evaluation.spans
          .where((s) => s.type == QiType.lieu)
          .toList();
      expect(lieux, hasLength(1));
      expect(lieux.single.qi, const Qi(QiType.lieu, '94', level: 2));
      expect(g.risque!.evaluation.statut, EvaluationStatut.evalue);
    });

    test('commune → département → région → France, sans bouclage', () async {
      var r = await Ecluse.redact('Elle a 103 ans et habite à Rioz.',
          riskReference: ref);
      final etapes = <int>[];
      for (var i = 0; i < 8 && r.risque!.suggestions.isNotEmpty; i++) {
        final s = r.risque!.suggestions.firstWhere(
            (s) => s.candidat.to?.type == QiType.lieu,
            orElse: () => r.risque!.suggestions.first);
        if (s.candidat.to?.type == QiType.lieu) {
          etapes.add(s.candidat.to!.level);
        }
        r = appliquerGeneralisations(r, [s], reference: ref);
      }
      expect(etapes.take(2), [1, 2].take(etapes.length));
      expect(r.maskedText, isNot(contains('Rioz')));
    });

    test('Paris, Lyon, Marseille, Mamoudzou : jamais de région proposée',
        () async {
      for (final ville in ['Paris', 'Lyon', 'Marseille', 'Mamoudzou']) {
        final r = await Ecluse.redact('Elle a 103 ans et habite à $ville.',
            riskReference: ref);
        for (final s in r.risque!.suggestions) {
          expect(s.candidat.to?.level, isNot(2), reason: ville);
        }
        expect(r.risque!.evaluation.statut, EvaluationStatut.nonEvaluable,
            reason: ville);
      }
    });
  });

  test('sans rapport de risque : refus explicite', () async {
    final r = await Ecluse.redact(_texte);
    expect(() => appliquerGeneralisations(r, const [], reference: ref),
        throwsA(isA<GeneralisationException>()));
  });

  test('aucune suggestion choisie : résultat inchangé', () async {
    final r = await Ecluse.redact(_texte, riskReference: ref);
    final g = appliquerGeneralisations(r, const [], reference: ref);
    expect(g.maskedText, r.maskedText);
    expect(g.mapping.entrees.toList(), r.mapping.entrees.toList());
  });

  test('la suggestion retenue remplace chaque occurrence du QI', () async {
    final r = await Ecluse.redact(_texte, riskReference: ref);
    final retenue = r.risque!.suggestions.first;
    final g = appliquerGeneralisations(r, [retenue], reference: ref);
    expect(g.maskedText, isNot(r.maskedText));
    expect(g.maskedText, contains(qiValueLabel(ref, retenue.candidat.to!)));
    expect(retenue.positions, isNotEmpty);
    expect(g.risque, isNotNull, reason: 'rapport recalculé');
  });

  test('jetons et table intacts : la restauration reste exacte', () async {
    final r = await Ecluse.redact(_texte, riskReference: ref);
    final retenue = r.risque!.suggestions.first;
    final g = appliquerGeneralisations(r, [retenue], reference: ref);
    expect(g.mapping.entrees.toList(), r.mapping.entrees.toList());
    for (final jeton in r.mapping.jetons) {
      expect(g.maskedText, contains(jeton));
    }
    final restaure = Ecluse.restore(g.maskedText, g.mapping);
    expect(restaure, contains('Sophie Verdier'));
    expect(restaure, contains('Dr Martin'));
  });

  test('suggestion d\'un autre résultat : refus', () async {
    final a = await Ecluse.redact(_texte, riskReference: ref);
    final b = await Ecluse.redact(_texte, riskReference: ref);
    final etrangere = a.risque!.suggestions.first;
    expect(() => appliquerGeneralisations(b, [etrangere], reference: ref),
        throwsA(isA<GeneralisationException>()));
  });

  test('texte masqué modifié depuis le rapport : refus', () async {
    final r = await Ecluse.redact(_texte, riskReference: ref);
    final modifie = RedactResult(
      maskedText: 'Note. ${r.maskedText}',
      mapping: r.mapping,
      entities: r.entities,
      risque: r.risque,
    );
    final retenue = r.risque!.suggestions.first;
    expect(() => appliquerGeneralisations(modifie, [retenue], reference: ref),
        throwsA(isA<GeneralisationException>()));
  });
}
