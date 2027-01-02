import 'package:ecluse_core/ecluse_core.dart';

/// P2-1888 : une date de naissance masquée revenait en clair plus loin,
/// écrite à l'identique ou autrement (« Rappel : 12 mars 1948 ») : le tiers
/// recevait le jeton **et** la valeur. Toute date du même jour qu'une
/// naissance masquée, dans ce texte ou dans le dossier, est donc masquée.
/// Coût accepté : un événement tombé le même jour l'est aussi (`LIMITES.md`).

/// Un jour lu : [annee] à quatre chiffres, ou à deux (le siècle est ignoré).
typedef JourEcrit = ({int jour, int mois, int annee});

const _mois = [
  'janv(?:ier|\\.)?', 'f[ée]vr?(?:ier|\\.)?', 'mars', 'avr(?:il|\\.)?',
  'mai', //
  'juin', 'juil(?:let|\\.)?', 'ao[ûu]t', 'sept(?:embre|\\.)?',
  'oct(?:obre|\\.)?', 'nov(?:embre|\\.)?', 'd[ée]c(?:embre|\\.)?',
];

const _b = r'[ \t\u00A0\u202F]';

/// Toutes les écritures d'un jour, en une seule expression aux blancs bornés.
final RegExp _date = RegExp(
  r'(?<![0-9])(?:'
  // jj/mm/aa(aa), le même séparateur deux fois.
  '([0-9]{1,2})$_b{0,2}([/.\\-]| )$_b{0,2}([0-9]{1,2})$_b{0,2}\\2$_b{0,2}'
  r'([0-9]{4}|[0-9]{2})'
  // aaaa-mm-jj.
  r'|([0-9]{4})([/.\-])([0-9]{1,2})\6([0-9]{1,2})'
  // « 12 mars 1948 », « 1er mars 48 ».
  '|([0-9]{1,2})(?:er|ᵉʳ)?[ \\t\\u00A0\\u202F\\r\\n]{1,3}(${_mois.join('|')})'
  '[ \\t\\u00A0\\u202F\\r\\n]{1,3}([0-9]{4}|[0-9]{2})'
  // Huit chiffres collés (HL7).
  r'|(?<![A-Za-z])([0-9]{8})(?![A-Za-z])'
  r')(?![0-9]|[/.\-][0-9])',
  caseSensitive: false,
);

final List<RegExp> _moisLus = [
  for (final m in _mois) RegExp('^(?:$m)\$', caseSensitive: false),
];

/// Les lectures possibles d'une écriture : deux pour huit chiffres collés.
Iterable<JourEcrit> _lectures(RegExpMatch m) sync* {
  JourEcrit? jour(String j, int mois, String a) {
    final n = int.parse(j);
    if (n < 1 || n > 31 || mois < 1 || mois > 12) return null;
    return (jour: n, mois: mois, annee: int.parse(a));
  }

  final colles = m[12];
  final lus = [
    if (m[1] != null) jour(m[1]!, int.parse(m[3]!), m[4]!),
    if (m[5] != null) jour(m[8]!, int.parse(m[7]!), m[5]!),
    if (m[9] != null)
      jour(m[9]!, _moisLus.indexWhere((r) => r.hasMatch(m[10]!)) + 1, m[11]!),
    if (colles != null) ...[
      jour(colles.substring(0, 2), int.parse(colles.substring(2, 4)),
          colles.substring(4)),
      jour(colles.substring(6), int.parse(colles.substring(4, 6)),
          colles.substring(0, 4)),
    ],
  ];
  for (final lu in lus) {
    if (lu != null) yield lu;
  }
}

/// Le jour écrit par [valeur] entière, ou `null`.
JourEcrit? jourEcrit(String valeur) {
  final m = _date.firstMatch(valeur);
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
  return [
    for (final m in _date.allMatches(text))
      if (_lectures(m).any((j) => jours.trouve(j) != null))
        DetectedEntity(
          type: EntityType.dateNaissance,
          start: m.start,
          end: m.end,
          value: m[0]!,
          confidence: 0.9,
        ),
  ];
}
