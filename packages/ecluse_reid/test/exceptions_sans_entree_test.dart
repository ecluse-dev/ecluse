import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:ecluse_reid/ecluse_reid.dart';
import 'package:test/test.dart';

/// Test transversal (P2-717, suite de P2-707 et P2-708) : aucune exception
/// levée par le paquet ne recopie l'entrée qui l'a provoquée.
///
/// Pourquoi en plus de `non_fuite_test.dart` : il verrouille les défauts déjà
/// trouvés, un par un. Celui-ci croise chaque fonction publique qui reçoit un
/// quasi-identifiant avec chaque type, chaque niveau et plusieurs formes de
/// valeur portant un marqueur, pour qu'un nouveau refus soit couvert sans y
/// penser.
void main() {
  // Inventés : un mot et un nombre de treize chiffres.
  const mot = 'Zorbalec';
  const nombre = '2849917352468';

  // Les formes qui mènent chacune à une lecture différente (texte, nombre,
  // nombre au-delà de 64 bits, tranches).
  const valeurs = [
    mot,
    nombre,
    '-$nombre',
    '$nombre$nombre',
    '47 $mot',
    '$nombre-$nombre',
    '45-$nombre',
    '$nombre-45',
    '45-$mot',
    '45-49-$mot',
  ];
  const niveaux = [-1, 0, 1, 2, 3, 4, 5];

  /// Tout ce qu'une exception peut porter en clair vers un outil de suivi
  /// d'erreurs.
  String textes(Object e) => [
        '$e',
        if (e is FormatException) '${e.message}\n${e.source}',
        if (e is ArgumentError) '${e.invalidValue}',
      ].join('\n');

  Matcher sansMarqueur() =>
      allOf(isNot(contains(mot)), isNot(contains(nombre)));

  late EcluseReference ref;
  setUpAll(() async {
    ref = EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
    await ref.preload();
  });

  // Le marqueur seul, puis à côté de QI valides : l'estimateur ignore l'âge
  // quand une profession est là, la généralisation le lit alors en premier
  // (constat C1 de P2-706).
  const professionValide =
      Qi(QiType.profession, professionnelDeSante, level: 2);
  const lieuValide = Qi(QiType.lieu, '57672');
  const ageValide = Qi(QiType.age, '47');
  List<List<Qi>> combinaisons(Qi qi) => [
        [qi],
        [qi, qi],
        [
          for (final v in const [professionValide, lieuValide, ageValide])
            if (v.type != qi.type) v,
          qi,
        ],
        for (final v in const [professionValide, lieuValide, ageValide])
          if (v.type != qi.type) [v, qi],
      ];

  // Chaque fonction publique qui reçoit un QI ou une combinaison.
  final fonctions = <String, Object? Function(EcluseReference, List<Qi>)>{
    'estimate': estimate,
    'ReidLoop.assess': (r, q) => ReidLoop(r).assess(q),
    'ReidLoop.suggest': (r, q) => ReidLoop(r).suggest(q),
    'ReidLoop.explain': (r, q) => ReidLoop(r).explain(q),
    'simulateOneStep': (r, q) => simulateOneStep(
        r, q, const ReidEstimate(12, RiskBand.moyen, null, false, [])),
    'nextRung': (r, q) => nextRung(r, q.last),
    'populationForLieu': (r, q) => populationForLieu(r, q.last),
    'depForLieu': (r, q) => depForLieu(r, q.last),
    'parseAgeRange': (_, q) => parseAgeRange(q.last.value),
  };

  for (final MapEntry(key: nom, value: appel) in fonctions.entries) {
    test('$nom : chaque type, niveau et forme de valeur', () {
      var refus = 0;
      for (final type in QiType.values) {
        for (final niveau in niveaux) {
          for (final valeur in valeurs) {
            for (final qis in combinaisons(Qi(type, valeur, level: niveau))) {
              try {
                appel(ref, qis);
              } catch (e) {
                refus++;
                expect(textes(e), sansMarqueur(),
                    reason: '${type.name}, niveau $niveau, forme '
                        '${valeurs.indexOf(valeur)}');
                // Un refus a un motif : jamais une erreur de type ou d'index.
                expect(e, isA<ArgumentError>());
                expect(e, isNot(isA<RangeError>()));
              }
            }
          }
        }
      }
      // Sans refus, rien n'aurait été vérifié.
      expect(refus, greaterThan(0));
    });
  }

  test('evaluateQis : aucune exception, quelle que soit la valeur', () {
    for (final type in QiType.values) {
      for (final niveau in niveaux) {
        for (final valeur in valeurs) {
          for (final qis in combinaisons(Qi(type, valeur, level: niveau))) {
            expect(() => evaluateQis(ref, qis), returnsNormally);
          }
        }
      }
    }
  });

  test('référence non chargée : le motif ne cite ni le QI ni le texte', () {
    final vide = EcluseReference((_) async => const []);
    const texte = 'Mme $mot, pharmacienne à Thionville, 47 ans, $nombre.';
    final appels = <String, Object? Function()>{
      'estimate': () => estimate(vide, const [Qi(QiType.lieu, mot)]),
      'ReidLoop.explain': () =>
          ReidLoop(vide).explain(const [Qi(QiType.lieu, nombre)]),
      'nextRung': () => nextRung(vide, const Qi(QiType.lieu, mot)),
      'qiValueLabel, lieu': () =>
          qiValueLabel(vide, const Qi(QiType.lieu, mot)),
      'qiValueLabel, profession': () =>
          qiValueLabel(vide, const Qi(QiType.profession, nombre)),
      'evaluateQis': () => evaluateQis(vide, const [Qi(QiType.lieu, mot)]),
      'evaluateText': () => evaluateText(vide, texte),
      'extractQis': () => extractQis(vide, texte),
      'extractQisDetailed': () => extractQisDetailed(vide, texte),
      'extractQiSpans': () => extractQiSpans(vide, texte),
      'extractLieu': () => extractLieu(vide, texte),
      'extractLieuAmbigu': () => extractLieuAmbigu(vide, texte),
    };
    for (final MapEntry(key: nom, value: appel) in appels.entries) {
      expect(
        appel,
        throwsA(isA<StateError>().having(textes, 'texte', sansMarqueur())),
        reason: nom,
      );
    }
  });

  group('dates de naissance', () {
    final n = int.parse(nombre);

    test('BirthDate : chaque composante invalide', () {
      for (final (a, m, j) in [
        (-n, 1, 1),
        (1951, n, 1),
        (1951, -n, 1),
        (1951, 1, n),
        (1951, 1, -n),
      ]) {
        expect(
          () => BirthDate(a, m, j),
          throwsA(isA<ArgumentError>().having(textes, 'texte', sansMarqueur())),
        );
      }
    });

    // `ageOn` cite la date de **référence**, fournie par l'application et non
    // tirée du texte : limite écrite (`LIMITES.md` § 7). Le marqueur est donc
    // dans la naissance.
    test('ageOn : naissance après la référence, référence inexistante', () {
      final naissance = BirthDate(n, 1, 1);
      for (final reference in [(2026, 12, 18), (2026, 13, 1), (2026, 2, 30)]) {
        expect(
          () => ageOn(naissance, reference),
          throwsA(isA<ArgumentError>().having(textes, 'texte', sansMarqueur())),
        );
      }
    });
  });
}
