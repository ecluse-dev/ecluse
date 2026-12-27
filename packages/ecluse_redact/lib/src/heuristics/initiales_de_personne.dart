import 'package:ecluse_core/ecluse_core.dart';

/// Initiales d'une personne nommée ailleurs (P2-1360) : « O.L.G. = salariée »
/// dans un compte rendu qui nomme « Olivia Le Gall ».
///
/// Pourquoi à partir des noms déjà lus, et d'eux seuls : « R.H. », « C.V. » ou
/// « A.M. » sont des sigles courants. Des initiales ne désignent quelqu'un que
/// si ce quelqu'un est nommé, dans le texte ou dans le dossier. Contrepartie :
/// un sigle qui a les lettres d'une personne nommée est masqué (restaurable).
///
/// [noms] : écritures de noms déjà lus. Seules les suites à points de deux ou
/// trois lettres, dans l'ordre du nom, sont rendues.
List<DetectedEntity> initialesDePersonne(String text, Iterable<String> noms) {
  final suites = [
    for (final m in _suiteDInitiales.allMatches(text))
      (m, _lettres(m[0]!.replaceAll('-', '').split('.').join())),
  ];
  if (suites.isEmpty) return const [];
  final connues = <String>{for (final n in noms) ..._initialesDe(n)};
  return [
    for (final (m, lettres) in suites)
      if (connues.contains(lettres))
        DetectedEntity(
          type: EntityType.nom,
          start: m.start,
          end: m.end,
          value: m[0]!,
          confidence: 0.6,
        ),
  ];
}

/// « X.Y. », « X.Y.Z. », « J.-P.D. » : ni collée à un mot, ni prise dans une
/// suite plus longue.
final RegExp _suiteDInitiales = RegExp(
    r'(?<![\p{L}\p{M}\p{N}@]|[\p{L}]\.|[\p{L}]\.-)'
    r'\p{Lu}\.(?:-?\p{Lu}\.){1,2}(?![\p{L}\p{M}\p{N}]|-\p{Lu}\.)',
    unicode: true);

final RegExp _separateurs = RegExp(r"[\s\u00A0\u202F\-'’]+");

const Set<String> _civilites = {
  'm', 'm.', 'mm.', 'mr', 'mr.', 'mme', 'mlle', 'madame', 'monsieur', //
  'mademoiselle', 'dr', 'dr.', 'docteur', 'pr', 'pr.', 'me', 'maître',
};

/// Vrai si [nom] s'ouvre par une civilité (« Mme Hamel »).
bool commenceParCivilite(String nom) =>
    _civilites.contains(nom.split(_separateurs).first.toLowerCase());

const Set<String> _particules = {
  'de', 'du', 'des', 'd', 'le', 'la', 'l', 'von', 'van', 'den', 'der', 'el', //
};

/// Suites d'initiales qu'un nom peut donner : tous ses mots, ou sans ses
/// particules en minuscules (« Anne de Roche » : A.D.R. et A.R.) ; « NOM
/// Prénom » est aussi lu à l'endroit.
Iterable<String> _initialesDe(String nom) sync* {
  final mots = [
    for (final mot in nom.split(_separateurs))
      // « S. Reynaud » garde son initiale ; « M. Durand », sa civilité non.
      if (mot.isNotEmpty && !_civilites.contains(mot.toLowerCase())) mot,
  ];
  if (mots.length < 2) return;
  final ordres = [mots];
  // « LE GALL Olivia », « Le Gall, Olivia ».
  var tete = 0;
  while (tete < mots.length && _enCapitales(mots[tete])) {
    tete++;
  }
  if (nom.contains(',')) {
    tete = nom.split(',').first.trim().split(_separateurs).length;
  }
  if (tete > 0 && tete < mots.length) {
    ordres.add([...mots.skip(tete), ...mots.take(tete)]);
  }
  for (final ordre in ordres) {
    yield _lettres(ordre.map((m) => m[0]).join());
    yield _lettres(
        ordre.where((m) => !_particules.contains(m)).map((m) => m[0]).join());
  }
}

bool _enCapitales(String mot) =>
    mot.length > 1 && mot == mot.toUpperCase() && !mot.contains('.');

/// Capitales sans accent : « É.M. » vaut pour « Élodie Martin » comme « E.M. ».
String _lettres(String s) => s
    .toUpperCase()
    .replaceAll(',', '')
    .replaceAll(RegExp('[ÉÈÊË]'), 'E')
    .replaceAll(RegExp('[ÀÂÄ]'), 'A')
    .replaceAll(RegExp('[ÎÏ]'), 'I')
    .replaceAll(RegExp('[ÔÖ]'), 'O')
    .replaceAll(RegExp('[ÙÛÜ]'), 'U')
    .replaceAll('Ç', 'C');
