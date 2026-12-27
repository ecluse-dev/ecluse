import 'package:ecluse_reference/ecluse_reference.dart';

import 'age_bands.dart' show seniorMaxAgeCap;
import 'birth_dates.dart';
import 'qi.dart';

/// Extraction texte -> QI (spec §2). Couche mince et déterministe (pas de
/// NER) : le cœur du jalon est l'estimateur (`estimator.dart`), pas cette
/// extraction. Pour la démo/les tests, les QI peuvent aussi être fournis
/// directement structurés — c'est la voie recommandée.

final RegExp _agePattern = RegExp(r'\b(\d{1,3})\s*ans\b', caseSensitive: false);

/// Tranche d'âge telle que l'écrit `qiValueLabel` après généralisation
/// (« 100-104 ans »), relue comme une tranche (P2-102). Sans ce motif, « 104
/// ans » était relu dans « 100-104 ans » comme un âge exact : F pouvait
/// baisser après une généralisation censée le faire monter, et une
/// généralisation répétée bouclait (« 100-100-104 ans », mesure P2-93).
const String _tranche = r'\b(\d{1,3})\s*-\s*(\d{1,3})\s*ans\b';
final RegExp _tranchePattern = RegExp(_tranche, caseSensitive: false);

/// Tranche écrite à la main : « de 80 à 85 ans », « entre 60 et 65 ans »
/// (P2-159). Avant, seule la borne haute sortait (« 85 ans » lu comme un âge
/// exact : la tranche était sous-estimée). « de » ou « entre » est exigé pour
/// ne pas lire « 60 et 65 ans » dans une énumération. Le span commence au
/// premier nombre : une généralisation réécrit « 80 à 85 ans » et laisse le
/// « de ».
final RegExp _trancheMotsPattern = RegExp(
  r'\b(?:de|entre)[ \t\u00A0]+(\d{1,3})[ \t\u00A0]*(?:à|et)[ \t\u00A0]*'
  r'(\d{1,3})[ \t\u00A0]*ans\b',
  caseSensitive: false,
);

/// « de 2 à 3 ans de suivi », « de 2 à 3 ans d'ancienneté » : une durée, pas
/// un âge (P2-159, contre-exemple de la fiche).
final RegExp _dureeApres = RegExp(
  r'^[ \t\u00A0]+(?:de|d[\x27’])[ \t\u00A0]*\p{L}',
  unicode: true,
  caseSensitive: false,
);

/// Ce qui suit « N ans » en fait une durée (P2-165) : « deux ans plus tard »,
/// « dix ans auparavant », « trois ans de prison », « 5 ans d'ancienneté ».
/// Les noms admis après « de » sont une liste fermée de choses qui durent :
/// un âge suivi de « de » reste un âge (« homme de 72 ans de sexe masculin »,
/// « 68 ans d'origine bretonne »). « après » et « avant » n'y sont pas :
/// « opérée à 72 ans après une chute ». Un âge manqué sous-estime le risque ;
/// mieux vaut une durée lue à tort qu'un âge perdu.
final RegExp _dureeApresAge = RegExp(
  r'^[ \t\u00A0]+(?:plus tard|plus tôt|auparavant|de suite|d[\x27’]affilée|'
  r'(?:de|d[\x27’])[ \t\u00A0]*(?:prison|réclusion|détention|sursis|suivi|'
  r'ancienneté|expérience|carrière|recul|cotisations?|pratique|mariage|'
  r'vie commune|service|présence|retard|travail|études|formation|traitement|'
  r'garantie|bail|contrat|mandat))(?![\p{L}])',
  unicode: true,
  caseSensitive: false,
);

/// QI d'une tranche lue dans le texte. Le palier suit la largeur, comme
/// l'échelle de `generalizer.dart` : 5 ans au plus (palier 1), 10 au plus
/// (palier 2), au-delà (tranche senior, palier 3). `null` si la tranche est
/// incohérente ou hors des âges de l'échelle.
Qi? _trancheQi(RegExpMatch m) {
  final lo = int.parse(m.group(1)!);
  final hi = int.parse(m.group(2)!);
  if (lo > hi || hi > seniorMaxAgeCap) return null;
  final largeur = hi - lo + 1;
  final level = largeur <= 5 ? 1 : (largeur <= 10 ? 2 : 3);
  return Qi(QiType.age, '$lo-$hi', level: level);
}

/// Tournure de **durée** juste avant « N ans » : « signé pour 9 ans », « il y
/// a 3 ans », « existe depuis 23 ans ». Ce n'est pas un âge (P2-136 : 222
/// des 412 extractions à tort du corpus témoin de QI). « a 74 ans », « âgé
/// de 74 ans » ne sont pas concernés. P2-165 : « au bout de cinq ans »,
/// « voilà dix ans », « cela fait 20 ans », « d'ici deux ans », et la durée
/// d'un engagement (« un contrat de trois ans », « un bail de 9 ans »). La
/// liste des noms est fermée : « un patient de trois ans » reste un âge.
final RegExp _dureeAvant = RegExp(
  r'(?:^|[^\p{L}])(?:pour|depuis|pendant|durant|dans|il y a|voici|'
  r'en|sur|tous les|toutes les|chaque|après|avant|'
  r'au bout de|voilà|voila|cela fait|ça fait|d[\x27’]ici|'
  r'(?:contrat|bail|mandat|délai|stage|prêt|crédit|garantie|peine|sursis|'
  r'période|durée|mission|cdd|engagement|préavis)s? de)'
  r'(?:[ \t\u00A0]+(?:plus de|moins de|près de|environ|presque|bientôt|'
  r'déjà|au moins))?[ \t\u00A0]+$',
  unicode: true,
  caseSensitive: false,
);

/// Mots d'un nombre écrit en lettres, de 2 à 120 (P2-159), chacun un mot
/// simple : « quatre-vingt-quatorze » est quatre + vingt + quatorze, « trente
/// et un » trente + et + un. Un motif à mots simples séparés par un séparateur
/// obligatoire se découpe d'une seule façon : pas de retour arrière
/// superlinéaire.
const String _motsNombre = 'zéro|un|une|deux|trois|quatre|cinq|six|sept|huit|'
    'neuf|dix|onze|douze|treize|quatorze|quinze|seize|vingts?|trente|quarante|'
    'cinquante|soixante|cent';

/// Un nombre en lettres (au plus 6 mots) suivi de « ans » : « trente et un
/// ans », « soixante-douze ans ». Le groupe 1 est le nombre seul. La suite de
/// mots est ensuite **validée en entier** ([_motsEnAge]) : « quarante-quatre-
/// vingt ans » ou « dix et vingt ans » ne donnent aucun âge.
final RegExp _ageLettresPattern = RegExp(
  '(?<![\\p{L}-])((?:$_motsNombre)'
  '(?:(?:[ \\t\\u00A0]+|-)(?:et(?:[ \\t\\u00A0]+|-))?(?:$_motsNombre)){0,5})'
  '[ \\t\\u00A0]+ans(?![\\p{L}])',
  unicode: true,
  caseSensitive: false,
);

/// Écriture canonique (mots séparés par une espace, sans « et », « vingts »
/// ramené à « vingt ») de chaque âge de 2 à 120 vers sa valeur. Fabriquée
/// depuis la règle de composition plutôt qu'écrite à la main : un nombre est
/// reconnu s'il s'écrit exactement ainsi.
final Map<String, int> _ageParMots = () {
  const unites = [
    '',
    'un',
    'deux',
    'trois',
    'quatre',
    'cinq',
    'six',
    'sept',
    'huit',
    'neuf',
    'dix',
    'onze',
    'douze',
    'treize',
    'quatorze',
    'quinze',
    'seize',
    'dix sept',
    'dix huit',
    'dix neuf',
  ];
  const dizaines = {
    20: 'vingt',
    30: 'trente',
    40: 'quarante',
    50: 'cinquante',
    60: 'soixante',
  };
  String mots(int n) {
    if (n < 20) return unites[n];
    if (n >= 100) return n == 100 ? 'cent' : 'cent ${mots(n - 100)}';
    if (n >= 80) {
      return n == 80 ? 'quatre vingt' : 'quatre vingt ${mots(n - 80)}';
    }
    if (n >= 70) return 'soixante ${mots(n - 60)}';
    final d = n - n % 10;
    return n % 10 == 0 ? dizaines[d]! : '${dizaines[d]!} ${unites[n % 10]}';
  }

  return {for (var n = 2; n <= 120; n++) mots(n): n};
}();

/// Valeur d'un nombre écrit en lettres, `null` s'il n'est pas un âge de 2 à
/// 120 ans écrit selon les règles (« et » admis seulement devant « un » et
/// « onze »).
int? _motsEnAge(String mots) {
  final jetons = mots
      .toLowerCase()
      .split(RegExp(r'[ \t\u00A0-]+'))
      .map((j) => j == 'vingts' ? 'vingt' : j)
      .toList();
  for (var i = 0; i < jetons.length; i++) {
    if (jetons[i] != 'et') continue;
    if (i == 0 ||
        i + 1 >= jetons.length ||
        (jetons[i + 1] != 'un' && jetons[i + 1] != 'onze')) {
      return null;
    }
  }
  return _ageParMots[jetons.where((j) => j != 'et').join(' ')];
}

/// Âge repéré dans le texte : début et fin du span, QI associé.
typedef _AgeTrouve = (int, int, Qi);

/// Âges du texte, dans l'ordre : tranches (« 70-74 ans », « de 80 à 85
/// ans »), âges en lettres (« soixante-douze ans ») et âges exacts (« N ans »,
/// 0 à 120) qui ne sont pas la borne d'une tranche.
List<_AgeTrouve> _ages(String text) {
  final tranches = _tranchePattern.allMatches(text).toList();
  final trouves = <_AgeTrouve>[
    for (final t in tranches)
      if (_trancheQi(t) case final qi?) (t.start, t.end, qi),
  ];
  // « de 80 à 85 ans » : le span commence au premier nombre. Une durée
  // (« de 2 à 3 ans de suivi », « il y a entre 5 et 7 ans ») ne donne rien,
  // et ses deux bornes ne sont pas relues comme un âge isolé.
  final occupes = <(int, int)>[for (final t in tranches) (t.start, t.end)];
  for (final m in _trancheMotsPattern.allMatches(text)) {
    final debut = m.start + m.group(0)!.indexOf(m.group(1)!);
    occupes.add((debut, m.end));
    if (_dureeAvant.hasMatch(
            text.substring(m.start > 40 ? m.start - 40 : 0, m.start)) ||
        _dureeApres.hasMatch(text.substring(m.end))) {
      continue;
    }
    if (_trancheQi(m) case final qi?) trouves.add((debut, m.end, qi));
  }
  bool occupe(int start, int end) =>
      occupes.any((o) => start < o.$2 && o.$1 < end);
  bool duree(int start, int end) =>
      _dureeAvant
          .hasMatch(text.substring(start > 40 ? start - 40 : 0, start)) ||
      _dureeApresAge.hasMatch(
          text.substring(end, end + 40 < text.length ? end + 40 : text.length));
  for (final m in _agePattern.allMatches(text)) {
    if (occupe(m.start, m.end) || duree(m.start, m.end)) continue;
    final age = int.parse(m.group(1)!);
    if (age <= 120) trouves.add((m.start, m.end, Qi(QiType.age, '$age')));
  }
  for (final m in _ageLettresPattern.allMatches(text)) {
    if (occupe(m.start, m.end) || duree(m.start, m.end)) continue;
    final age = _motsEnAge(m.group(1)!);
    if (age != null) trouves.add((m.start, m.end, Qi(QiType.age, '$age')));
  }
  trouves.sort((a, b) => a.$1 - b.$1);
  return trouves;
}

/// Motif « N ans » (spec §2), âges plausibles 0-120, et tranches écrites
/// par la généralisation (P2-102).
List<Qi> extractAge(String text) => [for (final (_, _, qi) in _ages(text)) qi];

/// Un nom de commune porté par plusieurs communes (« Saint-Denis », ~3 700
/// communes concernées sur ~35 000). Rendu à l'appelant pour qu'il sache
/// que le lieu est ambigu : le silence donnait F = population de la France
/// entière, un « risque faible » trompeur.
class LieuAmbigu {
  const LieuAmbigu(this.nom, this.candidats);

  /// Nom tel qu'écrit dans le texte.
  final String nom;

  /// Toutes les communes de ce nom.
  final List<Commune> candidats;

  /// Le candidat le plus **prudent** : la plus petite population connue
  /// (F le plus bas, donc le risque le plus élevé). `null` si aucune des
  /// communes n'a de population dans les données.
  Commune? get plusPetite {
    Commune? best;
    for (final c in candidats) {
      final pop = c.pmun;
      if (pop == null) continue;
      if (best == null || pop < best.pmun!) best = c;
    }
    return best;
  }
}

/// Département tel que l'écrit `qiValueLabel` après généralisation du lieu
/// (« département 57 », « département 2A », « département 971 »), relu au
/// palier 1 (P2-116). Sans ce motif, le lieu généralisé disparaissait de
/// l'estimation : F était recalculé comme si aucun lieu n'était donné (×157 en
/// médiane, mesure P2-103) et le rapport rassurait à tort, alors que le
/// département restait dans le texte envoyé.
final RegExp _departementPattern = RegExp(
  r'(?<![\p{L}\p{N}])département\s+(\d{2,3}|2[AB])(?![\p{L}\p{N}])',
  unicode: true,
  caseSensitive: false,
);

/// Départements écrits du texte, connus de la géographie de référence. Un
/// code inconnu (« département 00 ») n'est pas relu : il ne désigne aucun
/// territoire dont on connaisse la population.
List<(RegExpMatch, Qi)> _departements(EcluseReference ref, String text) => [
      for (final m in _departementPattern.allMatches(text))
        if (ref.geo.regionOfDep(m.group(1)!.toUpperCase()) != null)
          (m, Qi(QiType.lieu, m.group(1)!.toUpperCase(), level: 1)),
    ];

/// Codes départements, pour retrouver les régions sans itérateur public dans
/// `GeoHierarchy` (même liste que les assets : 01 à 95, 2A, 2B, 971 à 976).
final List<String> _codesDepartements = [
  for (var i = 1; i <= 95; i++) i.toString().padLeft(2, '0'),
  '2A',
  '2B',
  '971',
  '972',
  '973',
  '974',
  '975',
  '976',
];

/// Libellé de région (minuscules, apostrophe droite) → code, par référence.
final Expando<Map<String, String>> _regionsParLibelle = Expando();

String _cleLibelle(String s) =>
    s.toLowerCase().replaceAll('’', "'").replaceAll(RegExp(r'\s+'), ' ');

Map<String, String> _libellesRegions(EcluseReference ref) =>
    _regionsParLibelle[ref] ??= () {
      final m = <String, String>{};
      for (final dep in _codesDepartements) {
        final code = ref.geo.regionOfDep(dep);
        final libelle = code == null ? null : ref.geo.regionLabel(code);
        if (code != null && libelle != null) m[_cleLibelle(libelle)] = code;
      }
      return m;
    }();

/// Région telle que l'écrit `qiValueLabel` après généralisation du lieu
/// (« région Bretagne », « région Provence-Alpes-Côte d'Azur »), relue au
/// palier 2 (P2-448). Même raison que pour le département (P2-116) : sans ce
/// motif, le lieu généralisé disparaîtrait de l'estimation et le rapport
/// rassurerait à tort alors que la région reste dans le texte envoyé. Le mot
/// « région » seul, un nom partiel (« région Centre ») ou inconnu ne sont pas
/// relus. Une région dont la population n'est pas calculable (06, 11, 84, 93)
/// est relue quand même : l'évaluation devient « non évaluable », jamais un
/// lieu absent.
List<(RegExpMatch, Qi)> _regions(EcluseReference ref, String text) {
  final libelles = _libellesRegions(ref);
  if (libelles.isEmpty) return const [];
  final noms = libelles.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  final alternatives = [
    for (final n in noms)
      RegExp.escape(n).replaceAll(r'\ ', r'\s+').replaceAll("'", "['’]"),
  ].join('|');
  final motif = RegExp(
    '(?<![\\p{L}\\p{N}])région\\s+($alternatives)(?![\\p{L}\\p{N}])',
    unicode: true,
    caseSensitive: false,
  );
  return [
    for (final m in motif.allMatches(text))
      if (libelles[_cleLibelle(m.group(1)!)] case final code?)
        (m, Qi(QiType.lieu, code, level: 2)),
  ];
}

/// Gazetteer des communes (spec §2) : scanne des séquences de 1 à 3 tokens
/// capitalisés et teste chacune contre `GeoHierarchy.communesByName`.
///
/// Un nom **ambigu** (plusieurs communes) n'est plus ignoré : il produit le
/// QI de la commune la plus petite (cas le plus prudent, voir
/// [LieuAmbigu.plusPetite]) et est listé par [extractLieuAmbigu]. L'entrée
/// structurée reste recommandée quand l'ambiguïté compte.
List<Qi> extractLieu(EcluseReference ref, String text) {
  final regions = _regions(ref, text);
  final qis = <Qi>[
    for (final (_, qi) in _departements(ref, text)) qi,
    for (final (_, qi) in regions) qi,
  ];
  // Un nom de région peut contenir un nom de commune (« Côte d'Azur » :
  // Azur, Landes) : on le blanchit avant de chercher les communes, sinon le
  // même lieu serait compté deux fois.
  var restant = text;
  for (final (m, _) in regions) {
    restant = restant.replaceRange(m.start, m.end, ' ' * (m.end - m.start));
  }
  for (final found in _scanCommunes(ref, restant)) {
    if (found.length == 1) {
      qis.add(Qi(QiType.lieu, found.single.code));
    } else {
      final prudent = LieuAmbigu('', found).plusPetite;
      if (prudent != null) qis.add(Qi(QiType.lieu, prudent.code));
    }
  }
  return qis;
}

/// Les noms de commune ambigus du texte, avec leurs candidats.
List<LieuAmbigu> extractLieuAmbigu(EcluseReference ref, String text) {
  final out = <LieuAmbigu>[];
  for (final (nom, candidats) in _scanCommunesNommees(ref, text)) {
    if (candidats.length > 1) out.add(LieuAmbigu(nom, candidats));
  }
  return out;
}

Iterable<List<Commune>> _scanCommunes(EcluseReference ref, String text) =>
    _scanCommunesNommees(ref, text).map((e) => e.$2);

List<(String, List<Commune>)> _scanCommunesNommees(
  EcluseReference ref,
  String text,
) {
  final found = <(String, List<Commune>)>[];
  final tokens = RegExp(r"[A-ZÀ-Ý][\wÀ-ÿ'-]*").allMatches(text).toList();
  for (var i = 0; i < tokens.length; i++) {
    for (var span = 3; span >= 1; span--) {
      if (i + span > tokens.length) continue;
      final candidate =
          text.substring(tokens[i].start, tokens[i + span - 1].end);
      final matches = ref.geo.communesByName(candidate);
      if (matches.isEmpty) continue;
      final debut = tokens[i].start;
      if (_lieuEvenement
          .hasMatch(text.substring(debut > 40 ? debut - 40 : 0, debut))) {
        continue;
      }
      if (_homonymesCourants.contains(candidate.toLowerCase()) &&
          !_locatifAvant
              .hasMatch(text.substring(debut > 30 ? debut - 30 : 0, debut))) {
        continue;
      }
      if (_motCourantSansLieu(text, debut, candidate)) continue;
      found.add((candidate, matches));
    }
  }
  return found;
}

/// Mots-clés des 14 spécialités DREES (code numérique) + 4 professions
/// (clé texte) — spec §2. La spécialité "14" (« autre spécialité ») n'a pas
/// de mot-clé fiable et n'est volontairement pas couverte.
const Map<String, String> _specialtyKeywords = {
  'généraliste': '01',
  'médecin généraliste': '01',
  'chirurgien': '02',
  'ophtalmologue': '03',
  'ophtalmologiste': '03',
  'orl': '04',
  'oto-rhino-laryngologiste': '04',
  'anesthésiste': '05',
  'anesthésiste-réanimateur': '05',
  'cardiologue': '06',
  'dermatologue': '07',
  'gastro-entérologue': '08',
  'gastroentérologue': '08',
  'gynécologue': '09',
  'pédiatre': '10',
  'pneumologue': '11',
  'psychiatre': '12',
  'radiologue': '13',
};

const Map<String, String> _professionKeywords = {
  'pharmacien': 'pharmacien',
  'pharmacienne': 'pharmacien',
  'dentiste': 'chirurgien-dentiste',
  'chirurgien-dentiste': 'chirurgien-dentiste',
  'sage-femme': 'sage-femme',
  'podologue': 'pedicure-podologue',
  'pédicure-podologue': 'pedicure-podologue',
};

/// Abréviations courantes d'une spécialité (P2-175 : « pneumo » et « gynéco »,
/// 6 des 7 professions manquées du corpus QI adversarial). Table à part,
/// lue seulement par [_professionSpans], qui cherche des mots entiers :
/// dans [extractProfession], qui cherche une sous-chaîne, « pneumo »
/// compterait une seconde fois dans « pneumologue ». Seules les abréviations
/// mesurées y sont ; « gastro » (aussi une maladie) et « psy » (psychologue
/// ou psychiatre) n'y entreront pas sans mesure.
const Map<String, String> _abreviationsSpecialite = {
  'pneumo': '11',
  'gynéco': '09',
};

/// [table] complétée par l'écriture sans accent de chaque mot-clé accentué
/// (« pediatre », « generaliste », « gyneco ») : un texte saisi vite ou en
/// capitales les perd (P2-175, « pediatre » manqué dans l'adversarial).
Map<String, String> _avecSansAccent(Map<String, String> table) => {
      ...table,
      for (final e in table.entries)
        if (_sansAccent(e.key) != e.key) _sansAccent(e.key): e.value,
    };

String _sansAccent(String s) => s
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll(RegExp('[àâ]'), 'a')
    .replaceAll(RegExp('[îï]'), 'i')
    .replaceAll(RegExp('[ôö]'), 'o')
    .replaceAll(RegExp('[ùûü]'), 'u')
    .replaceAll('ç', 'c');

/// Libellés écrits par `qiValueLabel` pour une profession généralisée, relus
/// à leur palier (P2-102). Sans eux, « médecin (toute spécialité) » n'était
/// plus une profession : F passait du Cas A au Cas B et pouvait baisser, ou
/// l'évaluation devenait impossible (mesure P2-93).
const Map<String, Qi> _libellesGeneralises = {
  'médecin (toute spécialité)':
      Qi(QiType.profession, professionToutesSpecialites, level: 1),
  'professionnel de santé (toute profession)':
      Qi(QiType.profession, professionnelDeSante, level: 2),
};

/// Petite liste de mots-clés des 14 spécialités + professions (spec §2),
/// recherche insensible à la casse sur le texte brut (les clés couvrent les
/// variantes accentuées usuelles).
List<Qi> extractProfession(EcluseReference ref, String text) {
  final lower = text.toLowerCase();
  final qis = <Qi>[];
  for (final entry in _libellesGeneralises.entries) {
    if (lower.contains(entry.key)) qis.add(entry.value);
  }
  for (final entry in _specialtyKeywords.entries) {
    if (lower.contains(entry.key)) qis.add(Qi(QiType.profession, entry.value));
  }
  for (final entry in _professionKeywords.entries) {
    if (lower.contains(entry.key)) qis.add(Qi(QiType.profession, entry.value));
  }
  return qis;
}

/// Combine les trois extractions (concaténation simple, pas de
/// dédoublonnage supplémentaire — couche mince, spec §2).
List<Qi> extractQis(EcluseReference ref, String text) => [
      ...extractProfession(ref, text),
      ...extractLieu(ref, text),
      ...extractAge(text),
    ];

/// Résultat détaillé d'une extraction : les QI et les avertissements à
/// montrer à l'utilisateur (aujourd'hui : les lieux ambigus).
class QiExtraction {
  const QiExtraction(this.qis, this.avertissements);

  final List<Qi> qis;
  final List<String> avertissements;
}

/// Comme [extractQis], mais signale explicitement les noms de commune
/// ambigus : le QI retenu est celui de la plus petite commune homonyme.
QiExtraction extractQisDetailed(EcluseReference ref, String text) {
  final avertissements = <String>[
    for (final a in extractLieuAmbigu(ref, text))
      'Lieu « ${a.nom} » ambigu (${a.candidats.length} communes de ce nom) : '
          'estimation faite sur la plus petite '
          '(${a.plusPetite?.libelle ?? "population inconnue"}, '
          'dép. ${a.plusPetite?.dep ?? "?"}) par prudence.',
  ];
  return QiExtraction(extractQis(ref, text), avertissements);
}

// ---------------------------------------------------------------------------
// Extraction positionnée (P2-03b). Strictement additive : les fonctions
// ci-dessus gardent leur signature et leur comportement.
// ---------------------------------------------------------------------------

/// Un quasi-identifiant repéré dans le texte, avec sa position.
///
/// [start] et [end] sont des index de code units dans le texte d'origine
/// (`texte.substring(start, end) == text`), comme `DetectedEntity`.
class QiSpan {
  const QiSpan({
    required this.type,
    required this.start,
    required this.end,
    required this.text,
    this.qi,
    this.candidats = const [],
  });

  final QiType type;
  final int start;
  final int end;

  /// Le texte tel qu'écrit.
  final String text;

  /// Le QI structuré, ou `null` dans un seul cas : un nom de commune ambigu
  /// dont aucun homonyme n'a de population connue (le cas prudent est alors
  /// indéterminable).
  final Qi? qi;

  /// Pour un lieu : toutes les communes de ce nom (plusieurs si ambigu).
  final List<Commune> candidats;

  /// Le nom de lieu est porté par plusieurs communes.
  bool get ambigu => candidats.length > 1;
}

/// Résultat de [extractQiSpans] : les QI positionnés, triés par position, et
/// les avertissements à montrer (lieux ambigus).
class QiSpanExtraction {
  const QiSpanExtraction(this.spans, this.avertissements);

  final List<QiSpan> spans;
  final List<String> avertissements;
}

/// Garde, parmi des candidats pouvant se chevaucher, les plus longs sans
/// chevauchement (à longueur égale, le plus à gauche), triés par position.
///
/// Évite qu'un mot-clé inclus dans un plus long (« dentiste » dans
/// « chirurgien-dentiste ») ou qu'un sous-nom (« Mans » dans « Le Mans »)
/// produise un second QI du même type.
List<QiSpan> _sansChevauchement(List<QiSpan> candidats) {
  final parLongueur = [...candidats]..sort((a, b) {
      final longueur = (b.end - b.start) - (a.end - a.start);
      return longueur != 0 ? longueur : a.start - b.start;
    });
  final gardes = <QiSpan>[];
  for (final c in parLongueur) {
    if (!gardes.any((g) => c.start < g.end && g.start < c.end)) gardes.add(c);
  }
  return gardes..sort((a, b) => a.start - b.start);
}

/// Mots-clés cherchés comme mots entiers (jamais au milieu d'un mot : « orl »
/// n'est pas dans « Orléans »), sans tenir compte de la casse. Mêmes tables
/// que [extractProfession].
List<QiSpan> _professionSpans(String text) {
  final candidats = <QiSpan>[];
  void parcourt(Map<String, String> table) {
    for (final entry in table.entries) {
      final motif = RegExp(
        '(?<![\\p{L}\\p{N}])${RegExp.escape(entry.key)}(?![\\p{L}\\p{N}])',
        unicode: true,
        caseSensitive: false,
      );
      for (final m in motif.allMatches(text)) {
        candidats.add(QiSpan(
          type: QiType.profession,
          start: m.start,
          end: m.end,
          text: m.group(0)!,
          qi: Qi(QiType.profession, entry.value),
        ));
      }
    }
  }

  parcourt(_avecSansAccent(_specialtyKeywords));
  parcourt(_avecSansAccent(_professionKeywords));
  parcourt(_avecSansAccent(_abreviationsSpecialite));
  for (final entry in _libellesGeneralises.entries) {
    final motif = RegExp(RegExp.escape(entry.key), caseSensitive: false);
    for (final m in motif.allMatches(text)) {
      candidats.add(QiSpan(
        type: QiType.profession,
        start: m.start,
        end: m.end,
        text: m.group(0)!,
        qi: entry.value,
      ));
    }
  }
  return _sansChevauchement(candidats);
}

/// Même gazetteer que [extractLieu] (séquences de 1 à 3 mots capitalisés),
/// avec positions. Deux mots ne sont réunis que s'ils ne sont séparés que
/// d'espaces : un nom de lieu ne traverse pas une ponctuation ou un saut de
/// ligne (« Dole. Belfort » n'est pas un candidat).
/// Communes dont le nom est aussi un mot courant (« Tours de garde »,
/// « Nuits de garde », « Orange », « Sens »). Elles ne comptent comme lieu
/// qu'après une préposition ou un verbe de lieu (« à Tours », « habite
/// Orange ») (P2-136 : 190 extractions de lieu à tort sur le corpus témoin
/// de QI, toutes de ce type). Liste écrite par le projet ; elle recoupe en
/// partie les leurres du corpus témoin.
const Set<String> _homonymesCourants = {
  'tours', 'nuits', 'orange', 'plaine', 'pont', 'ville', 'mer', 'sens', //
  'bar', 'ham', 'vic', 'lit', 'mars', 'mai', 'août', 'sète', 'condé', //
  'gap', 'bourg', 'port', 'puy', 'roche', 'rive', 'lac', 'val', 'bois', //
};

/// Mots courants que la référence publique porte aussi pour commune
/// (« Son », « Aucun », « Salles », « La Réunion », « ARS »…) et qui, lus comme
/// un lieu, fabriquent un quasi-identifiant fantôme (P2-302, décision du
/// 26 novembre, point 6 ; mesure `agent/specs/P2-287.md` : un seul de ces mots
/// en tête de phrase faisait passer un rapport de `evalue` à `nonEvaluable`).
///
/// Un mot de la liste n'est un lieu que s'il suit, **en minuscules**, un
/// locatif (« né à La Réunion », « habite à Fontaine ») ; en titre
/// (« Planning Des Salles »), en tête de phrase ou après un mot quelconque, il
/// n'est pas lu. **La liste ne connaît que ce qu'elle contient** : elle est
/// écrite d'après les mots observés dans les corpus synthétiques du dépôt et
/// la sonde de 112 mots de P2-287, pas d'après un dictionnaire ; tout autre
/// mot courant homonyme d'une commune reste lu comme un lieu. Et un vrai lieu
/// de la liste écrit sans locatif en minuscules (« Domicile : Fontaine ») est
/// perdu : coût assumé, écrit dans `LIMITES.md`. Extensible : ajouter un mot,
/// en minuscules, revient à parier qu'il est plus souvent un mot courant
/// qu'un lieu dans le texte du soin. « Chevrier » (3 documents du corpus
/// adversarial, patronyme sans civilité) n'y est volontairement pas : c'est
/// une vraie commune lue comme telle ailleurs (« Mme Verdier, Chevrier (74) »).
const Set<String> motsCourantsSansLieu = {
  // Mots observés dans les corpus de documents (P2-287 § 3).
  'salles', 'la réunion', 'ars', 'le plan', 'linge', 'avril', 'aucun', //
  'cours', //
  // « Plan » seul est aussi une commune : sans lui, exclure « Le Plan »
  // laissait « Plan » comme lieu (le test le montre).
  'plan', //
  // Mots de la sonde isolée de P2-287 lus comme un lieu en tête de phrase.
  'contre', 'doux', 'fontaine', 'grand', 'long', 'mont', 'place', 'rue', //
  'son', 'vaux', 'vers', 'vieux', //
};

/// Un locatif **en minuscules** juste avant le mot : seul cas où un mot de
/// [motsCourantsSansLieu] reste un lieu. Sensible à la casse : « De La
/// Réunion » ou « EN COURS » (titres) ne comptent pas.
final RegExp _locatifMinuscule = RegExp(
  r"(?:^|[^\p{L}])(?:à|a|de|d'|d’|en|vers|près de|habite|vit|né|née|"
  r'originaire de|domicilié|domiciliée|résidant|réside)[ \t\u00A0]*$',
  unicode: true,
);

/// Vrai si [nom], lu à [debut] dans [text], est un mot courant de la liste
/// sans locatif en minuscules devant : ce n'est pas un lieu.
bool _motCourantSansLieu(String text, int debut, String nom) =>
    motsCourantsSansLieu.contains(nom.toLowerCase()) &&
    !_locatifMinuscule
        .hasMatch(text.substring(debut > 30 ? debut - 30 : 0, debut));

final RegExp _locatifAvant = RegExp(
  r"(?:^|[^\p{L}])(?:à|a|de|d'|d’|en|vers|près de|habite|vit|né|née|"
  r'originaire de|domicilié|domiciliée|résidant|réside)[ \t\u00A0]*$',
  unicode: true,
  caseSensitive: false,
);

/// Lieu d'un **événement**, pas d'une personne : « la réunion aura lieu à
/// Brest », « se tiendra à Dijon », « organisée à Lille » (P2-142 : les 57
/// extractions à tort restantes du corpus témoin de QI après P2-136).
final RegExp _lieuEvenement = RegExp(
  r'(?:(?:aura|a eu|avait|ont eu|auront) lieu|se tiendra|se tiendront|'
  r"s'est tenue?s?|s’est tenue?s?|se déroulera|se dérouleront|"
  r'organisée?s?|prévue?s?) (?:à|au|en)[ \t\u00A0]+$',
  caseSensitive: false,
);

/// Ce qui, juste avant un mot capitalisé, en fait le **nom d'une personne**
/// et non un lieu (P2-175) : une civilité ou un titre, suivis au plus d'un
/// prénom (« Monsieur Chevrier », « Le Dr Chevrier », « Mme Camille
/// Chevrier »). Les 43 et 33 lieux extraits à tort des corpus QI réaliste et
/// adversarial étaient tous un patronyme homonyme d'une commune. Seuls des
/// blancs séparent la civilité du nom : « Le Dr Perrot, Dijon » garde Dijon.
final RegExp _civiliteAvant = RegExp(
  r'(?:^|[^\p{L}])(?:M\.|MM\.|Mme|Mmes|Mlle|Mr|Monsieur|Madame|Mademoiselle|'
  r'Dr|Dre|Docteur|Docteure|Pr|Professeur|Professeure|Me|Maître)\.?'
  r"[ \t\u00A0]+(?:\p{Lu}[\p{L}'’-]*[ \t\u00A0]+)?$",
  unicode: true,
);

/// Un article puis un nom commun juste avant un mot capitalisé : un métier
/// ou une fonction suivis du nom de la personne (« l'aide-soignante
/// Chevrier », « le directeur Chevrier »). Par `Ecluse.redact`, un nom sans
/// civilité n'est pas masqué : c'étaient les 2 lieux à tort restants sur 400
/// documents de l'adversarial.
final RegExp _nomCommunAvant = RegExp(
  r"(?:^|[^\p{L}])(?:[Ll]['’]|[Ll]e |[Ll]a |[Uu]n |[Uu]ne )"
  r'(\p{Ll}[\p{Ll}-]*)[ \t\u00A0]+$',
  unicode: true,
);

/// Noms communs qui annoncent un lieu, pas une personne : « la commune
/// Chevrier », « le village Chevrier ».
const Set<String> _nomsDeLieu = {
  'ville', 'commune', 'village', 'bourg', 'hameau', 'agglomération', //
  'métropole', 'secteur', 'canton', 'localité', 'municipalité', 'mairie', //
};

bool _nomDePersonne(String avant) {
  if (_civiliteAvant.hasMatch(avant)) return true;
  final m = _nomCommunAvant.firstMatch(avant);
  return m != null && !_nomsDeLieu.contains(m.group(1));
}

List<QiSpan> _lieuSpans(EcluseReference ref, String text) {
  // « œ » et « æ » font partie du mot (« Vandœuvre-lès-Nancy » était lu
  // « Nancy »).
  final mots = RegExp(r"[A-ZÀ-ÝŒÆ][\wÀ-ÿœŒæÆ'-]*").allMatches(text).toList();
  // Entre deux mots à majuscule d'un même nom : des blancs, au plus un tiret
  // isolé ou une parenthèse ouvrante, et les particules en minuscules
  // (« Argences en Aubrac », « Sarroux - Saint Julien »). Sans elles, seul un
  // mot du nom était lu, donc une autre commune (P2-930). La suite entière
  // doit ensuite nommer une commune.
  final liaison = RegExp(
    r'^[ \u00A0\u202F]+(?:-[ \u00A0\u202F]+|\()?'
    r'(?:\p{Ll}+(?:[ \u00A0\u202F]+|[\x27’]))*$',
    unicode: true,
  );
  final candidats = <QiSpan>[];
  for (var i = 0; i < mots.length; i++) {
    for (var longueur = 1;
        longueur <= 5 && i + longueur <= mots.length;
        longueur++) {
      var contigus = true;
      for (var k = 0; k < longueur - 1; k++) {
        final entre = text.substring(mots[i + k].end, mots[i + k + 1].start);
        if (!liaison.hasMatch(entre)) {
          contigus = false;
          break;
        }
      }
      if (!contigus) break;
      final start = mots[i].start;
      var end = mots[i + longueur - 1].end;
      // « Château-Chinon (Campagne) » : la parenthèse fermante est du nom.
      if (end < text.length &&
          text[end] == ')' &&
          text.substring(start, end).contains('(')) {
        end++;
      }
      final nom = text.substring(start, end);
      final communes = ref.geo.communesByName(nom);
      if (communes.isEmpty) continue;
      if (_homonymesCourants.contains(nom.toLowerCase()) &&
          !_locatifAvant
              .hasMatch(text.substring(start > 30 ? start - 30 : 0, start))) {
        continue;
      }
      if (_motCourantSansLieu(text, start, nom)) continue;
      if (_lieuEvenement
          .hasMatch(text.substring(start > 40 ? start - 40 : 0, start))) {
        continue;
      }
      if (_nomDePersonne(text.substring(start > 60 ? start - 60 : 0, start))) {
        continue;
      }
      Qi? qi;
      if (communes.length == 1) {
        qi = Qi(QiType.lieu, communes.single.code);
      } else {
        final prudent = LieuAmbigu(nom, communes).plusPetite;
        if (prudent != null) qi = Qi(QiType.lieu, prudent.code);
      }
      candidats.add(QiSpan(
        type: QiType.lieu,
        start: start,
        end: end,
        text: nom,
        qi: qi,
        candidats: communes,
      ));
    }
  }
  return _sansChevauchement(candidats);
}

/// Même règle que [extractAge] (« N ans », 0 à 120), avec positions : le span
/// couvre les chiffres, l'espace éventuel (insécable compris) et « ans ».
List<QiSpan> _ageSpans(String text) => [
      for (final (start, end, qi) in _ages(text))
        QiSpan(
          type: QiType.age,
          start: start,
          end: end,
          text: text.substring(start, end),
          qi: qi,
        ),
    ];

/// « né en 1944 », « née en 1944 », « né(e) en 1944 ».
final RegExp _naissanceEnAnnee = RegExp(
  r'(?<![\p{L}\p{N}])(?:née?|né\(e\))[ \t\u00A0]+en[ \t\u00A0]+'
  r'((?:19|20)\d\d)(?![\p{L}\p{N}]|-\d)',
  unicode: true,
  caseSensitive: false,
);

/// Ce qui, juste avant « né en », désigne la personne décrite : un mot qui la
/// nomme ou un jeton de nom.
final RegExp _ancreDePersonne = RegExp(
  r'(?:(?<![\p{L}\p{N}-])(?:homme|femme|monsieur|madame|mme|mlle|m\.|'
  r'patiente?|résidente?|usager|usagère|habitante?|salariée?|bénéficiaire|'
  r'personne|veuve?)|\[NOM_[0-9.]+\])'
  r'[ \t\u00A0]*,?[ \t\u00A0]*(?:est[ \t\u00A0]+)?$',
  unicode: true,
  caseSensitive: false,
);

/// La naissance d'un proche n'est pas celle de la personne décrite.
final RegExp _naissanceDUnProche = RegExp(
  r'(?<![\p{L}\p{N}])(?:'
  r'(?:son|sa|ses|mon|ma|mes|leur|leurs|votre|vos)[ \t\u00A0]+'
  r'(?:[\p{L}-]+[ \t\u00A0]+)?'
  r'(?:fils|fille|enfant|mari|femme|époux|épouse|frère|sœur|soeur|père|mère|'
  r'conjointe?|compagne|compagnon|neveu|nièce|ami|amie)(?![\p{L}])'
  r'|(?:fils|fille|enfant|mari|femme|époux|épouse|frère|sœur|soeur|père|mère|'
  r'conjointe?|compagne|compagnon|neveu|nièce)[ \t\u00A0]+'
  r'(?:de[ \t\u00A0]|du[ \t\u00A0]|d[’\x27]))[^.;\n]*$',
  unicode: true,
  caseSensitive: false,
);

final RegExp _pronomSujet = RegExp(
  r'(?<![\p{L}\p{N}])(?:il|elle)[ \t\u00A0]+(?:est[ \t\u00A0]+)$',
  unicode: true,
  caseSensitive: false,
);

/// Une personne déjà nommée plus haut, pour que « il », « elle » la désigne.
final RegExp _personneCitee = RegExp(
  r'(?<![\p{L}\p{N}])(?:homme|femme|monsieur|madame|mme|mlle|m\.|patiente?|'
  r'résidente?)(?![\p{L}])|\[NOM_[0-9.]+\]',
  unicode: true,
  caseSensitive: false,
);

/// « Né en 1944. » en tête de ligne, sans rien qui dise de quoi l'on parle.
final RegExp _suiteDeFiche = RegExp(
  r'^(?:[ \t\u00A0]+à[ \t\u00A0]+\p{Lu}[\p{L}-]*)?[ \t\u00A0]*'
  r'(?:[.;\n]|$|,[ \t\u00A0]*(?:il|elle)(?![\p{L}]))',
  unicode: true,
);

/// Les « né en AAAA » dont le texte dit qu'il s'agit de la personne décrite
/// (P2-1514). La règle est **étroite** : une année non reconnue reste signalée
/// non comptée (P2-1452), une année comptée à tort fausserait F.
List<(int, int, int)> _naissancesEnAnnee(String text) {
  final trouvees = <(int, int, int)>[];
  for (final m in _naissanceEnAnnee.allMatches(text)) {
    final avant = text.substring(m.start > 80 ? m.start - 80 : 0, m.start);
    if (_naissanceDUnProche.hasMatch(avant)) continue;
    final ligne = avant.substring(avant.lastIndexOf('\n') + 1).trim();
    final finDeFiche = _suiteDeFiche.hasMatch(text.substring(
        m.end, m.end + 40 < text.length ? m.end + 40 : text.length));
    final enTete =
        ligne.isEmpty && (m.start <= 80 || avant.contains('\n')) && finDeFiche;
    final pronom = _pronomSujet.firstMatch(avant);
    final designe = enTete ||
        _ancreDePersonne.hasMatch(avant) ||
        (pronom != null &&
            (avant.substring(0, pronom.start).trim().isEmpty &&
                    m.start <= 80 &&
                    finDeFiche ||
                _personneCitee.hasMatch(avant.substring(0, pronom.start))));
    if (designe) trouvees.add((m.start, m.end, int.parse(m.group(1)!)));
  }
  return trouvees;
}

/// Vrai si le texte dit l'année de naissance de la personne décrite.
bool ditUneAnneeDeNaissance(String text) => _naissancesEnAnnee(text).isNotEmpty;

/// Sans âge écrit, l'année de naissance en tient lieu : les deux âges
/// possibles à [reference], jamais un seul. À cheval sur deux décennies, le
/// palier est 2 : la tranche de dix ans du palier 1 n'en contiendrait qu'un.
List<QiSpan> _spansDeNaissance(String text, ReferenceDate reference) => [
      for (final (start, end, annee) in _naissancesEnAnnee(text))
        if (agesFromBirthYear(annee, reference) case (final lo, final hi))
          QiSpan(
            type: QiType.age,
            start: start,
            end: end,
            text: text.substring(start, end),
            qi: Qi(QiType.age, '$lo-$hi', level: lo ~/ 10 == hi ~/ 10 ? 1 : 2),
          ),
    ];

/// Extrait les QI du texte **avec leur position**, sans exception pour une
/// entrée quelconque.
///
/// Différences voulues avec [extractQis] (qui reste inchangée) : mots-clés
/// cherchés comme mots entiers, plus long candidat seulement quand plusieurs se
/// recouvrent, nom de lieu contigu (sans ponctuation entre ses mots). Mêmes
/// vocabulaires, mêmes règles d'âge et de commune ambiguë (la plus petite
/// commune homonyme, par prudence). Le **rappel** n'est pas élargi ici.
///
/// Avec [dateDeReference], « né en 1944 » donne une tranche d'âge quand aucun
/// âge n'est écrit (P2-1514). Écluse ne lit jamais l'horloge.
QiSpanExtraction extractQiSpans(EcluseReference ref, String text,
    {ReferenceDate? dateDeReference}) {
  final lieux = _sansChevauchement([
    ..._lieuSpans(ref, text),
    for (final (m, qi) in _departements(ref, text))
      QiSpan(
        type: QiType.lieu,
        start: m.start,
        end: m.end,
        text: m.group(0)!,
        qi: qi,
      ),
    for (final (m, qi) in _regions(ref, text))
      QiSpan(
        type: QiType.lieu,
        start: m.start,
        end: m.end,
        text: m.group(0)!,
        qi: qi,
      ),
  ]);
  final avertissements = <String>[
    for (final l in lieux.where((l) => l.ambigu)) _avertissementLieuAmbigu(l),
  ];
  var ages = _ageSpans(text);
  if (ages.isEmpty && dateDeReference != null) {
    ages = _spansDeNaissance(text, dateDeReference);
  }
  final spans = [..._professionSpans(text), ...lieux, ...ages]
    ..sort((a, b) => a.start - b.start);
  return QiSpanExtraction(spans, avertissements);
}

String _avertissementLieuAmbigu(QiSpan lieu) {
  final prudent = LieuAmbigu(lieu.text, lieu.candidats).plusPetite;
  return 'Lieu « ${lieu.text} » ambigu (${lieu.candidats.length} communes de ce '
      'nom) : estimation faite sur la plus petite '
      '(${prudent?.libelle ?? "population inconnue"}, '
      'dép. ${prudent?.dep ?? "?"}) par prudence.';
}
