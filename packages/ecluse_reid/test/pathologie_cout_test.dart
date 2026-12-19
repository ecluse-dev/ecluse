import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:ecluse_reid/ecluse_reid.dart';
import 'package:test/test.dart';

/// Catalogue qui compte les clés cherchées : une par groupe de mots essayé et
/// absent de la table maison. Compteur d'opérations, donc sans durée ni machine.
class _CatalogueCompteur extends RareDiseaseCatalog {
  _CatalogueCompteur(super.assets);

  int recherches = 0;

  @override
  Set<int> codesForMention(String mention) {
    recherches++;
    return super.codesForMention(mention);
  }
}

/// P2-760 : `extrairePathologies` essayait dix groupes de mots à chaque mot du
/// texte, soit 5,6 s de plus sur 50 pages. Un mot qui n'ouvre aucune mention
/// connue n'en essaie plus aucun, sans changer une seule détection.
void main() {
  late _CatalogueCompteur catalogue;
  setUpAll(() async {
    catalogue =
        _CatalogueCompteur(fileAssets(assetsDir: '../ecluse_reference/assets'));
    await catalogue.load();
  });
  setUp(() => catalogue.recherches = 0);

  List<String> extraits(String texte) => [
        for (final m in extrairePathologies(texte, catalogue: catalogue)) m.text
      ];

  test('un texte sans mention ne cherche presque rien dans le catalogue', () {
    const phrase = 'Madame Quenelle est venue ce jour avec sa fille. ';
    final texte = phrase * 200;
    expect(extraits(texte), isEmpty);
    // 9 mots par phrase : 17 955 recherches avant P2-760.
    expect(catalogue.recherches, lessThan(1800));
  });

  test('le coût suit les mots qui ouvrent une mention, pas tous les mots', () {
    const neutre = 'Quenelle est venue hier matin. ';
    extraits('Atteinte de la maladie de Huntington. ');
    final seule = catalogue.recherches;
    catalogue.recherches = 0;
    extraits('Atteinte de la maladie de Huntington. ${neutre * 100}');
    expect(catalogue.recherches, lessThan(seule + 1000));
  });

  test('chaque mention du catalogue est toujours trouvée', () {
    final jeton = RegExp(r'[\p{L}\p{N}]+', unicode: true);
    final manquees = [
      for (final m in catalogue.mentions)
        if (jeton.allMatches(m).length <= 10 &&
            jeton.hasMatch(m[0]) &&
            jeton.hasMatch(m[m.length - 1]) &&
            extraits('Suivie pour ${m.toLowerCase()} depuis 2019.').isEmpty)
          m,
    ];
    expect(manquees, isEmpty);
  });

  // Le premier mot n'a pas sa forme entière : un signe qui se normalise le suit.
  for (final (nom, texte) in [
    ('accent décomposé', 'Atteinte d\'e\u0301pilepsie.'),
    ('capitales', 'ATTEINTE DE LA MALADIE DE HUNTINGTON.'),
    ('espace insécable', 'Atteinte de la maladie\u00A0de\u00A0Huntington.'),
    ('saut de ligne', 'Atteinte de la maladie\nde Huntington.'),
    ('apostrophe typographique', 'Atteinte d’épilepsie.'),
    ('lettre cerclée', 'Atteinte de ma\u24DBadie de Huntington.'),
  ]) {
    test('mention trouvée : $nom', () => expect(extraits(texte), isNotEmpty));
  }

  test('sans catalogue, la table maison et les adjectifs sont trouvés', () {
    expect(
        extrairePathologies('Diabétique, suivie pour épilepsie.')
            .map((m) => m.text),
        ['Diabétique', 'épilepsie']);
  });
}
