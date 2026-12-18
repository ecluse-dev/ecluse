import 'dart:convert';
import 'dart:io' show Directory, FileSystemException, gzip;

import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:test/test.dart';

/// Test transversal (P2-717, suite de P2-707 et P2-708) : aucune exception
/// levée par le paquet ne recopie l'entrée qui l'a provoquée (valeur, code,
/// ligne ou contenu de fichier).
///
/// Pourquoi en plus de `format_asset_test.dart` et `non_fuite_test.dart` : ils
/// verrouillent les défauts déjà trouvés, un par un. Celui-ci place les deux
/// marqueurs à **chaque** endroit où une entrée invalide peut entrer, pour
/// qu'un nouveau lecteur ou un nouveau refus soit couvert sans y penser.
void main() {
  // Inventés : un mot et un nombre de treize chiffres.
  const mot = 'Zorbalec';
  const nombre = '2849917352468';

  /// Tout ce qu'une exception peut porter en clair vers un outil de suivi
  /// d'erreurs. Le champ `source` n'est lu que s'il est une chaîne : celui du
  /// décodeur UTF-8 porte les octets du fichier, jamais affichés par son
  /// `toString` (P2-706, relevé pour information).
  String textes(Object e) => [
        '$e',
        if (e is FormatException) ...[
          e.message,
          if (e.source is String) e.source as String,
        ],
        if (e is ArgumentError) '${e.invalidValue}',
      ].join('\n');

  Matcher refusSansEntree() => throwsA(predicate<Object>(
        (e) => !textes(e).contains(mot) && !textes(e).contains(nombre),
        'une exception qui ne cite pas l\'entrée',
      ));

  List<int> gz(String texte) => gzip.encode(utf8.encode(texte));
  final utf8Invalide = [...utf8.encode('$mot $nombre\n'), 0xff, 0xfe];

  // Un asset JSON : syntaxe, encodage, puis racine d'un autre type.
  final jsonIllisibles = <String, List<int>>{
    'texte libre': utf8.encode('Madame $mot $nombre'),
    'JSON coupé': utf8.encode('{"$mot": $nombre'),
    'JSON suivi d\'un texte': utf8.encode('{} $mot $nombre'),
    'octets hors UTF-8': utf8Invalide,
    'racine liste': utf8.encode('["$mot", $nombre]'),
    'racine chaîne': utf8.encode('"$mot $nombre"'),
    'racine nombre': utf8.encode(nombre),
  };

  // Un asset gzip : ce qui échoue avant la lecture des lignes.
  final gzipIllisibles = <String, List<int>>{
    'pas un gzip': utf8.encode('Madame $mot $nombre'),
    'gzip hors UTF-8': gzip.encode(utf8Invalide),
  };

  // Contenus valides, pour n'abîmer qu'un asset à la fois.
  final valides = <String, List<int>>{
    'geo_communes.csv.gz': gz('COM;DEP;REG;PMUN;NORM;LIBELLE\n'
        '25056;25;27;1000;BESANCON;Besançon\n'),
    'geo_hierarchie.json':
        utf8.encode('{"dep_reg":{"25":"27"},"reg_label":{"27":"BFC"}}'),
    'rarity_medecins.json': utf8.encode('{"labels":{},"by_dep":{}}'),
    'rarity_professions.json': utf8.encode('{}'),
    'age_pyramide.json': utf8.encode('{"40":12}'),
    'first_names.txt.gz': gz('LEA\n'),
    FirstNameFrequencies.assetKey: gz('LEA\t12\n'),
    RareDiseaseCatalog.assetKey: gz('1\tcat\tnom\tmention\n'),
  };

  final chargements = <String, Future<void> Function(EcluseReference)>{
    'geo_communes.csv.gz': (r) => r.geo.load(),
    'geo_hierarchie.json': (r) => r.geo.load(),
    'rarity_medecins.json': (r) => r.rarity.load(),
    'rarity_professions.json': (r) => r.rarity.load(),
    'age_pyramide.json': (r) => r.age.load(),
    'first_names.txt.gz': (r) => r.firstNames.load(),
    FirstNameFrequencies.assetKey: (r) => r.firstNameFrequencies.load(),
    RareDiseaseCatalog.assetKey: (r) => r.rareDiseases.load(),
  };

  // Contenus propres à un asset : chaque champ lu, remplacé par un marqueur.
  final propres = <String, Map<String, List<int>>>{
    'geo_communes.csv.gz': {
      'ligne tronquée': gz('COM\n$mot;$nombre\n'),
      'population en texte': gz('COM\n$nombre;25;27;$mot;X;$mot\n'),
      'population au-delà de 64 bits':
          gz('COM\n$mot;25;27;$nombre$nombre;X;Y\n'),
    },
    'geo_hierarchie.json': {
      'dep_reg en texte': utf8.encode('{"dep_reg":"$mot","reg_label":{}}'),
      'région en nombre':
          utf8.encode('{"dep_reg":{"$mot":$nombre},"reg_label":{}}'),
      'reg_label en liste':
          utf8.encode('{"dep_reg":{},"reg_label":["$mot",$nombre]}'),
      'libellé en nombre':
          utf8.encode('{"dep_reg":{},"reg_label":{"$mot":$nombre}}'),
      'clés absentes': utf8.encode('{"$mot":$nombre}'),
    },
    'rarity_medecins.json': {
      'labels en texte': utf8.encode('{"labels":"$mot","by_dep":{}}'),
      'libellé en nombre':
          utf8.encode('{"labels":{"$mot":$nombre},"by_dep":{}}'),
      'by_dep en nombre': utf8.encode('{"labels":{},"by_dep":$nombre}'),
      'département en texte':
          utf8.encode('{"labels":{},"by_dep":{"$nombre":"$mot"}}'),
      'effectif en texte':
          utf8.encode('{"labels":{},"by_dep":{"$nombre":{"11":"$mot"}}}'),
      'clés absentes': utf8.encode('{"$mot":$nombre}'),
    },
    'rarity_professions.json': {
      'profession en texte': utf8.encode('{"$nombre":"$mot"}'),
      'effectif en texte': utf8.encode('{"$nombre":{"25":"$mot"}}'),
    },
    'age_pyramide.json': {
      'âge en texte': utf8.encode('{"$mot":12}'),
      'âge au-delà de 64 bits': utf8.encode('{"$nombre$nombre":12}'),
      'effectif en texte': utf8.encode('{"40":"$mot $nombre"}'),
    },
    FirstNameFrequencies.assetKey: {
      'sans tabulation': gz('$mot $nombre\n'),
      'effectif en texte': gz('$nombre\t$mot\n'),
      'colonne de trop': gz('$mot\t12\t$nombre\n'),
      'effectif au-delà de 64 bits': gz('$mot\t$nombre$nombre\n'),
    },
    RareDiseaseCatalog.assetKey: {
      'code en texte': gz('$mot\t$nombre\tnom\tmention\n'),
      'colonnes manquantes': gz('$nombre\t$mot\n'),
      'code en double': gz('$nombre\t$mot\tnom\tmention\n' * 2),
      'aucune entité': gz('# $mot $nombre\n'),
    },
  };

  group('asset illisible ou d\'un autre format', () {
    for (final cle in chargements.keys) {
      final contenus = {
        ...(cle.endsWith('.json') ? jsonIllisibles : gzipIllisibles),
        ...?propres[cle],
      };
      for (final MapEntry(key: nom, value: octets) in contenus.entries) {
        test('$cle, $nom', () async {
          final ref =
              EcluseReference((k) async => k == cle ? octets : valides[k]!);
          await expectLater(chargements[cle]!(ref), refusSansEntree());
        });
      }

      test('$cle, témoin : le contenu valide se charge', () async {
        await chargements[cle]!(EcluseReference((k) async => valides[k]!));
      });
    }
  });

  test('asset absent : ni le dossier ni le chemin', () async {
    final racine = Directory.systemTemp.createTempSync('ecluse_p2_717_');
    addTearDown(() => racine.deleteSync(recursive: true));
    final ref =
        EcluseReference(fileAssets(assetsDir: '${racine.path}/$mot-$nombre'));
    for (final MapEntry(key: cle, value: charge) in chargements.entries) {
      await expectLater(charge(ref), refusSansEntree(), reason: cle);
      await expectLater(charge(ref), throwsA(isA<FileSystemException>()),
          reason: cle);
    }
  });

  // Chaque fonction publique qui reçoit une valeur.
  Map<String, Object? Function()> requetes(EcluseReference r, String v) => {
        'communeByCode': () => r.geo.communeByCode(v),
        'communesByName': () => r.geo.communesByName(v),
        'population': () => r.geo.population(v),
        'populationOfDep': () => r.geo.populationOfDep(v),
        'populationOfRegion': () => r.geo.populationOfRegion(v),
        'regionOfDep': () => r.geo.regionOfDep(v),
        'regionLabel': () => r.geo.regionLabel(v),
        for (final niveau in [-1, 0, 1, 2, 3, 4, 5])
          'generalize, niveau $niveau': () => r.geo.generalize(v, niveau),
        'medecinsCount': () => r.rarity.medecinsCount(v, v),
        'specialtyLabel': () => r.rarity.specialtyLabel(v),
        'professionCount': () => r.rarity.professionCount(v, v),
        'countAtAge': () => r.age.countAtAge(int.tryParse(v) ?? -1),
        'shareAtAge': () => r.age.shareAtAge(int.tryParse(v) ?? -1),
        'isKnownFirstName': () => r.firstNames.isKnownFirstName(v),
        'effectif': () => r.firstNameFrequencies.effectif(v),
        'codesForMention': () => r.rareDiseases.codesForMention(v),
        'categoryOf': () => r.rareDiseases.categoryOf(int.tryParse(v) ?? -1),
        'nameOf': () => r.rareDiseases.nameOf(int.tryParse(v) ?? -1),
      };

  group('requête avant chargement', () {
    final ref = EcluseReference((k) async => valides[k]!);
    for (final v in const [mot, nombre]) {
      for (final MapEntry(key: nom, value: appel) in requetes(ref, v).entries) {
        test('$nom, ${v.length} caractères', () {
          expect(appel, refusSansEntree());
        });
      }
    }
  });

  group('valeur inconnue après chargement', () {
    late EcluseReference ref;
    setUpAll(() async {
      ref = EcluseReference(fileAssets());
      await ref.preload();
      await ref.rareDiseases.load();
      await ref.firstNameFrequencies.load();
    });

    for (final v in const [mot, nombre]) {
      test('${v.length} caractères : refus au motif fixe, ou réponse', () {
        final refusees = <String>{};
        for (final MapEntry(key: nom, value: appel)
            in requetes(ref, v).entries) {
          try {
            appel();
          } catch (e) {
            refusees.add(nom);
            expect(textes(e), isNot(contains(v)), reason: nom);
          }
        }
        // Sans ce contrôle, un appel qui ne refuse plus passerait au vert
        // sans que rien n'ait été vérifié.
        expect(refusees, {
          'populationOfDep',
          'populationOfRegion',
          for (final niveau in [-1, 0, 1, 2, 3, 4, 5])
            'generalize, niveau $niveau',
        });
      });
    }
  });
}
