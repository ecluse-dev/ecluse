part of 'ecluse.dart';

/// Jeton de forme connue (`[TYPE_N]`, `[NOM_N.K]` ou `TYPE_N`) resté dans le
/// texte après [Ecluse.restoreAvecRapport], ou remplacé par repli : ni
/// retrouvé dans la table de correspondance, ni reconnu comme jeton
/// correctement échappé. Ne porte jamais la valeur réelle attendue à cet
/// endroit — seulement ce qui permet de diagnostiquer sans réexposer de
/// contenu (P2-190).
///
/// Le nom est resté tel quel (le renommer casserait l'API) : avec
/// [parRepli] à `true`, le jeton n'est **pas** resté dans le texte, il a été
/// remplacé par l'écriture principale de la personne (P2-400, spec P2-399
/// § 3.2) ; la forme exacte de l'écriture n'est alors pas garantie.
final class JetonNonRestaure {
  /// Partie avant le dernier `_`, telle que vue dans le texte (`NOM`,
  /// `DATE_NAISSANCE`, ou un libellé que le LLM a traduit comme `NAME`).
  final String type;

  /// Partie après le dernier `_`, telle que vue dans le texte — jamais
  /// interprétée comme un entier : un jeton inventé ou déformé peut porter
  /// n'importe quoi à cet endroit (`1.3` pour une variante de nom).
  final String numero;

  /// `true` quand le jeton, une variante inconnue de la table (`[NOM_1.3]`),
  /// a été remplacé par la valeur de son jeton de base `[NOM_1]`. `false` :
  /// le jeton est resté dans le texte.
  final bool parRepli;

  const JetonNonRestaure(this.type, this.numero, {this.parRepli = false});

  /// Pas un jeton (P2-1504) : la réponse était un JSON valide et ne l'est plus
  /// une fois restaurée (une valeur porte un guillemet, une barre oblique
  /// inverse ou un saut de ligne). Le texte rendu n'est pas modifié :
  /// l'échappement revient à l'intégrateur. Ne porte aucune valeur.
  static const reponseJsonInvalide = JetonNonRestaure('JSON', 'invalide');

  @override
  String toString() => '${type}_$numero';

  @override
  bool operator ==(Object other) =>
      other is JetonNonRestaure &&
      other.type == type &&
      other.numero == numero &&
      other.parRepli == parRepli;

  @override
  int get hashCode => Object.hash(type, numero, parRepli);
}

/// Variante de nom `[NOM_n.k]` (spec P2-399 § 3.2), avec la tolérance de
/// [tolerantTokenPattern] (casse, blancs, soulignement, échappements) mais
/// **aucune autour du point**. Groupes 1 et 2 : crochets échappés ; 3 et 4 :
/// forme ordinaire. Seul `NOM` a des variantes.
final RegExp _varianteDeNom = RegExp(
  r'^(?:\\\[\s*NOM(?:\\?[ _\u00a0\u202f\u2009])*([0-9]+)\.([0-9]+)\s*\\\]'
  r'|\[\s*NOM(?:\\?[ _\u00a0\u202f\u2009])*([0-9]+)\.([0-9]+)\s*\\?\])$',
  caseSensitive: false,
);

/// Valeur du jeton de base d'une variante inconnue de [mapping] : `[NOM_n]`
/// pour `[NOM_n.k]`, quand la table le contient. `null` si [candidat] n'est
/// pas une variante de nom, ou si sa base manque (le jeton est alors laissé et
/// signalé). Un jeton connu n'arrive jamais ici : le repli ne sert qu'après
/// l'échec de la recherche exacte.
({String valeur, String numero})? _repliDeVariante(
  String candidat,
  Map<String, String> mapping,
) {
  final m = _varianteDeNom.firstMatch(candidat);
  if (m == null) return null;
  final n = m[1] ?? m[3]!;
  final k = m[2] ?? m[4]!;
  final valeur = mapping['[NOM_$n]'];
  if (valeur == null) return null;
  return (valeur: valeur, numero: '$n.$k');
}

String _restoreCarte(
  String text,
  Map<String, String> mapping, [
  List<JetonNonRestaure>? replis,
]) =>
    _restoreCarteEtSquelette(text, mapping, replis).$1;

/// Remplace un segment restauré dans le squelette d'analyse : deux crochets
/// vides ne prolongent aucune forme de jeton, ni entre crochets (un crochet
/// n'est jamais à l'intérieur d'un segment) ni sans crochets (pas de lettre ni
/// de chiffre).
const _segmentRestaure = '[]';

/// Restaure [text] et rend aussi son **squelette d'analyse** : le texte
/// **avant** restauration, où chaque segment restauré (par la table ou par
/// repli) est remplacé par [_segmentRestaure].
///
/// Le rapport des jetons non restaurés se calcule sur ce squelette, jamais sur
/// le texte restauré (P2-432) : une valeur insérée n'y entre donc pas. Sur le
/// texte restauré, `[[NOM_1]_3]` devenait `[Nom Factice_3]` et le rapport
/// portait la valeur dans son `type` ; une valeur de la forme d'un jeton
/// (`NIR_2`) était signalée comme jeton non restauré.
(String, String) _restoreCarteEtSquelette(
  String text,
  Map<String, String> mapping, [
  List<JetonNonRestaure>? replis,
]) {
  // Une seule passe sur le texte masqué, quelles que soient les valeurs : un
  // jeton ne peut se trouver que dans un segment `[...]` sans crochet, chaque
  // segment est remplacé par sa valeur, et **une valeur insérée n'est jamais
  // relue** (P2-400, reprise 2). Des remplacements successifs relisaient une
  // valeur qui avait la forme d'un autre jeton (`[LITTERAL_2]` rendu `[NOM_5]`)
  // ou la recollaient au texte voisin ; la passe unique n'a pas cet effet, et
  // coûte un seul parcours au lieu de « jetons × taille du texte » (P2-64).
  final resoudre = _resolveurDeSegments(mapping, replis);
  final restaure = StringBuffer();
  final squelette = StringBuffer();
  var fin = 0;
  for (final m in _segment.allMatches(text)) {
    final avant = text.substring(fin, m.start);
    restaure.write(avant);
    squelette.write(avant);
    final segment = m[0]!;
    final remplacement = resoudre(segment);
    if (remplacement == null) {
      restaure.write(segment);
      squelette.write(segment);
    } else {
      restaure.write(remplacement);
      squelette.write(_segmentRestaure);
    }
    fin = m.end;
  }
  final reste = text.substring(fin);
  restaure.write(reste);
  squelette.write(reste);
  final rendu = restaure.toString();
  if (replis != null &&
      rendu != text &&
      _estDuJson(text) &&
      !_estDuJson(rendu)) {
    replis.add(JetonNonRestaure.reponseJsonInvalide);
  }
  return (rendu, squelette.toString());
}

/// Vrai si [text], en entier, est un objet ou un tableau JSON.
bool _estDuJson(String text) {
  final debut = text.trimLeft();
  if (!debut.startsWith('{') && !debut.startsWith('[')) return false;
  try {
    jsonDecode(text);
    return true;
  } on FormatException {
    // Le message de l'exception cite le texte : jamais relayé.
    return false;
  }
}

/// Valeur de remplacement de [segment] (`[...]`, échappé ou non), ou `null`
/// s'il ne correspond à aucun jeton de la table ni à une variante par repli.
String? Function(String segment) _resolveurDeSegments(
  Map<String, String> mapping,
  List<JetonNonRestaure>? replis,
) {
  final parNom = <String, List<MapEntry<String, RegExp>>>{};
  for (final entry in mapping.entries) {
    parNom
        .putIfAbsent(_cleLache(entry.key), () => [])
        .add(MapEntry(entry.key, tolerantTokenPattern(entry.key)));
  }
  bool exact(RegExp motif, String s) {
    final m = motif.matchAsPrefix(s);
    return m != null && m.end == s.length;
  }

  return (segment) {
    for (final candidat in [
      segment,
      if (segment.startsWith('\\')) segment.substring(1),
    ]) {
      for (final c in parNom[_cleLache(candidat)] ??
          const <MapEntry<String, RegExp>>[]) {
        if (exact(c.value, candidat)) {
          return segment.substring(0, segment.length - candidat.length) +
              mapping[c.key]!;
        }
      }
    }
    // Variante inconnue d'un nom dont la base est dans la table : écriture
    // principale, et signalement (P2-400).
    for (final candidat in [
      segment,
      if (segment.startsWith('\\')) segment.substring(1),
    ]) {
      final repli = _repliDeVariante(candidat, mapping);
      if (repli != null) {
        replis?.add(JetonNonRestaure('NOM', repli.numero, parRepli: true));
        return segment.substring(0, segment.length - candidat.length) +
            repli.valeur;
      }
    }
    return null;
  };
}

/// Segment entre crochets, forme générique `[<libellé>_<numéro>]` ou
/// `[<libellé>_<numéro>.<variante>]` — n'importe quel libellé, pas seulement
/// ceux qu'[entityTypeLabel] connaît (un libellé traduit comme `NAME` doit
/// aussi être signalé). Sans cette forme étendue, une variante laissée dans le
/// texte (`[NOM_1.3]`) ne serait pas signalée (P2-400). Les blancs autour du
/// point (`[NOM_1. 2]`) ne sont pas tolérés par la restauration : ils sont
/// signalés ici.
final RegExp _formeJetonCrochets =
    RegExp(r'\\?\[([^\[\]]*?)_([0-9]+(?:[ \t]*\.[ \t]*[0-9]+)?)\]');

/// Occurrence sans crochets d'un libellé *connu* suivi de `_<numéro>`, aux
/// frontières du mot. Restreint aux libellés d'[entityTypeLabel] (et non à
/// toute suite de lettres) : sans crochets, rien ne distingue plus un
/// jeton dépouillé d'un mot ordinaire, donc on ne cherche que les formes
/// qu'Écluse aurait pu réellement émettre.
final RegExp _formeJetonSansCrochets = RegExp(
  '(?<![\\[\\w])(?:${EntityType.values.map((t) => RegExp.escape(entityTypeLabel(t))).join('|')})_[0-9]+(?:\\.[0-9]+)?(?!\\w)',
);

/// Libellés qu'Écluse émet réellement, pour les deux déformations ci-dessous :
/// restreints comme [_formeJetonSansCrochets] (un `[Note-1]` ordinaire n'est
/// pas un jeton déformé), mais avec crochets, donc signalés aussi en tête de
/// mot.
final String _libellesConnus =
    EntityType.values.map((t) => RegExp.escape(entityTypeLabel(t))).join('|');

/// Jeton dont le soulignement est remplacé par `-`, `:` ou `#`
/// (`[NOM-1]`, `[NOM:1.2]`) : jamais restauré (rien n'est deviné), mais
/// signalé (P2-648, mesure P2-635 : 924 cas laissés sans signal).
final RegExp _formeJetonSeparateur = RegExp(
  '\\[($_libellesConnus)[-:#]([0-9]+(?:\\.[0-9]+)?)\\]',
);

/// Jeton dont le crochet fermant a été perdu (`[NOM_1`, `[NOM_1.2`) : le crochet
/// ouvrant perdu (`NOM_1]`) est déjà vu par [_formeJetonSansCrochets]. Le
/// numéro ne doit être suivi ni d'un mot, ni de `]`, ni d'un point et d'un
/// chiffre (sinon c'est un jeton complet, une variante, ou un autre mot) (P2-648 : 439 cas laissés sans signal).
final RegExp _formeJetonCrochetFermantPerdu = RegExp(
  '\\[($_libellesConnus)_([0-9]+(?:\\.[0-9]+)?)(?![\\w\\]]|[ \\t]*\\.[ \\t]*[0-9])',
);

/// Libellés d'un jeton, littéraux compris.
final String _libellesEtLitteral = '$_libellesConnus|LITTERAL';

/// Numéro écrit derrière un séparateur que rien ne tolère : `.`, `n°`, tiret
/// long ou demi-long, `/`, virgule (`[NOM.1]`, `[NOM n°1]`). Signalé, jamais
/// restauré (P2-1459, mesure P2-1441).
final RegExp _formeJetonAutreSeparateur = RegExp(
  '\\[($_libellesEtLitteral)'
  '(?:\\.|[ \\t\\u00a0\\u202f_]*n[°º][ \\t\\u00a0\\u202f]*|[–—/]'
  '|,[ \\t\\u00a0\\u202f]*)'
  '([0-9]{1,6}(?:\\.[0-9]{1,6})?)\\]',
);

/// Jeton dont le numéro est perdu (P2-1459) : `[NOM_]`, `[NOM…]`, ou coupé
/// net (`[NOM_`, `[NOM`). `[NOM]` seul, gabarit courant d'un courrier, n'est
/// pas signalé. Coupé net : rien ne doit refermer le crochet sur la ligne, ni
/// prolonger le libellé (« [NOM de famille] », « [NOM, ville »), ni un numéro
/// suivre (les formes ci-dessus le signalent déjà).
final RegExp _formeJetonSansNumero = RegExp(
  '\\[($_libellesEtLitteral)'
  // Fermé : « _ » ou des points de suspension à la place du numéro.
  '(?:(?:_|_?(?:…|\\.\\.\\.))\\]'
  // Coupé après « _ ».
  '|(?:_(?![\\p{L}\\p{N}_\\]…]|[\\s\\u200B-\\u200D\\u2060_>\\\\]*[0-9%])'
  // Coupé après le libellé.
  '|(?![\\p{L}\\p{N}_\\]…]|[ \\t]+[\\p{L}\\p{N}(/,:\'-]|[.:,/–—-]'
  '|[\\s\\u200B-\\u200D\\u2060>\\\\]*[0-9%_]))'
  '(?![^\\[\\]\\r\\n]{0,80}\\]))',
  unicode: true,
);

/// Étiquette mise au pluriel ou groupée par l'IA : `s` après le numéro
/// (`[NOM_1s]`) ou `[NOMS_1 et 2]` (P2-1694, mesure P2-1653 : laissées sans
/// signal). Libellés émis seulement, comme les autres déformations ; seul le
/// premier numéro est rapporté, borné comme ci-dessous.
final RegExp _formeJetonPluriel = RegExp(
  '\\[((?:$_libellesEtLitteral))_([0-9]{1,6})s\\]'
  '|\\[((?:$_libellesEtLitteral)S)_([0-9]{1,6}) et [0-9]{1,6}\\]',
);

/// Ce qui peut séparer les morceaux d'un jeton coupé ou encodé : tout blanc
/// Unicode (insécables, tabulation, fin de ligne), les caractères de largeur
/// nulle, le soulignement et sa forme encodée (`%5F`, `%20`), la barre oblique
/// inversée, et le `>` d'une citation Markdown en début de ligne.
const _coupure = r'(?:\r?\n[ \t]*>|[\s\u200B-\u200D\u2060_\\]|%5[Ff]|%20)+';

/// Jeton d'un libellé émis (littéraux compris), coupé ou encodé (`%5B`, `%5D`,
/// `%5F`) : jamais restauré, mais signalé (P2-1228, mesure P2-1214 : aucune de
/// ces formes ne donnait de signal). Libellés en capitales seulement, comme
/// les autres déformations, et numéro borné : un signalement ne recopie jamais
/// un long nombre écrit dans la réponse.
final RegExp _formeJetonCoupeOuEncode = RegExp(
  '(\\[|%5[Bb])[\\s\\u200B-\\u200D\\u2060]*'
  '(${[
    for (final t in EntityType.values) entityTypeLabel(t),
    'LITTERAL',
  ].map((l) => l.replaceAll('_', _coupure)).join('|')})'
  '($_coupure)'
  r'([0-9]{1,6}(?:\.[0-9]{1,6})?)[\s\u200B-\u200D\u2060]*\\?(\]|%5[Dd])',
);

/// Séparateur d'un jeton que la restauration tolère déjà : entre crochets
/// ordinaires, il n'est ni coupé ni encodé (`[NOM 99]` reste tel quel).
final RegExp _separateurOrdinaire = RegExp(r'^[ _\\]+$');

final RegExp _coupureDansLibelle = RegExp(_coupure);

/// Jetons de forme connue présents dans [squelette] (voir
/// [_restoreCarteEtSquelette]) : jamais le texte restauré.
List<JetonNonRestaure> _jetonsNonRestaures(String squelette) {
  final trouves = <JetonNonRestaure>[];
  final vus = <Match>[];
  for (final motif in [
    _formeJetonCrochets,
    _formeJetonSeparateur,
    _formeJetonCrochetFermantPerdu,
    _formeJetonAutreSeparateur,
  ]) {
    for (final m in motif.allMatches(squelette)) {
      trouves.add(JetonNonRestaure(m[1]!, m[2]!));
      vus.add(m);
    }
  }
  for (final m in _formeJetonPluriel.allMatches(squelette)) {
    trouves.add(JetonNonRestaure((m[1] ?? m[3])!, (m[2] ?? m[4])!));
    vus.add(m);
  }
  for (final m in _formeJetonSansNumero.allMatches(squelette)) {
    trouves.add(JetonNonRestaure(m[1]!, ''));
    vus.add(m);
  }
  for (final m in _formeJetonSansCrochets.allMatches(squelette)) {
    final sansCrochets = m[0]!;
    final coupure = sansCrochets.lastIndexOf('_');
    trouves.add(JetonNonRestaure(
      sansCrochets.substring(0, coupure),
      sansCrochets.substring(coupure + 1),
    ));
    vus.add(m);
  }
  // Un jeton coupé ou encodé qu'une forme ci-dessus a déjà vu n'est pas
  // signalé une seconde fois. Les correspondances sont triées pour un seul
  // parcours.
  vus.sort((a, b) => a.start.compareTo(b.start));
  var i = 0;
  var finVue = 0;
  for (final m in _formeJetonCoupeOuEncode.allMatches(squelette)) {
    while (i < vus.length && vus[i].start < m.end) {
      if (vus[i].end > finVue) finVue = vus[i].end;
      i++;
    }
    if (finVue > m.start) continue;
    if (m[1] == '[' && m[5] == ']' && _separateurOrdinaire.hasMatch(m[3]!)) {
      continue;
    }
    trouves.add(JetonNonRestaure(
      m[2]!.replaceAll(_coupureDansLibelle, '_'),
      m[4]!,
    ));
  }
  return trouves;
}

final RegExp _segment = RegExp(r'\\?\[[^\[\]]*\]');

/// Clé de rapprochement large : tout ce que [tolerantTokenPattern] tolère en
/// plus du jeton (casse, blancs, soulignements, barres obliques inversées,
/// crochets) est retiré. Deux textes que le motif apparie ont la même clé ;
/// l'inverse est revérifié avec le motif exact.
String _cleLache(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[\s_\\\[\]]'), '');
