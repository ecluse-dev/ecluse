/// Indices du médico-social signalés **sans être chiffrés** (P2-471,
/// décision 89 de `DECISIONS.md`).
///
/// Pourquoi : « Thierry L., moniteur d'atelier » ou « sous curatelle » ne
/// laissent aucun quasi-identifiant à l'estimation (profession de santé,
/// lieu, âge), et le rapport rendait « aucun quasi-identifiant » sur les trois
/// exemples médico-sociaux de la démo (constat P2-444). Or une fonction
/// rare dans une structure, ou une mesure de protection, désigne souvent une
/// personne.
///
/// Ce que ce module **ne fait pas** : aucun calcul de rareté (aucune donnée
/// d'effectifs de ces fonctions n'est disponible), aucune généralisation,
/// aucun effet sur le texte envoyé. Il repère une liste **fermée** de formes
/// et dit où. Le rappel est volontairement limité : une fonction absente de
/// la liste n'est pas vue (voir `LIMITES.md`).
///
/// **Méthode de P2-481 (reprise 3/5) : additive par construction.** Les
/// signalements rendus sont ceux de `main` (expressions d'origine, ci-dessous,
/// inchangées), **moins** ceux qu'une liste fermée d'exclusions explicites
/// retire ([_exclusion]), **plus** les formes nouvelles (« moniteur-éducateur »
/// au trait d'union collé). Rien d'autre ne peut retirer un signalement : trois
/// passages de sonde ont montré que des règles de lecture « plus fines » en
/// perdaient. Un indice en trop coûte une phrase au rapport, un indice perdu
/// coûte une personne désignée.
library;

/// Famille d'indice. Seule cette information (jamais le texte repéré) sort
/// dans les notes et les messages.
enum TypeIndiceMedicoSocial {
  /// Fonction de la liste fermée (moniteur d'atelier, éducateur spécialisé,
  /// référent éducatif, AES, AMP, mandataire judiciaire, tuteur, curateur…).
  fonction,

  /// Mention d'une mesure de protection juridique (tutelle, curatelle,
  /// sauvegarde de justice, habilitation familiale, mesure de protection).
  mesureProtection,
}

/// Un indice repéré dans le texte analysé : type et bornes, **pas le texte**.
///
/// Les bornes sont celles du texte passé à [extraireIndicesMedicoSocial] ; le
/// rapport de risque les rend dans `maskedText`, comme les autres positions.
final class IndiceMedicoSocial {
  const IndiceMedicoSocial({
    required this.type,
    required this.start,
    required this.end,
  });

  final TypeIndiceMedicoSocial type;
  final int start;
  final int end;

  /// Type et bornes, jamais le texte repéré : une fonction rattachée à une
  /// personne est une donnée sensible et un `toString` finit dans un journal
  /// (P2-170, voie F3 de `agent/specs/P2-169.md`).
  @override
  String toString() => 'IndiceMedicoSocial(${type.name}, $start-$end)';
}

// Lookarounds Unicode : `\b` de Dart ne connaît que l'ASCII et couperait
// « éducateur » après son premier caractère.
const _avant = r'(?<![\p{L}\p{N}])';
const _apres = r'(?![\p{L}\p{N}])';
const _apos = r"['’ʼ]";

RegExp _insensible(List<String> formes) => RegExp(
      '$_avant(?:${formes.join('|')})$_apres',
      unicode: true,
      caseSensitive: false,
    );

final RegExp _fonctions = _insensible([
  '(?:moniteurs?|monitrices?)\\s+d${_apos}ateliers?',
  r'(?:moniteurs?\s+[ée]ducateurs?|monitrices?\s+[ée]ducatrices?)',
  r'[ée]ducat(?:eurs?|rices?)\s+(?:techniques?\s+)?sp[ée]cialis[ée]e?s?',
  r'r[ée]f[ée]rente?s?\s+[ée]ducati(?:fs?|ves?)',
  r'mandataires?\s+judiciaires?',
  r'tuteurs?',
  r'tutrices?',
  r'curateurs?',
  r'curatrices?',
]);

/// Sigles : majuscules exactes seulement (« aes » ou « amp » en minuscules
/// sont des syllabes ou des unités), et jamais collés à une lettre.
final RegExp _sigles = RegExp(
  '$_avant(?:AES|AMP)$_apres',
  unicode: true,
);

final RegExp _protections = _insensible([
  r'mesures?\s+de\s+protection(?:\s+juridique)?',
  r'protection\s+juridique\s+des\s+majeurs',
  r'tutelles?',
  r'curatelles?',
  r'sauvegarde\s+de\s+justice',
  r'habilitation\s+familiale',
]);

/// Formes **nouvelles** de P2-481 : le trait d'union collé aux deux mots
/// (ordinaire, U+2010 ou U+2011), graphie du métier que l'expression de `main`
/// ne lisait pas (« moniteur-éducateur »). Une puce ou un tiret isolé
/// (« moniteur - éducateur », « moniteur⏎- éducateur ») reste une liste de
/// métiers : ni sur `main`, ni ici.
final RegExp _fonctionsNouvelles = _insensible([
  r'(?:moniteurs?[-‐‑][ée]ducateurs?|'
      r'monitrices?[-‐‑][ée]ducatrices?)',
]);

/// Exclusion 1 : « tuteur de stage » (étudiant, apprentissage d'un métier) et
/// « tuteur de projet » d'une équipe ou d'un logiciel : pas une mesure de
/// protection. Liste fermée : « stage(s) » ; « projet(s) » seulement quand il
/// est suivi d'une fin de phrase, d'une ponctuation, d'un verbe courant ou d'un
/// objet de gestion de projet. « Tuteur de projet de vie », « de soins »,
/// « personnalisé », « de Mme X »… ne sont **pas** exclus et restent signalés
/// (2e sonde de #840, § 5). Dans le doute on signale.
final RegExp _suiteStageProjet = RegExp(
  r'^[ \t\u00A0]+de[ \t\u00A0]+(?:la[ \t\u00A0]+|l'
  '$_apos)?'
  '(?:stages?$_apres|projets?(?:\$|[.,;:!?)]|'
  r'[ \t\u00A0]+(?:a|est|sera|doit|valide|logiciel|informatique|web|agile|'
  r"nomm[ée]e?[ \t\u00A0]+pour[ \t\u00A0]+(?:la|le|l['’])[ \t\u00A0]*"
  r'(?:refonte|migration|site|logiciel|application))'
  '$_apres))',
  unicode: true,
  caseSensitive: false,
);

final RegExp _motTuteur = RegExp(
  r'^(?:tuteurs?|tutrices?|curateurs?|curatrices?)$',
  unicode: true,
  caseSensitive: false,
);

/// Exclusion 2 : « sous tutelle » d'une **institution** sur une institution
/// (« L'établissement est sous tutelle de l'ARS »), rattachement administratif
/// et non mesure de protection. Strictement : la phrase **commence** (début du
/// texte, ou après « . », « ! », « ? ») par « L'établissement », « L'association »,
/// « L'organisme », « Le service » ou « La structure », suivi d'au plus trois
/// mots de nom propre, puis d'un verbe d'état, de « sous (la) tutelle » et d'une
/// institution (ARS, ministère, département, État, mairie…). **Aucun saut de
/// ligne, aucun tiret** entre ce premier mot et « sous tutelle » : un texte
/// replié (« le résident de⏎l'IME est… ») ou un tiret (« Hugo - IME placé… »)
/// ne désigne pas un sujet institution (3e sonde de #840 : 156 pertes).
final RegExp _sousTutelleInstitution = RegExp(
  r'(?:^|(?<=[.!?])[ \t\u00A0\r\n]*)'
  '(?:l$_apos[ \\u00A0]?[ée]tablissements?|l$_apos[ \\u00A0]?associations?|'
  'l$_apos[ \\u00A0]?organismes?|le[ \\u00A0]+services?|'
  'la[ \\u00A0]+structures?)'
  "(?<nom>(?:[ \\u00A0]+[\\p{L}\\p{N}'’]+){0,3}?)"
  '[ \\u00A0]+(?:(?:est|sont|reste|restent|demeure|demeurent)[ \\u00A0]+'
  '(?:plac[ée]e?s?[ \\u00A0]+)?|plac[ée]e?s?[ \\u00A0]+)'
  'sous[ \\u00A0]+(?:la[ \\u00A0]+)?(?<tutelle>tutelle)'
  '(?:[ \\u00A0]+(?:financi[èe]re|administrative|technique|budg[ée]taire|'
  'p[ée]dagogique))?'
  '[ \\u00A0]+(?:du[ \\u00A0]+|de[ \\u00A0]+la[ \\u00A0]+|des[ \\u00A0]+|'
  'de[ \\u00A0]+l$_apos|d$_apos)'
  r'(?:ARS|minist[èe]re(?![ \u00A0]+public)|rectorat|acad[ée]mie|mairie|'
  r'collectivit[ée]s?|pr[ée]fecture|d[ée]partement|conseil[ \u00A0]+'
  r'd[ée]partemental|r[ée]gion|[ée]tat|commune)'
  '$_apres',
  unicode: true,
  caseSensitive: false,
);

const _liaisons = {'de', 'du', 'des', 'la', 'le', 'les', 'd', 'l', 'et'};

/// Empans « tutelle » écartés par l'exclusion 2. Les mots du nom propre doivent
/// être capitalisés (ou des liaisons) et le nom ne finit pas par une liaison ;
/// en capitales, aucun nom n'est toléré (on ne distingue plus un nom propre
/// d'un verbe).
List<(int, int)> _empansSousTutelleInstitution(String text) {
  final out = <(int, int)>[];
  for (final m in _sousTutelleInstitution.allMatches(text)) {
    final mots = (m.namedGroup('nom') ?? '')
        .split(RegExp("[ \\u00A0'’]+"))
        .where((w) => w.isNotEmpty)
        .toList();
    final capitales = m.group(0)! == m.group(0)!.toUpperCase();
    var ok = !capitales || mots.isEmpty;
    if (mots.isNotEmpty && _liaisons.contains(mots.last.toLowerCase())) {
      ok = false;
    }
    for (final w in mots) {
      final capitalise = w[0] != w[0].toLowerCase();
      if (!capitalise && !_liaisons.contains(w.toLowerCase())) ok = false;
    }
    if (!ok) continue;
    final t = m.namedGroup('tutelle')!;
    final fin = m.end;
    // L'empan du mot « tutelle » : on le retrouve dans le texte apparié.
    final debut = m.group(0)!.toLowerCase().lastIndexOf(t.toLowerCase());
    final d = m.start + debut;
    if (d >= 0 && d + t.length <= fin) out.add((d, d + t.length));
  }
  return out;
}

/// Liste fermée d'exclusions. Seul endroit où un signalement de `main` peut
/// disparaître.
bool _exclusion(
  String text,
  IndiceMedicoSocial i,
  List<(int, int)> sousTutelle,
) {
  switch (i.type) {
    case TypeIndiceMedicoSocial.fonction:
      if (!_motTuteur.hasMatch(text.substring(i.start, i.end))) return false;
      return _suiteStageProjet.hasMatch(text.substring(i.end));
    case TypeIndiceMedicoSocial.mesureProtection:
      return sousTutelle.any((e) => e.$1 == i.start && e.$2 == i.end);
  }
}

/// Repère les indices de la liste fermée dans [text], triés par position, sans
/// chevauchement (le plus long, puis le premier, l'emporte). Ne lève jamais.
///
/// Les signalements de `main` sont d'abord calculés avec les expressions
/// d'origine, puis seule la liste d'exclusions en retire ; les formes nouvelles
/// ne s'ajoutent que si elles ne recouvrent aucun signalement conservé.
List<IndiceMedicoSocial> extraireIndicesMedicoSocial(String text) {
  final bruts = <IndiceMedicoSocial>[
    for (final m in _fonctions.allMatches(text))
      IndiceMedicoSocial(
          type: TypeIndiceMedicoSocial.fonction, start: m.start, end: m.end),
    for (final m in _sigles.allMatches(text))
      IndiceMedicoSocial(
          type: TypeIndiceMedicoSocial.fonction, start: m.start, end: m.end),
    for (final m in _protections.allMatches(text))
      IndiceMedicoSocial(
          type: TypeIndiceMedicoSocial.mesureProtection,
          start: m.start,
          end: m.end),
  ]..sort((a, b) {
      final c = a.start.compareTo(b.start);
      return c != 0 ? c : (b.end - b.start).compareTo(a.end - a.start);
    });
  final deMain = <IndiceMedicoSocial>[];
  for (final i in bruts) {
    if (deMain.isEmpty || i.start >= deMain.last.end) deMain.add(i);
  }
  final sousTutelle = _empansSousTutelleInstitution(text);
  final retenus = [
    for (final i in deMain)
      if (!_exclusion(text, i, sousTutelle)) i,
  ];
  for (final m in _fonctionsNouvelles.allMatches(text)) {
    if (retenus.any((r) => m.start < r.end && r.start < m.end)) continue;
    retenus.add(IndiceMedicoSocial(
        type: TypeIndiceMedicoSocial.fonction, start: m.start, end: m.end));
  }
  retenus.sort((a, b) => a.start.compareTo(b.start));
  return retenus;
}

/// Note du rapport quand au moins un indice est repéré : le nombre par type,
/// jamais le texte, et la mention explicite « non chiffré ».
String noteIndicesNonChiffres(List<IndiceMedicoSocial> indices) {
  final f =
      indices.where((i) => i.type == TypeIndiceMedicoSocial.fonction).length;
  final p = indices.length - f;
  final parts = [
    if (f > 0) '$f fonction${f > 1 ? 's' : ''} du médico-social',
    if (p > 0) '$p mention${p > 1 ? 's' : ''} de mesure de protection',
  ].join(' et ');
  return 'Indice${indices.length > 1 ? 's' : ''} identifiant'
      '${indices.length > 1 ? 's' : ''} non chiffré'
      '${indices.length > 1 ? 's' : ''} : $parts. Aucune donnée '
      "d'effectifs ne permet de calculer F pour ces indices, et ils "
      "n'entrent pas dans l'estimation ; ils peuvent suffire à désigner "
      'quelqu\'un, même quand le risque estimé est faible ou absent.';
}
