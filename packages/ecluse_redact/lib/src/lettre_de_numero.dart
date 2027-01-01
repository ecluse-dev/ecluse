import 'package:ecluse_core/ecluse_core.dart';

import 'heuristics/adresse_detector.dart';

/// « 12b rue des Lilas » (P2-1778) : la lettre minuscule collée au numéro
/// laissait toute l'adresse en clair.
///
/// La lecture est celle, éprouvée, de « 12B rue » ; elle **n'ajoute** que ce
/// qu'aucune entité de [entites] ne couvre déjà. Les noms lus restent les
/// mêmes, donc le `Dossier` apprend les mêmes personnes qu'avant (les trois
/// sondes de #2346 portaient sur une personne avalée par l'adresse). Lettre
/// collée seulement : « La 12 a passage » reste lisible. « e » est exclu
/// (« la 2e rue »).
List<DetectedEntity> avecLettreDeNumero(
    String text, List<DetectedEntity> entites) {
  final numeros = _numeroLettre.allMatches(text).toList();
  if (numeros.isEmpty) return entites;
  final unites = text.codeUnits.toList();
  for (final m in numeros) {
    final i = m.start + m[1]!.length;
    unites[i] = unites[i] - 32;
  }
  final prises = [...entites]..sort((a, b) => a.start - b.start);
  final ajouts = <DetectedEntity>[];
  void ajoute(int debut, int fin) {
    while (debut < fin && _bord.hasMatch(text[debut])) {
      debut++;
    }
    while (fin > debut && _bord.hasMatch(text[fin - 1])) {
      fin--;
    }
    if (debut == fin) return;
    ajouts.add(DetectedEntity(
      type: EntityType.adresse,
      start: debut,
      end: fin,
      value: text.substring(debut, fin),
      confidence: 0.55,
    ));
  }

  for (final a
      in const AdresseDetector().detect(String.fromCharCodes(unites))) {
    if (!numeros.any((m) => a.start <= m.start && m.start < a.end)) continue;
    var debut = a.start;
    for (final e in prises) {
      if (e.end <= debut || e.start >= a.end) continue;
      if (e.start > debut) ajoute(debut, e.start);
      debut = e.end;
    }
    if (debut < a.end) ajoute(debut, a.end);
  }
  if (ajouts.isEmpty) return entites;
  return [...entites, ...ajouts]..sort((a, b) => a.start - b.start);
}

final RegExp _numeroLettre = RegExp(
  r'(?<![\p{L}\p{N}])(\d{1,4})[a-df](?=(?:[ \t\u00A0\u202F]*,)?[ \t\u00A0\u202F]+'
  r'(?:[Rr]ue|[Aa]venue|[Aa]v\.|[Bb]oulevard|[Bb]d\.?|[Cc]hemin|[Ii]mpasse|'
  r'[Aa]llée|[Pp]lace|[Rr]oute|[Qq]uai|[Cc]ours|[Ll]otissement|[Ss]quare|'
  r'[Pp]assage|[Ff]aubourg|[Hh]ameau|[Rr]ésidence|[Ss]entier|[Rr]uelle)'
  r'(?![\p{L}\p{N}]))',
  unicode: true,
);

/// Blancs et ponctuation qu'un morceau ne garde pas à ses bords.
final RegExp _bord = RegExp(r'[\s,;–—-]');
