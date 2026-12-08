import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:ecluse_reid/ecluse_reid.dart';
import 'package:test/test.dart';

/// Palier « région » dans l'échelle du lieu (P2-448, T5 de
/// `agent/specs/P2-443.md`) : commune → département → région → France quand
/// la région est calculable (P2-447), commune → département → France sinon.
/// Tout est synthétique.
void main() {
  late EcluseReference ref;
  setUpAll(() async {
    ref = EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
    await ref.preload();
  });

  Qi dep(String code) => Qi(QiType.lieu, code, level: 1);
  Qi region(String code) => Qi(QiType.lieu, code, level: 2);

  group('échelle', () {
    test('département d\'une région calculable → région', () {
      expect(nextRung(ref, dep('25')), region('27')); // Bourgogne-Franche-Comté
      expect(nextRung(ref, dep('57')), region('44')); // Grand Est
      expect(nextRung(ref, dep('35')), region('53')); // Bretagne
    });

    test('Corse : deux départements, une région calculable', () {
      expect(nextRung(ref, dep('2A')), region('94'));
      expect(nextRung(ref, dep('2B')), region('94'));
    });

    test('région incomplète dans les données → France, comme avant', () {
      // 11 Île-de-France (Paris), 84 Auvergne-Rhône-Alpes (Lyon), 93 PACA
      // (Marseille), 06 Mayotte.
      for (final d in ['92', '95', '01', '13', '83', '976']) {
        expect(
            nextRung(ref, dep(d)), const Qi(QiType.lieu, lieuFrance, level: 4),
            reason: d);
      }
    });

    test('région d\'un seul département : pas de palier sans gain', () {
      // La Réunion = 974 : la région a la même population que le département.
      for (final d in ['971', '972', '973', '974']) {
        expect(
            nextRung(ref, dep(d)), const Qi(QiType.lieu, lieuFrance, level: 4),
            reason: d);
      }
    });

    test('commune → département inchangé, région → France', () {
      final thionville = ref.geo.communesByName('Thionville').single;
      expect(nextRung(ref, Qi(QiType.lieu, thionville.code)), dep('57'));
      expect(nextRung(ref, region('44')),
          const Qi(QiType.lieu, lieuFrance, level: 4));
    });

    test('Paris, Lyon, Marseille, Mayotte : aucun palier région', () {
      for (final nom in ['Paris', 'Lyon', 'Marseille', 'Mamoudzou']) {
        for (final c in ref.geo.communesByName(nom)) {
          final qi = Qi(QiType.lieu, c.code);
          final suite = nextRung(ref, qi);
          expect(suite?.level, isNot(2), reason: nom);
          if (suite != null && suite.level == 1) {
            expect(nextRung(ref, suite)?.level, 4, reason: nom);
          }
        }
      }
    });
  });

  group('population et libellé', () {
    test('populationForLieu niveau 2 : somme des départements', () {
      expect(
        populationForLieu(ref, region('27')),
        ref.geo.populationOfRegion('27'),
      );
      expect(populationForLieu(ref, region('27')),
          greaterThan(populationForLieu(ref, dep('25'))));
    });

    test('région incomplète ou niveau 3 : refus, sans code dans le message',
        () {
      for (final r in ['11', '84', '93', '06']) {
        expect(
          () => populationForLieu(ref, region(r)),
          throwsA(isA<ArgumentError>().having(
              (e) => e.message.toString(), 'message', isNot(contains(r)))),
        );
      }
      expect(
          () => populationForLieu(ref, const Qi(QiType.lieu, '44', level: 3)),
          throwsArgumentError);
    });

    test('libellé : « région Bourgogne-Franche-Comté »', () {
      expect(qiValueLabel(ref, region('27')), 'région Bourgogne-Franche-Comté');
      expect(qiValueLabel(ref, region('11')), 'région Île-de-France');
      expect(qiValueLabel(ref, region('04')), 'région La Réunion');
    });
  });

  group('relecture au même palier', () {
    const labels = {
      '84': 'Auvergne-Rhône-Alpes',
      '32': 'Hauts-de-France',
      '93': 'Provence-Alpes-Côte d\'Azur',
      '44': 'Grand Est',
      '76': 'Occitanie',
      '28': 'Normandie',
      '75': 'Nouvelle-Aquitaine',
      '24': 'Centre-Val de Loire',
      '27': 'Bourgogne-Franche-Comté',
      '53': 'Bretagne',
      '52': 'Pays de la Loire',
      '11': 'Île-de-France',
      '94': 'Corse',
    };

    test('chaque région étiquetée se relit comme un lieu de palier 2', () {
      for (final e in labels.entries) {
        final texte = 'Elle habite dans la région ${e.value}.';
        final spans = extractQiSpans(ref, texte).spans;
        expect([for (final s in spans) s.qi], [region(e.key)], reason: e.value);
        expect(spans.single.text, 'région ${e.value}');
        expect(extractLieu(ref, texte), [region(e.key)], reason: e.value);
      }
    });

    test('apostrophe typographique, casse et espaces insécables', () {
      for (final t in [
        'région Provence-Alpes-Côte d’Azur',
        'Région provence-alpes-côte d\'azur',
        'région Corse',
      ]) {
        expect(extractQiSpans(ref, t).spans, hasLength(1), reason: t);
      }
    });

    test('mot isolé, nom partiel ou inconnu : rien n\'est relu', () {
      for (final t in [
        'la région',
        'région Centre',
        'région Atlantide',
        'sa région natale',
        'Bretagne',
        'dans la grande région Bretagnes',
      ]) {
        expect(
            [for (final s in extractQiSpans(ref, t).spans) s.qi]
                .where((q) => q?.level == 2),
            isEmpty,
            reason: t);
      }
    });

    test('F relu sur le texte = F simule, sur au moins 24 départements', () {
      final departements = <String>[
        for (var i = 1; i <= 95; i++) i.toString().padLeft(2, '0'),
        '2A',
        '2B',
      ];
      var compares = 0;
      for (final d in departements) {
        final suite = nextRung(ref, dep(d));
        if (suite == null || suite.level != 2) continue;
        final avant = [const Qi(QiType.age, '103'), dep(d)];
        final simule = estimate(ref, [const Qi(QiType.age, '103'), suite]).f;
        final libelle = qiValueLabel(ref, suite);
        final relu = evaluateText(ref, 'Elle a 103 ans, dans la $libelle.');
        expect(relu.statut, EvaluationStatut.evalue, reason: d);
        expect(relu.estimate!.f, simule, reason: d);
        // Le palier région est moins précis : F ne baisse pas.
        expect(simule, greaterThanOrEqualTo(estimate(ref, avant).f), reason: d);
        compares++;
      }
      expect(compares, greaterThanOrEqualTo(24));
    });

    test('région incomplète relue : non évaluable, jamais « sans lieu »', () {
      final r =
          evaluateText(ref, 'Elle a 103 ans, dans la région Île-de-France.');
      expect(r.statut, EvaluationStatut.nonEvaluable);
    });

    test('chaque palier produit par l\'échelle se relit tel quel', () {
      for (final d in ['25', '57', '2A', '35', '69']) {
        var qi = nextRung(ref, dep(d));
        while (qi != null && qi.level != 4) {
          final relus = extractQiSpans(ref, qiValueLabel(ref, qi)).spans;
          expect([for (final s in relus) s.qi], [qi], reason: d);
          qi = nextRung(ref, qi);
        }
      }
    });
  });
}
