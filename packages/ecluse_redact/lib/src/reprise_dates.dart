import 'package:ecluse_core/ecluse_core.dart';

/// P2-1888 : une date de naissance masquée revenait en clair plus loin,
/// écrite à l'identique ou autrement (« Rappel : 12 mars 1948 ») : le tiers
/// recevait le jeton **et** la valeur. Toute date du même jour qu'une
/// naissance masquée, dans ce texte ou dans le dossier, est donc masquée.
/// Coût accepté : un événement tombé le même jour l'est aussi (`LIMITES.md`).

/// Un jour lu : [annee] à quatre chiffres, ou à deux (le siècle est ignoré).
typedef JourEcrit = ({int jour, int mois, int annee});

const _mois = [
  'janv(?:ier|\\.)?', 'f[ée]vr?(?:ier|\\.)?', 'mar(?:s|\\.)', 'avr(?:il|\\.)?',
  'mai', //
  'juin', 'juil(?:let|\\.)?', 'ao[ûu]t', 'sept(?:embre|\\.)?',
  'oct(?:obre|\\.)?', 'nov(?:embre|\\.)?', 'd[ée]c(?:embre|\\.)?',
];

const _b = r'[ ]';
const _bl = r'[ \r\n]';

/// [text] aux blancs et chiffres ramenés à leur forme simple, **de même
/// longueur** : les positions restent celles de [text].
String _simple(String text) =>
    text.replaceAllMapped(RegExp(r'[\t\u00A0\u2007\u2009\u202F\uFF10-\uFF19]'),
        (m) {
      final c = m[0]!.codeUnitAt(0);
      return c >= 0xFF10 ? '${c - 0xFF10}' : ' ';
    });

/// Toutes les écritures d'un jour, en une seule expression aux blancs bornés.
/// Lue sur un texte passé par [_simple].
final RegExp _date = RegExp(
  r'(?<![0-9])(?:'
  // jj/mm/aaaa ; les deux séparateurs peuvent différer (« 12/03-1948 »).
  '([0-9]{1,2})$_b{0,2}[/.\\- ]$_b{0,2}([0-9]{1,2})$_b{0,2}[/.\\- ]$_b{0,2}'
  r'([0-9]{4})(?![0-9])'
  // jj/mm/aa : le même séparateur deux fois, rien de collé ensuite.
  '|([0-9]{1,2})$_b{0,2}([/.\\- ])$_b{0,2}([0-9]{1,2})$_b{0,2}\\5$_b{0,2}'
  r'([0-9]{2})(?![0-9]|[/.\-][0-9])'
  // aaaa-mm-jj.
  r'|((?:19|20)[0-9]{2})([/.\- ])([0-9]{1,2})\9([0-9]{1,2})(?![0-9])'
  // « 12 mars 1948 », « 12-mars-1948 », « 1er mars 48 ».
  '|([0-9]{1,2})(?:er|ᵉʳ)?(?:$_bl{0,3}|-)(${_mois.join('|')})(?:$_bl{0,3}|-)'
  r'([0-9]{4}|[0-9]{2})(?![0-9])'
  // Huit chiffres collés (HL7).
  // Une heure HL7 ou ISO peut suivre (« 19480312T0800 », « 19480312083000 »).
  r'|(?<![A-Za-z])([0-9]{8})'
  r'(?:(?![A-Za-z0-9])|(?=T[0-9]|(?:[0-9]{4}|[0-9]{6})(?![0-9])))'
  r')',
  caseSensitive: false,
);

final List<RegExp> _moisLus = [
  for (final m in _mois) RegExp('^(?:$m)\$', caseSensitive: false),
];

final RegExp _unite =
    RegExp(r'[ ]{0,2}(?:h|kg|mg|g|ml|min|mn|%|€)(?![A-Za-zÀ-ÿ])');

/// Les lectures possibles d'une écriture : deux pour huit chiffres collés.
Iterable<JourEcrit> _lectures(RegExpMatch m) sync* {
  JourEcrit? jour(String j, int mois, String a) {
    final n = int.parse(j);
    if (n < 1 || n > 31 || mois < 1 || mois > 12) return null;
    return (jour: n, mois: mois, annee: int.parse(a));
  }

  // « Le 12 mars⏎48 kg », « le 12 mars 15 h » : deux chiffres à la ligne ou
  // devant une unité ne sont pas une année.
  final deuxChiffres = m[14]?.length == 2 &&
      (m[0]!.contains('\n') ||
          m[0]!.contains('\r') ||
          _unite.matchAsPrefix(m.input, m.end) != null);
  final colles = m[15];
  final lus = [
    if (m[1] != null) jour(m[1]!, int.parse(m[2]!), m[3]!),
    if (m[4] != null) jour(m[4]!, int.parse(m[6]!), m[7]!),
    if (m[8] != null) jour(m[11]!, int.parse(m[10]!), m[8]!),
    if (m[12] != null && !deuxChiffres)
      jour(m[12]!, _moisLus.indexWhere((r) => r.hasMatch(m[13]!)) + 1, m[14]!),
    if (colles != null) ...[
      // Une année hors 1900-2099 écarte la lecture : « 20101210 » est le
      // 10 décembre 2010, pas le 20 octobre 1210.
      if (_anneePlausible(colles.substring(4)))
        jour(colles.substring(0, 2), int.parse(colles.substring(2, 4)),
            colles.substring(4)),
      if (_anneePlausible(colles.substring(0, 4)))
        jour(colles.substring(6), int.parse(colles.substring(4, 6)),
            colles.substring(0, 4)),
    ],
  ];
  for (final lu in lus) {
    if (lu != null) yield lu;
  }
}

bool _anneePlausible(String a) => a.startsWith('19') || a.startsWith('20');

/// Le jour écrit par [valeur] entière, ou `null`.
JourEcrit? jourEcrit(String valeur) {
  final m = _date.firstMatch(_simple(valeur));
  if (m == null) return null;
  final lus = _lectures(m);
  return lus.isEmpty ? null : lus.first;
}

/// Ensemble de jours, où une année à deux chiffres vaut pour l'un et l'autre
/// siècle.
final class JoursDeNaissance<T> {
  final Map<(int, int, int), List<(int, T)>> _parJour = {};

  bool get estVide => _parJour.isEmpty;

  void ajoute(JourEcrit j, T valeur) =>
      (_parJour[(j.jour, j.mois, j.annee % 100)] ??= []).add((j.annee, valeur));

  /// Ce qui a été rangé pour un jour compatible avec [j], ou `null`.
  T? trouve(JourEcrit j) {
    for (final (annee, valeur)
        in _parJour[(j.jour, j.mois, j.annee % 100)] ?? <(int, T)>[]) {
      if (annee == j.annee || annee < 100 || j.annee < 100) return valeur;
    }
    return null;
  }
}

/// Les passages de [text] qui écrivent le jour d'une des [naissances].
List<DetectedEntity> reprisesDeNaissance(
    String text, Iterable<String> naissances) {
  final jours = JoursDeNaissance<bool>();
  for (final valeur in naissances) {
    if (jourEcrit(valeur) case final j?) jours.ajoute(j, true);
  }
  if (jours.estVide) return const [];
  // Chaque début de nombre est essayé : un parcours sans reprise prenait
  // « 4 12 03 » dans « Lit 4 12 03 1948 » et manquait la date.
  final simple = _simple(text);
  final sortie = <DetectedEntity>[];
  for (final debut in _debutDeNombre.allMatches(simple)) {
    if (sortie.isNotEmpty && debut.start < sortie.last.end) continue;
    final m = _date.matchAsPrefix(simple, debut.start);
    if (m is! RegExpMatch ||
        !_lectures(m).any((j) => jours.trouve(j) != null)) {
      continue;
    }
    sortie.add(DetectedEntity(
      type: EntityType.dateNaissance,
      start: m.start,
      end: m.end,
      value: text.substring(m.start, m.end),
      confidence: 0.9,
    ));
  }
  return sortie;
}

final RegExp _debutDeNombre = RegExp(r'(?<![0-9])[0-9]');
