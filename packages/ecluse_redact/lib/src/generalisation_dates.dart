import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:ecluse_reid/ecluse_reid.dart';

import 'ecluse.dart';
import 'generalisation.dart' show GeneralisationException;
import 'redact_result.dart';
import 'risque.dart';
import 'table_de_correspondance.dart';
import 'tokenizer.dart' show entityTypeLabel;

/// Paliers auxquels une date de naissance peut être relâchée (P2-445, spec
/// P2-443 T2, décisions « P2-07 » n° 2 à 4 de `DECISIONS.md`).
///
/// Du plus précis au plus général. Le **retrait** n'en est pas un : garder le
/// jeton (`[DATE_NAISSANCE_n]`) *est* le retrait, et c'est le comportement par
/// défaut.
enum PalierDate {
  /// Mois et année (« mars 1958 »).
  moisAnnee,

  /// Année (« 1958 »).
  annee,

  /// Tranche d'âge de cinq ans à la date de référence (« 60-64 ans »), « 85
  /// ans et plus » à partir du palier des grands âges.
  trancheAge,

  /// Décennie (« années 1950 »).
  decennie,
}

/// Une date de naissance que l'on n'a pas pu proposer, et pourquoi (règle 4 de
/// `CLAUDE.md` : jamais de silence). Le jeton **reste en place** dans le texte.
///
/// Ni la date ni aucune de ses composantes n'entrent dans cet objet : le motif
/// est une phrase fixe et le jeton ne dit rien de la valeur.
final class DateRefusee {
  const DateRefusee({required this.jeton, required this.motif});

  /// Jeton resté dans le texte masqué (`[DATE_NAISSANCE_1]`).
  final String jeton;

  /// Phrase fixe : valeur illisible, année sur deux chiffres, date inexistante,
  /// postérieure à la référence, ou absente de la table.
  final String motif;

  @override
  String toString() => 'DateRefusee($jeton)';
}

/// Les paliers proposés pour un jeton de date de naissance, avec le libellé
/// exact qui serait écrit à sa place (un libellé par palier).
///
/// **Le libellé est une partie de la date** : il part chez le tiers s'il est
/// appliqué, mais cet objet ne doit pas finir dans un journal. Son `toString`
/// n'affiche rien de lui.
final class SuggestionDate {
  const SuggestionDate._({
    required this.jeton,
    required this.positions,
    required Map<PalierDate, String> libelles,
  }) : _libelles = libelles;

  /// Jeton de la table (`[DATE_NAISSANCE_1]`).
  final String jeton;

  /// Début et fin de chaque occurrence du jeton dans le **texte masqué**.
  final List<(int, int)> positions;

  final Map<PalierDate, String> _libelles;

  /// Les paliers proposés, du plus précis au plus général.
  Iterable<PalierDate> get paliers => _libelles.keys;

  /// Libellé que remplacerait le jeton au [palier], sans le mot qui le
  /// précède. `null` si ce palier n'est pas proposé.
  String? libelle(PalierDate palier) => _libelles[palier];

  @override
  String toString() =>
      'SuggestionDate($jeton, ${positions.length} position(s))';
}

/// Ce que [proposerGeneralisationsDates] rend : des propositions et des refus.
final class PropositionDates {
  const PropositionDates({required this.suggestions, required this.refusees});

  final List<SuggestionDate> suggestions;
  final List<DateRefusee> refusees;
}

/// Un choix de l'application : ce palier pour cette suggestion.
final class ChoixDate {
  const ChoixDate(this.suggestion, this.palier);

  final SuggestionDate suggestion;
  final PalierDate palier;
}

/// Propose, pour chaque jeton `[DATE_NAISSANCE_n]` du texte masqué de
/// [resultat], les paliers de [PalierDate] calculés à la [reference] fournie
/// par l'appelant. **Fonction pure** : elle ne modifie ni le résultat ni la
/// table, et ne lit jamais l'horloge (décision « P2-07 » n° 3 : aucune
/// reproductibilité sans date injectée).
///
/// Pourquoi une fonction à part et pas le rapport de risque : un jeton de date
/// n'est pas un quasi-identifiant évalué par `RiskReport` (la date est déjà
/// masquée, voir `limitesSansNer`). Relâcher le masque d'une date de naissance
/// est une **option explicite de l'appelant**, jamais déclenchée par le moteur
/// (décision n° 2).
///
/// Une valeur que l'on ne sait pas lire sans deviner est **refusée avec son
/// motif** et son jeton reste en place : année sur deux chiffres (le siècle
/// est ambigu), mois ou jour inexistant, date postérieure à [reference].
/// Le jour avant le mois (`JJ/MM/AAAA`) est la seule lecture des formes
/// numériques : le détecteur est français.
///
/// Lève [ArgumentError] (message fixe) si [reference] n'est pas une date
/// valide.
PropositionDates proposerGeneralisationsDates(
  RedactResult resultat, {
  required ReferenceDate reference,
}) {
  _verifieReference(reference);
  final suggestions = <SuggestionDate>[];
  final refusees = <DateRefusee>[];
  final jetons = _jetonsDeDate(resultat);
  // Un seul balayage du texte pour tous les jetons (P2-461) : positions
  // exactes, et occurrences que la restauration reconnaît.
  final balayage = _balaie(resultat.maskedText, jetons);
  for (final jeton in _triParApparition(jetons, balayage)) {
    final positions = balayage.positions[jeton] ?? const <(int, int)>[];
    // Une forme déformée du jeton (casse, blancs, échappements) que la
    // restauration reconnaîtrait ne peut pas être remplacée par position : le
    // jeton reste donc en place, avec un motif (jamais de silence).
    if ((balayage.restaurables[jeton] ?? 0) != positions.length) {
      refusees.add(DateRefusee(jeton: jeton, motif: _motifFormeDeformee));
      continue;
    }
    if (positions.isEmpty) continue;
    final lecture = _lire(resultat.mapping[jeton]);
    final naissance = lecture.date;
    if (naissance == null) {
      refusees.add(DateRefusee(jeton: jeton, motif: lecture.motif!));
      continue;
    }
    if (_posterieure(naissance, reference)) {
      refusees.add(DateRefusee(jeton: jeton, motif: _motifPosterieure));
      continue;
    }
    suggestions.add(SuggestionDate._(
      jeton: jeton,
      positions: positions,
      libelles: {
        for (final p in PalierDate.values) p: _libelle(naissance, p, reference),
      },
    ));
  }
  return PropositionDates(suggestions: suggestions, refusees: refusees);
}

/// Remplace, dans le texte masqué de [resultat], chaque jeton choisi par le
/// libellé de son palier. **Irréversible** : la date n'est pas écrite ailleurs
/// et la restauration rend la forme généralisée (décision du pilote sur la
/// question 4 de la spec P2-443, révisable). La table et les jetons des autres
/// entités ne changent pas.
///
/// Le mot « le » qui précède immédiatement le jeton (« née le ») est réécrit
/// avec lui : « née en 1958 », « née dans les années 1950 », « né il y a 60-64
/// ans » (même principe que la préposition d'un lieu, P2-132). Sans « le »,
/// le libellé seul prend la place du jeton.
///
/// Refus ([GeneralisationException], rien n'est appliqué) : suggestion
/// étrangère au résultat, texte masqué qui a changé depuis la proposition (nombre ou positions des
/// occurrences du jeton choisi différents de la proposition), jeton absent de la table ou date qui ne se relit plus de la même façon à
/// la [reference] donnée, palier non proposé, deux choix pour un même jeton.
/// Les messages sont fixes : aucune valeur de date n'y figure.
///
/// Si [resultat] porte un rapport de risque, [referenceRisque] est
/// **obligatoire** : le rapport est recalculé sur le texte généralisé, un
/// rapport conservé décrirait un texte qui n'est plus celui qui part.
RedactResult appliquerGeneralisationsDates(
  RedactResult resultat,
  List<ChoixDate> choisis, {
  required ReferenceDate reference,
  EcluseReference? referenceRisque,
}) {
  _verifieReference(reference);
  if (choisis.isEmpty) return resultat;
  if (resultat.risque != null && referenceRisque == null) {
    throw const GeneralisationException(
        'rapport de risque présent : fournir referenceRisque pour le '
        'recalculer');
  }
  final texte = resultat.maskedText;
  final vus = <String>{};
  final remplacements = <(int, int, String)>[];
  // Un seul balayage pour tous les jetons choisis (P2-461) : un balayage par
  // choix rendait le coût quadratique (jetons × taille du texte).
  final balayage =
      _balaie(texte, {for (final c in choisis) c.suggestion.jeton});
  for (final choix in choisis) {
    final s = choix.suggestion;
    if (!vus.add(s.jeton)) {
      throw const GeneralisationException('deux choix pour le même jeton');
    }
    final attendu = s.libelle(choix.palier);
    if (attendu == null) {
      throw const GeneralisationException('palier non proposé');
    }
    // Relecture à l'application : la proposition ne vaut que pour cette
    // table, ce texte et cette date de référence.
    final lecture = _lire(resultat.mapping[s.jeton]);
    final naissance = lecture.date;
    if (naissance == null ||
        _posterieure(naissance, reference) ||
        _libelle(naissance, choix.palier, reference) != attendu) {
      throw const GeneralisationException(
          'suggestion étrangère à ce résultat ou à cette date de référence');
    }
    // Les occurrences du jeton doivent être exactement celles de la
    // proposition : une occurrence ajoutée après coup resterait en place et se
    // restaurerait en date exacte, alors que l'application croit le jeton
    // généralisé. Nombre et positions, sans rien citer du texte.
    final actuelles = balayage.positions[s.jeton] ?? const <(int, int)>[];
    if (actuelles.length != s.positions.length ||
        (balayage.restaurables[s.jeton] ?? 0) != s.positions.length) {
      throw const GeneralisationException(
          'occurrences du jeton différentes de la proposition : le texte '
          'masqué a changé');
    }
    for (var i = 0; i < actuelles.length; i++) {
      if (actuelles[i] != s.positions[i]) {
        throw const GeneralisationException(
            'occurrences du jeton différentes de la proposition : le texte '
            'masqué a changé');
      }
    }
    for (final (debut, fin) in s.positions) {
      if (debut < 0 || fin > texte.length || debut >= fin) {
        throw const GeneralisationException('position hors du texte masqué');
      }
      if (texte.substring(debut, fin) != s.jeton) {
        throw const GeneralisationException(
            'position périmée : le texte masqué a changé');
      }
      remplacements.add(_avecLe(texte, debut, fin, choix.palier, attendu));
    }
  }
  remplacements.sort((a, b) => a.$1.compareTo(b.$1));
  for (var i = 1; i < remplacements.length; i++) {
    if (remplacements[i].$1 < remplacements[i - 1].$2) {
      throw const GeneralisationException('positions qui se chevauchent');
    }
  }
  final sortie = StringBuffer();
  var curseur = 0;
  for (final (debut, fin, libelle) in remplacements) {
    sortie
      ..write(texte.substring(curseur, debut))
      ..write(libelle);
    curseur = fin;
  }
  sortie.write(texte.substring(curseur));
  final generalise = sortie.toString();
  return RedactResult(
    maskedText: generalise,
    mapping: resultat.mapping,
    entities: resultat.entities,
    warnings: resultat.warnings,
    risque: referenceRisque == null
        ? null
        : evaluerRisque(referenceRisque, generalise),
    manuelles: resultat.manuelles,
  );
}

/// Comme [appliquerGeneralisationsDates], avec une trace dans [journal]
/// (P2-446 pour le schéma, P2-445 pour la date) : une entrée `generalisation`
/// compte les occurrences relâchées **par palier** (`date_naissance.1` à
/// `.4`), jamais la date, son libellé, le texte ni la position.
///
/// Mêmes garanties que `appliquerGeneralisationsJournalisees` : l'entrée est
/// écrite **avant** que le texte soit rendu (si l'écriture échoue, l'exception
/// du journal remonte et l'appelant n'obtient pas le texte), un refus
/// ([GeneralisationException]) n'écrit rien, et sans choix rien n'est écrit.
/// Sans cet appel, rien ne change : l'application qui appelle
/// [appliquerGeneralisationsDates] directement ne laisse aucune trace.
Future<RedactResult> appliquerGeneralisationsDatesJournalisees(
  RedactResult resultat,
  List<ChoixDate> choisis, {
  required ReferenceDate reference,
  required JournalAudit journal,
  EcluseReference? referenceRisque,
}) async {
  final rendu = appliquerGeneralisationsDates(resultat, choisis,
      reference: reference, referenceRisque: referenceRisque);
  if (choisis.isEmpty) return rendu;
  final comptes = <String, int>{};
  for (final c in choisis) {
    // Palier = rang dans l'échelle (mois-année 1 … décennie 4).
    final cle =
        FormesAudit.cleGeneralisation('date_naissance', c.palier.index + 1);
    comptes[cle] = (comptes[cle] ?? 0) + c.suggestion.positions.length;
  }
  await journal.enregistrerGeneralisations(
      moteur: Ecluse.descriptionMoteur(), comptes: comptes);
  return rendu;
}

const String _motifPosterieure = 'date postérieure à la date de référence';

void _verifieReference(ReferenceDate reference) {
  final (a, m, j) = reference;
  try {
    BirthDate(a, m, j);
  } on ArgumentError {
    // Message fixe : la date de référence n'est pas secrète, mais le motif
    // reste le même quel que soit le champ fautif.
    throw ArgumentError('date de référence invalide', 'reference');
  }
}

/// Jetons de date de naissance de la table, dans l'ordre d'apparition dans le
/// texte masqué.
List<String> _jetonsDeDate(RedactResult r) {
  final prefixe = '[${entityTypeLabel(EntityType.dateNaissance)}_';
  final jetons = [
    for (final j in r.mapping.jetons)
      if (j.startsWith(prefixe)) j,
  ];
  return jetons;
}

/// [jetons] dans l'ordre de leur première occurrence exacte dans le texte
/// masqué ; les absents (rang -1) en tête, dans l'ordre de la table. Rang
/// calculé par le balayage (P2-461) : un `indexOf` par comparaison relisait
/// tout le texte à chaque comparaison.
List<String> _triParApparition(List<String> jetons, _Balayage b) {
  int rang(String j) => b.positions[j]?.first.$1 ?? -1;
  final indexes = List<int>.generate(jetons.length, (i) => i);
  indexes.sort((x, y) {
    final c = rang(jetons[x]).compareTo(rang(jetons[y]));
    return c != 0 ? c : x.compareTo(y);
  });
  return [for (final i in indexes) jetons[i]];
}

/// Motif fixe du refus d'un jeton écrit sous une forme déformée.
const _motifFormeDeformee =
    'jeton écrit sous une forme déformée que la restauration reconnaît : il '
    'reste en place';

/// Résultat d'un balayage du texte masqué pour un ensemble de jetons.
final class _Balayage {
  /// Occurrences **exactes** de chaque jeton, dans l'ordre du texte.
  final Map<String, List<(int, int)>> positions;

  /// Occurrences de chaque jeton **telles que la restauration les reconnaît**
  /// (casse, blancs, soulignements, échappements : voir
  /// [tolerantTokenPattern]).
  final Map<String, int> restaurables;

  const _Balayage(this.positions, this.restaurables);
}

/// Balaie [texte] **une seule fois** pour tous les [jetons] (P2-461).
///
/// Positions exactes : un `indexOf` du préfixe de date, puis le segment
/// jusqu'au premier `]` est cherché dans l'ensemble des jetons (un jeton ne
/// contient aucun `]`). Le balayage reprend un caractère plus loin, comme un
/// `indexOf` successif le ferait pour chaque jeton.
///
/// Occurrences restaurables : le comptage passe par [Ecluse.restore] elle-même
/// et non par une copie de son motif : la reconnaissance ne peut donc pas
/// diverger de celle de la restauration (sonde de #795, 2e passage). Chaque
/// jeton est remplacé par un marqueur propre `début + rang + fin`, fait de
/// deux caractères d'usage privé que le texte ne contient pas ; la valeur
/// réelle n'est pas lue. La restauration est en une passe et ne relit jamais
/// une valeur insérée : un jeton ne peut être reconnu que par son propre
/// segment, et deux jetons distincts ne reconnaissent jamais le même segment
/// (les numéros sont comparés exactement, `[NOM_1]` ne vaut pas `[NOM_10]`).
_Balayage _balaie(String texte, Iterable<String> jetons) {
  final liste = jetons.toSet().toList();
  final positions = <String, List<(int, int)>>{};
  if (liste.isEmpty) return const _Balayage({}, {});
  final connus = liste.toSet();
  const prefixe = '[DATE_NAISSANCE_';
  var i = texte.indexOf(prefixe);
  while (i >= 0) {
    final fermante = texte.indexOf(']', i);
    if (fermante < 0) break;
    final segment = texte.substring(i, fermante + 1);
    if (connus.contains(segment)) {
      (positions[segment] ??= []).add((i, fermante + 1));
    }
    i = texte.indexOf(prefixe, i + 1);
  }
  // Deux caractères d'usage privé absents du texte.
  var code = 0xE000;
  int libre() {
    while (texte.contains(String.fromCharCode(code))) {
      code++;
    }
    return code++;
  }

  final debut = String.fromCharCode(libre());
  final fin = String.fromCharCode(libre());
  final restaure = Ecluse.restore(
    texte,
    TableDeCorrespondance.depuis({
      for (var k = 0; k < liste.length; k++) liste[k]: '$debut$k$fin',
    }),
  );
  final restaurables = <String, int>{};
  final marqueur =
      RegExp('${RegExp.escape(debut)}([0-9]+)${RegExp.escape(fin)}');
  for (final m in marqueur.allMatches(restaure)) {
    final jeton = liste[int.parse(m[1]!)];
    restaurables[jeton] = (restaurables[jeton] ?? 0) + 1;
  }
  return _Balayage(positions, restaurables);
}

bool _posterieure(BirthDate naissance, ReferenceDate reference) {
  final (a, m, j) = reference;
  if (naissance.year != a) return naissance.year > a;
  if (naissance.month != m) return naissance.month > m;
  return naissance.day > j;
}

const _moisFr = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

String _libelle(BirthDate n, PalierDate palier, ReferenceDate reference) =>
    switch (palier) {
      PalierDate.moisAnnee => '${_moisFr[n.month - 1]} ${n.year}',
      PalierDate.annee => '${n.year}',
      PalierDate.decennie => 'années ${(n.year ~/ 10) * 10}',
      PalierDate.trancheAge => _trancheAge(ageOn(n, reference)),
    };

String _trancheAge(int age) => age >= oldestAgeThreshold
    ? '$oldestAgeThreshold ans et plus'
    : '${formatAgeRange(band5(age))} ans';

/// Réécrit le « le » qui précède le jeton avec le libellé (« née le » →
/// « née en 1958 »). Un autre contexte (« date de naissance : ») garde le
/// libellé seul.
(int, int, String) _avecLe(
    String texte, int debut, int fin, PalierDate palier, String libelle) {
  // Fenêtre de 8 unités avant le jeton (P2-461) : le motif ne regarde que
  // « le », une espace et le caractère qui précède (2 unités au plus). Relire
  // tout le texte avant le jeton, pour chaque jeton, rendait le coût
  // quadratique. Une coupure au début de la fenêtre ne peut ni créer ni
  // masquer une correspondance : elle tombe loin des 5 unités qui comptent.
  final decalage = debut > 8 ? debut - 8 : 0;
  final avant = texte.substring(decalage, debut);
  final m = RegExp(r'(^|[^\p{L}\p{N}])([Ll]e)[   ]$', unicode: true)
      .firstMatch(avant);
  if (m == null) return (debut, fin, libelle);
  final majuscule = m.group(2) == 'Le';
  final lien = switch (palier) {
    PalierDate.moisAnnee || PalierDate.annee => 'en ',
    PalierDate.decennie => 'dans les ',
    PalierDate.trancheAge => 'il y a ',
  };
  final debutLe = decalage + m.end - m.group(2)!.length - 1;
  return (
    debutLe,
    fin,
    '${majuscule ? _majuscule(lien) : lien}$libelle',
  );
}

String _majuscule(String s) => s[0].toUpperCase() + s.substring(1);

/// Résultat de la lecture d'une valeur de date : la date, ou le motif du
/// refus (jamais les deux).
final class _Lecture {
  const _Lecture.ok(BirthDate this.date) : motif = null;
  const _Lecture.refus(String this.motif) : date = null;

  final BirthDate? date;
  final String? motif;
}

const _illisible = 'date illisible : format non reconnu';
const _deuxChiffres = 'année sur deux chiffres : le siècle est ambigu';
const _inexistante = 'date inexistante au calendrier';
const _absente = 'valeur absente de la table';

const _mois = <String, int>{
  'janvier': 1, 'janv': 1, 'jan': 1, 'january': 1, //
  'février': 2, 'fevrier': 2, 'févr': 2, 'fevr': 2, 'fév': 2, 'fev': 2,
  'feb': 2, 'february': 2, //
  'mars': 3, 'mar': 3, 'march': 3, //
  'avril': 4, 'avr': 4, 'apr': 4, 'april': 4, //
  'mai': 5, 'may': 5, //
  'juin': 6, 'jun': 6, 'june': 6, //
  'juillet': 7, 'juil': 7, 'jul': 7, 'july': 7, //
  'août': 8, 'aout': 8, 'aug': 8, 'august': 8, //
  'septembre': 9, 'sept': 9, 'sep': 9, 'september': 9, //
  'octobre': 10, 'oct': 10, 'october': 10, //
  'novembre': 11, 'nov': 11, 'november': 11, //
  'décembre': 12, 'decembre': 12, 'déc': 12, 'dec': 12, 'december': 12,
};

/// Lit [valeur], telle que le détecteur de dates de naissance l'a repérée.
_Lecture _lire(String? valeur) {
  if (valeur == null) return const _Lecture.refus(_absente);
  final v = valeur.replaceAll(RegExp(r'[  \t]'), ' ').trim().toLowerCase();
  String? j, mo, a;
  RegExpMatch? m;
  if ((m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(v)) != null) {
    a = m!.group(1);
    mo = m.group(2);
    j = m.group(3);
  } else if ((m = RegExp(r'^(\d{2})(\d{2})(\d{4})$').firstMatch(v)) != null) {
    j = m!.group(1);
    mo = m.group(2);
    a = m.group(3);
  } else if ((m =
          RegExp(r'^(\d{1,2}) ?[/\-.] ?(\d{1,2}) ?[/\-.] ?(\d{4}|\d{2})$')
              .firstMatch(v)) !=
      null) {
    j = m!.group(1);
    mo = m.group(2);
    a = m.group(3);
  } else if ((m = RegExp(r'^(\d{1,2}) +(\d{1,2}) +(\d{4})$').firstMatch(v)) !=
      null) {
    j = m!.group(1);
    mo = m.group(2);
    a = m.group(3);
  } else if ((m =
          RegExp(r'^(\d{1,2})(?:er|ᵉʳ)? +([a-zéûèôîç]+)\.? +(\d{4}|\d{2})$')
              .firstMatch(v)) !=
      null) {
    j = m!.group(1);
    final numero = _mois[m.group(2)!];
    if (numero == null) return const _Lecture.refus(_illisible);
    mo = '$numero';
    a = m.group(3);
  }
  if (j == null || mo == null || a == null) {
    return const _Lecture.refus(_illisible);
  }
  if (a.length != 4) return const _Lecture.refus(_deuxChiffres);
  try {
    return _Lecture.ok(BirthDate(int.parse(a), int.parse(mo), int.parse(j)));
  } on ArgumentError {
    return const _Lecture.refus(_inexistante);
  }
}
