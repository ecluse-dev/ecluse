import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:test/test.dart';

void main() {
  group('GeoHierarchy (fileAssets, sans device)', () {
    late GeoHierarchy geo;

    setUpAll(() async {
      geo = GeoHierarchy(fileAssets());
      await geo.load();
    });

    test('communeByCode("57672") == Thionville, pmun == 42658', () {
      final commune = geo.communeByCode('57672');
      expect(commune, isNotNull);
      expect(commune!.libelle, 'Thionville');
      expect(commune.pmun, 42658);
    });

    test('communesByName("thionville") non vide', () {
      expect(geo.communesByName('thionville'), isNotEmpty);
    });

    test('regionOfDep + regionLabel : 57 -> Grand Est', () {
      final reg = geo.regionOfDep('57');
      expect(reg, isNotNull);
      expect(geo.regionLabel(reg!), 'Grand Est');
    });

    test('generalize : commune -> dep -> région -> zone -> France', () {
      expect(geo.generalize('57672', 0), 'Thionville');
      expect(geo.generalize('57672', 1), '57');
      expect(geo.generalize('57672', 2), 'Grand Est');
      expect(geo.generalize('57672', 3), 'Est');
      expect(geo.generalize('57672', 4), 'France');
    });

    test('population nulle pour Marseille (arrondissements)', () {
      expect(geo.population('13055'), isNull);
    });

    test('populationOfDep("57") == 1051309 (population totale de la Moselle)',
        () {
      expect(geo.populationOfDep('57'), 1051309);
    });
  });

  group('populationOfRegion (P2-447)', () {
    late GeoHierarchy geo;
    setUpAll(() async {
      geo = GeoHierarchy(fileAssets());
      await geo.load();
    });

    // Totaux recalculés indépendamment (script Python sur le même CSV, somme
    // des `pmun` de chaque département de la région). Quatorze régions.
    const attendues = {
      '01': 384160, // Guadeloupe
      '02': 360630, // Martinique
      '03': 293996, // Guyane
      '04': 889679, // La Réunion
      '24': 2587031, // Centre-Val de Loire
      '27': 2802670, // Bourgogne-Franche-Comté
      '28': 3345842, // Normandie
      '32': 5992194, // Hauts-de-France
      '44': 5563378, // Grand Est
      '52': 3907156, // Pays de la Loire
      '53': 3449370, // Bretagne
      '75': 6150451, // Nouvelle-Aquitaine
      '76': 6124653, // Occitanie
      '94': 355486, // Corse
    };
    // Mayotte, Île-de-France, Auvergne-Rhône-Alpes, PACA : un département
    // (976, 75, 69, 13) a une commune sans population.
    const refusees = ['06', '11', '84', '93'];

    test('les 14 régions complètes rendent la somme de leurs départements', () {
      attendues.forEach((reg, total) {
        expect(geo.populationOfRegion(reg), total, reason: 'région $reg');
      });
    });

    test('la somme égale celle de populationOfDep (cohérence)', () {
      final deps = [
        for (var i = 1; i <= 95; i++) i.toString().padLeft(2, '0'),
        '2A',
        '2B',
        '971',
        '972',
        '973',
        '974',
        '976',
      ];
      for (final reg in attendues.keys) {
        final somme = deps
            .where((d) => geo.regionOfDep(d) == reg)
            .fold<int>(0, (t, d) => t + geo.populationOfDep(d));
        expect(geo.populationOfRegion(reg), somme, reason: 'région $reg');
      }
    });

    test('les 4 régions incomplètes sont refusées, motif fixe', () {
      for (final reg in refusees) {
        expect(
          () => geo.populationOfRegion(reg),
          throwsA(isA<ArgumentError>().having((e) => e.toString(), 'message',
              allOf(contains('incomplète'), isNot(contains(reg))))),
          reason: 'région $reg',
        );
      }
    });

    test('18 régions au total : 14 calculées, 4 refusées', () {
      final regions = {
        for (final dep in [
          for (var i = 1; i <= 95; i++) i.toString().padLeft(2, '0'),
          '2A',
          '2B',
          '971',
          '972',
          '973',
          '974',
          '976',
        ])
          if (geo.regionOfDep(dep) != null) geo.regionOfDep(dep)!,
      };
      expect(regions, hasLength(18));
      expect(regions, {...attendues.keys, ...refusees});
    });

    test('région inconnue : refusée sans la citer', () {
      expect(
        () => geo.populationOfRegion('ZZ'),
        throwsA(isA<ArgumentError>()
            .having((e) => e.toString(), 'message', isNot(contains('ZZ')))),
      );
    });

    test('avant load() : StateError', () {
      expect(() => GeoHierarchy(fileAssets()).populationOfRegion('44'),
          throwsStateError);
    });
  });

  test('accès avant load() lève une StateError', () {
    final geo = GeoHierarchy(fileAssets());
    expect(() => geo.communeByCode('57672'), throwsStateError);
  });
}
