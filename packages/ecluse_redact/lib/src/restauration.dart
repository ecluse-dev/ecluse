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
  r'^(?:\\\[\s*NOM(?:\\?[ _])*([0-9]+)\.([0-9]+)\s*\\\]'
  r'|\[\s*NOM(?:\\?[ _])*([0-9]+)\.([0-9]+)\s*\\?\])$',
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
]) {
  // Un jeton ne peut se trouver que dans un segment `[...]` sans crochet. Si
  // aucune valeur ne contient de crochet ni de barre oblique inversée, les
  // remplacements ne peuvent ni en créer ni en défaire : un seul parcours des
  // segments donne le même résultat que les remplacements successifs, sans
  // le coût « jetons × taille du texte » (P2-64). Sinon, ancien parcours.
  final clesDeJetons = {for (final k in mapping.keys) _cleLache(k)};
  // La valeur d'un jeton `[LITTERAL_n]` est un passage du texte d'origine : le
  // parcours des segments ne la relit jamais, elle ne peut donc ni recréer ni
  // défaire un jeton (P2-400, reprise 1).
  if (mapping.entries.any((e) =>
      !_estJetonDeLitteral(e.key) &&
      _peutRecreerUnJeton(e.value, clesDeJetons))) {
    return _restoreSequentiel(text, mapping, replis);
  }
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

  return text.replaceAllMapped(_segment, (m) {
    final segment = m[0]!;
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
    return segment;
  });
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

List<JetonNonRestaure> _jetonsNonRestaures(String texteRestaure) {
  final trouves = <JetonNonRestaure>[];
  for (final m in _formeJetonCrochets.allMatches(texteRestaure)) {
    trouves.add(JetonNonRestaure(m[1]!, m[2]!));
  }
  for (final m in _formeJetonSansCrochets.allMatches(texteRestaure)) {
    final sansCrochets = m[0]!;
    final coupure = sansCrochets.lastIndexOf('_');
    trouves.add(JetonNonRestaure(
      sansCrochets.substring(0, coupure),
      sansCrochets.substring(coupure + 1),
    ));
  }
  return trouves;
}

final RegExp _segment = RegExp(r'\\?\[[^\[\]]*\]');

/// Une valeur ne peut recréer ni défaire un jeton que si elle contient une
/// barre oblique inversée, un crochet isolé (qui se combinerait avec le texte
/// voisin) ou un segment `[...]` que [tolerantTokenPattern] confondrait avec
/// un jeton. Un courriel obfusqué `jean[at]example.fr` n'en est pas un : sans
/// cette précision, il imposait l'ancien parcours (jetons × texte, P2-85).
bool _peutRecreerUnJeton(String valeur, Set<String> clesDeJetons) {
  if (valeur.contains('\\')) return true;
  if (!valeur.contains('[') && !valeur.contains(']')) return false;
  final sansSegments = valeur.replaceAll(_segment, '');
  if (sansSegments.contains('[') || sansSegments.contains(']')) return true;
  return _segment
      .allMatches(valeur)
      .any((m) => clesDeJetons.contains(_cleLache(m[0]!)));
}

/// Clé de rapprochement large : tout ce que [tolerantTokenPattern] tolère en
/// plus du jeton (casse, blancs, soulignements, barres obliques inversées,
/// crochets) est retiré. Deux textes que le motif apparie ont la même clé ;
/// l'inverse est revérifié avec le motif exact.
String _cleLache(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[\s_\\\[\]]'), '');

String _restoreSequentiel(
  String text,
  Map<String, String> mapping, [
  List<JetonNonRestaure>? replis,
]) {
  // Les variantes inconnues d'abord, par la valeur de la base **de la table
  // d'origine** : une valeur qui contiendrait un `[NOM_1.3]` littéral ne doit
  // pas être réinterprétée par les remplacements qui suivent (P2-400).
  final clesConnues = {for (final k in mapping.keys) _cleLache(k)};
  var result = text.replaceAllMapped(_segment, (m) {
    final segment = m[0]!;
    if (clesConnues.contains(_cleLache(segment))) return segment;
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
    return segment;
  });
  // Les littéraux en dernier : leur valeur est un jeton d'apparence que les
  // remplacements des jetons émis ne doivent pas relire (P2-400, reprise 1).
  for (final litteraux in [false, true]) {
    for (final entry in mapping.entries) {
      if (_estJetonDeLitteral(entry.key) != litteraux) continue;
      result = result.replaceAll(tolerantTokenPattern(entry.key), entry.value);
    }
  }
  return result;
}
