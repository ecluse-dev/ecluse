import 'package:ecluse_core/ecluse_core.dart';

/// Nom de pays (P2-1024), pour le masquage étendu seulement : liste fermée.
///
/// Source de la liste : ministère de l'Europe et des Affaires étrangères,
/// « Dénomination des pays et des habitants », 2019,
/// <https://www.diplomatie.gouv.fr/IMG/pdf/denomination_pays_habitants_2019_cle0e391e.pdf>
/// (forme courte). « France » en est retirée : la masquer n'identifie personne
/// et prendrait « Tour de France », « France Travail » ou le prénom. Les
/// graphies de [_graphiesAjoutees] sont écrites par le projet, pas par la
/// source. Les adjectifs de nationalité ne sont pas lus. Détecteur pur.
final class PaysDetector {
  const PaysDetector();

  static const List<String> _source = [
    'Afghanistan', 'Afrique du Sud', 'Albanie', 'Algérie', 'Allemagne', //
    'Andorre', 'Angola', 'Antigua-et-Barbuda', 'Arabie saoudite', 'Argentine',
    'Arménie', 'Australie', 'Autriche', 'Azerbaïdjan', 'Bahamas', 'Bahreïn',
    'Bangladesh', 'Barbade', 'Belgique', 'Bélize', 'Bénin', 'Bhoutan',
    'Biélorussie', 'Birmanie', 'Bolivie', 'Bosnie-Herzégovine', 'Botswana',
    'Brésil', 'Brunei', 'Bulgarie', 'Burkina', 'Burundi', 'Cambodge',
    'Cameroun', 'Canada', 'Cap-Vert', 'Centrafrique', 'Chili', 'Chine',
    'Chypre', 'Colombie', 'Comores', 'Congo', 'Corée du Nord', 'Corée du Sud',
    'Costa Rica', 'Côte d’Ivoire', 'Croatie', 'Cuba', 'Danemark', 'Djibouti',
    'République dominicaine', 'Égypte', 'Émirats arabes unis', 'Équateur',
    'Érythrée', 'Espagne', 'Estonie', 'Eswatini', 'États-Unis', 'Éthiopie',
    'Fidji', 'Finlande', 'Gabon', 'Gambie', 'Géorgie', 'Ghana', 'Grèce',
    'Guatémala', 'Guinée', 'Guinée-Bissao', 'Guinée équatoriale', 'Guyana',
    'Haïti', 'Honduras', 'Hongrie', 'Inde', 'Indonésie', 'Irak', 'Iran',
    'Irlande', 'Islande', 'Italie', 'Jamaïque', 'Japon', 'Jordanie',
    'Kazakhstan', 'Kirghizstan', 'Kiribati', 'Kosovo', 'Koweït', 'Laos',
    'Lésotho', 'Lettonie', 'Liban', 'Libéria', 'Libye', 'Liechtenstein',
    'Lituanie', 'Luxembourg', 'Macédoine du Nord', 'Madagascar', 'Malaisie',
    'Malawi', 'Maldives', 'Mali', 'Malte', 'Maroc', 'Marshall', 'Mauritanie',
    'Mexique', 'Micronésie', 'Moldavie', 'Monaco', 'Mongolie', 'Monténégro',
    'Mozambique', 'Namibie', 'Nauru', 'Népal', 'Nicaragua', 'Niger',
    'Nigéria', 'Norvège', 'Nouvelle-Zélande', 'Oman', 'Ouganda',
    'Ouzbékistan', 'Pakistan', 'Palaos', 'Panama',
    'Papouasie-Nouvelle-Guinée', 'Paraguay', 'Pays-Bas', 'Pérou',
    'Philippines', 'Pologne', 'Portugal', 'Qatar', 'Roumanie', 'Royaume-Uni',
    'Russie', 'Rwanda', 'Saint-Christophe-et-Niévès', 'Saint-Marin',
    'Saint-Siège', 'Saint-Vincent-et-les-Grenadines', 'Sainte-Lucie',
    'Salvador', 'Samoa', 'Sao Tomé-et-Principe', 'Sénégal', 'Serbie',
    'Seychelles', 'Sierra Leone', 'Singapour', 'Slovaquie', 'Slovénie',
    'Somalie', 'Soudan', 'Soudan du Sud', 'Sri Lanka', 'Suède', 'Suisse',
    'Suriname', 'Syrie', 'Tadjikistan', 'Tanzanie', 'Tchad', 'Tchéquie',
    'Thaïlande', 'Timor oriental', 'Togo', 'Tonga', 'Trinité-et-Tobago',
    'Tunisie', 'Turkménistan', 'Turquie', 'Tuvalu', 'Ukraine', 'Uruguay',
    'Vanuatu', 'Vénézuéla', 'Vietnam', 'Yémen', 'Zambie', 'Zimbabwé',
  ];

  static const List<String> _graphiesAjoutees = [
    'Belize', 'Burkina Faso', 'Guatemala', 'Guinée-Bissau', //
    'Liberia', 'Lesotho', 'Nigeria', 'Venezuela', 'Viêt Nam', 'Zimbabwe',
    'Côte d\'Ivoire',
  ];

  /// Aussi des prénoms, des noms ou des mots : lus seulement derrière un mot
  /// qui fait d'eux un pays.
  static const Map<String, String> _ambigus = {
    'Israël': r'(?:en|En|vers|depuis)',
    'Kenya': r'(?:au|Au)',
    'Salomon': r'(?:aux|Aux|îles|Îles)',
    'Grenade': r'(?:à la|À la)',
    'Dominique': r'(?:à la|À la)',
    'Maurice': r'(?:île|Île|l’île|l\x27île)',
  };

  static const String _e = r'[ \t\u00A0\u202F]';

  static String _motif(String nom) => nom
      .split(' ')
      .map((m) => RegExp.escape(m).replaceAll(RegExp('[\'’]'), '[\'’]'))
      .join('$_e+');

  /// Les noms tels qu'écrits, puis tout en capitales avec ou sans accents.
  static final RegExp _noms = () {
    const accents = {
      'É': 'E', 'È': 'E', 'Ê': 'E', 'Ë': 'E', 'Ï': 'I', 'Î': 'I', //
      'Ô': 'O', 'Ç': 'C',
    };
    final formes = <String>{};
    for (final nom in [..._source, ..._graphiesAjoutees]) {
      final capitales = nom.toUpperCase();
      formes
        ..add(nom)
        ..add(capitales)
        ..add(capitales.split('').map((c) => accents[c] ?? c).join());
    }
    // Le plus long d'abord : « Guinée équatoriale » avant « Guinée ».
    final tri = formes.toList()..sort((a, b) => b.length - a.length);
    return RegExp(
        '(?<![\\p{L}\\p{N}_\\-.@])(?=\\p{Lu})(?:${tri.map(_motif).join('|')})'
        '(?![\\p{L}\\p{N}_]|[\\-.@]\\p{L})',
        unicode: true);
  }();

  static final List<RegExp> _derriere = [
    for (final a in _ambigus.entries)
      RegExp('(?<=(?<![\\p{L}])${a.value}$_e+)${a.key}(?![\\p{L}\\p{N}_\\-])',
          unicode: true),
  ];

  /// Un lieu intérieur ou une voie nommés d'après un pays : « salle Québec »,
  /// « rue du Canada ».
  static final RegExp _nomDeLieu = RegExp(
      '(?<![\\p{L}])(?:rue|avenue|boulevard|place|allée|impasse|chemin|salle|'
      'square|quai|cours|route|parvis|esplanade|faubourg|cité|lotissement|'
      'unité|bâtiment|pavillon|résidence|service|aile|chambre)'
      '$_e+(?:(?:de|du|des)$_e+(?:(?:la|l[\'’])$_e*)?|d[\'’])?\$',
      caseSensitive: false,
      unicode: true);

  List<DetectedEntity> detect(String text) {
    final sortie = <DetectedEntity>[];
    void lit(RegExp motif) {
      for (final m in motif.allMatches(text)) {
        final avant = text.substring(m.start > 24 ? m.start - 24 : 0, m.start);
        if (_nomDeLieu.hasMatch(avant)) continue;
        sortie.add(DetectedEntity(
          type: EntityType.lieu,
          start: m.start,
          end: m.end,
          value: m.group(0)!,
          confidence: 0.6,
        ));
      }
    }

    lit(_noms);
    _derriere.forEach(lit);
    sortie.sort((a, b) => a.start - b.start);
    return sortie;
  }
}
