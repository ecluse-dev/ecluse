import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:test/test.dart';

/// P2-790 (`agent/specs/P2-789.md` § 6) : une lecture d'un nombre dicté n'est
/// relue par tous les détecteurs que si l'un d'eux peut la valider. Les sorties
/// ne changent pas ; seul le nombre de relances baisse. Compteur d'appels, sans
/// chronomètre. Identifiants **synthétiques**, clés calculées.

/// Catalogue qui compte ses recherches. Il sert de compteur de passes du moteur
/// complet : le détecteur de maladies rares n'est jamais lancé par le filtre, et
/// chaque passe sur un texte qui nomme une maladie rare y cherche.
class _CatalogueCompteur extends RareDiseaseCatalog {
  _CatalogueCompteur(super.assets);

  int recherches = 0;

  @override
  Set<int> codesForMention(String mention) {
    recherches++;
    return super.codesForMention(mention);
  }
}

/// Détecteur d'une application : porte exprès un nom que le filtre écarte et
/// rend un type validant sur toute suite de dix chiffres.
class _DetecteurMaison implements Detector {
  int appels = 0;

  @override
  String get name => 'nom';

  @override
  DetectorTier get tier => DetectorTier.pattern;

  @override
  Future<List<DetectedEntity>> detect(NormalizedText text) async {
    appels++;
    return [
      for (final m in RegExp(r'\d{10}').allMatches(text.raw))
        DetectedEntity(
          type: EntityType.nir,
          start: m.start,
          end: m.end,
          value: m[0]!,
          confidence: 0.9,
        ),
    ];
  }
}

String _nir(String corps) {
  final cle = 97 - int.parse(corps) % 97;
  return '$corps${cle.toString().padLeft(2, '0')}';
}

String _luhn(String corps) {
  for (var c = 0; c < 10; c++) {
    if (isLuhnValid('$corps$c')) return '$corps$c';
  }
  throw StateError('aucune clé');
}

String _ibanFr(String bban) {
  final cle = 98 - (BigInt.parse('${bban}152700') % BigInt.from(97)).toInt();
  return 'FR${cle.toString().padLeft(2, '0')}$bban';
}

const _unites = [
  'zéro', 'un', 'deux', 'trois', 'quatre', //
  'cinq', 'six', 'sept', 'huit', 'neuf',
];

String _dicte(String chiffres) =>
    chiffres.split('').map((c) => _unites[int.parse(c)]).join(' ');

void main() {
  const debut = 'Suivie pour maladie de Huntington. Joindre au ';
  // Assez longue pour que les groupes de mots essayés dans le catalogue ne
  // dépendent pas du texte placé avant elle.
  const fin = ' demain matin avant la visite du service puis rappeler le '
      'secrétariat.';
  // Lu de nombreuses façons, jamais valide sans mot-clé.
  const telephone = 'zéro six soixante dix sept quatre vingt dix neuf '
      'soixante douze quatre vingt seize';
  final nir = _nir('1850578006084');

  group('nombre de passes du moteur complet', () {
    late _CatalogueCompteur catalogue;
    setUpAll(() async {
      catalogue = _CatalogueCompteur(
          fileAssets(assetsDir: '../ecluse_reference/assets'));
      await catalogue.load();
    });

    Future<int> recherches(String texte) async {
      catalogue.recherches = 0;
      await Ecluse.redact(texte, maladiesRares: catalogue);
      return catalogue.recherches;
    }

    test('un téléphone dicté sans mot-clé ne relance pas le moteur complet',
        () async {
      final sansNombre = await recherches('${debut}secrétariat$fin');
      expect(sansNombre, greaterThan(0));
      expect(await recherches('$debut$telephone$fin'), sansNombre);
    });

    test('une lecture qui peut être validée est relue en entier', () async {
      final sansNombre = await recherches('${debut}secrétariat$fin');
      expect(await recherches('$debut${_dicte(nir)}$fin'),
          greaterThan(sansNombre));
    });
  });

  group('classement des détecteurs', () {
    final c = Ecluse.filtreNombresDictesPourTest;
    final rpps = _luhn('1000345678');
    final neuf = _luhn('25000001');
    final siren = _luhn('73282932');
    final siret = _luhn('${siren}0001');
    final iban = _ibanFr('30006000011234567890189');
    final nirFaux = '${nir.substring(0, 13)}'
        '${((int.parse(nir.substring(13)) + 1) % 97).toString().padLeft(2, '0')}';
    final numeros = [
      nir,
      nirFaux,
      rpps,
      neuf,
      siren,
      siret,
      iban,
      '${iban.substring(0, 26)}0',
      '0639981234',
      '+33639981234',
    ];
    const libelles = [
      '', 'NIR ', 'numéro de sécurité sociale : ', 'INS ', 'RPPS ', //
      'praticien ', 'FINESS ', 'établissement ', 'SIREN ', 'SIRET ', //
      'ADELI ', 'IBAN ', 'compte ', 'téléphone ', 'Tél. : ', 'portable ', //
      'dossier n° ', 'patient ', 'Mme Lambert ', 'né le ', 'adresse : ',
      'numero de patient ', 'mot de passe : ',
    ];
    final batterie = [
      for (final l in libelles)
        for (final n in numeros)
          for (final suite in ['', ' appelé ce jour.', ' 25000 Besançon'])
            '$l$n$suite',
    ];

    test(
        'un détecteur écarté par le filtre ne produit aucun type validant, un '
        'détecteur réservé au mot-clé ne produit que des types faibles',
        () async {
      final produits = <EntityType>{};
      for (final d in Ecluse.defaultDetectors) {
        final types = <EntityType>{
          for (final t in batterie)
            for (final e in await d.detect(NormalizedText.identity(t))) e.type,
        }.intersection(c.typesValidants);
        produits.addAll(types);
        if (c.nonValidants.contains(d.name)) {
          expect(types, isEmpty,
              reason: 'le détecteur ${d.name} valide un nombre dicté : le '
                  'retirer des détecteurs écartés par le filtre');
        } else if (c.faibles.contains(d.name)) {
          expect(types.difference(c.typesFaibles), isEmpty,
              reason: 'le détecteur ${d.name} valide sans mot-clé');
        }
      }
      // La batterie est probante : chaque type validant y est produit.
      expect(produits, c.typesValidants);
    });

    test('les noms classés existent encore', () {
      final noms = {for (final d in Ecluse.defaultDetectors) d.name};
      // Ajoutés par `Ecluse.redact`, hors de la liste par défaut.
      const ajoutes = {'maladie_rare', 'prenom_insee'};
      expect(c.nonValidants.difference(noms), ajoutes);
      expect(c.faibles.difference(noms), isEmpty);
    });
  });

  test('NIR mi-chiffres, mi-lettres, sans mot-clé : masqué en entier',
      () async {
    final texte = 'Vu ce jour, 1 85 05 78 ${_dicte(nir.substring(7))}, stable.';
    final r = await Ecluse.redact(texte);
    expect(r.entities.map((e) => e.type), contains(EntityType.nir));
    for (final mot in ['85', 'zéro', 'quatre', 'neuf']) {
      expect(r.maskedText, isNot(contains(mot)));
    }
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });

  test('détecteurs fournis par l\'application : aucun filtre', () async {
    final maison = _DetecteurMaison();
    final texte = 'Rappeler ${_dicte('0639981234')} demain.';
    final r = await Ecluse.redact(texte, detectors: [maison]);
    expect(r.maskedText, 'Rappeler [NIR_1] demain.');
    expect(maison.appels, greaterThan(1));
  });
}
