part of 'ecluse.dart';

/// Clé d'identité pour les types **autres que `nom`** : l'identité est la
/// valeur exacte. Deux adresses ou deux téléphones qui se ressemblent ne
/// doivent jamais être fusionnés sur une simple heuristique. Les noms
/// suivent une résolution différente, plus riche — voir
/// [_resolveNomToken].
String _identityKey(DetectedEntity entity) =>
    '${entity.type.name}:${entity.value}';

/// Ensemble de segments (minuscules) déjà associés à un jeton `nom`.
final class _NomIdentity {
  _NomIdentity(this.segments, this.token, this.gender, this.doc,
      {Map<String, String>? surfaces, this.variantes = 1})
      : surfaces = surfaces ?? {};

  /// Dernier document (numéro d'appel dans le dossier) où l'identité a été
  /// vue : la règle d'inclusion ne s'applique qu'au sein d'un document.
  int doc;

  Set<String> segments;

  /// Jeton de base (`[NOM_1]`) : celui de la première écriture de l'identité.
  final String token;

  /// Écritures déjà vues de l'identité (P2-400) : la surface exacte
  /// (`DetectedEntity.value`, casse et blancs compris) et son jeton. Une
  /// surface nouvelle reçoit le jeton suivant de l'identité (`[NOM_1.2]`),
  /// pour que chaque jeton ait une seule valeur et que la restauration rende
  /// exactement ce qui était écrit.
  final Map<String, String> surfaces;

  /// Dernier numéro de variante attribué (1 = seule l'écriture de base).
  int variantes;

  /// `'m'`, `'f'` ou `null` : sexe indiqué par la civilité qui précède la
  /// mention (« M. », « Mme »…), quand il y en a une.
  String? gender;
}

/// Sexe indiqué par la civilité qui précède immédiatement [start] dans
/// [text], ou `null`. Sert à ne pas fusionner « M. Jean Dupont » et
/// « Mme Dupont » (un couple) sur leur seul patronyme commun.
String? _genderBefore(String text, int start) {
  final head = text.substring(start < 20 ? 0 : start - 20, start);
  // Sans tenir compte de la casse : en minuscules ou en capitales, la
  // civilité reste hors de la mention (P2-145) et doit encore séparer un
  // couple.
  if (RegExp(r'(?:^|[^\wÀ-ÿ])(?:M\.|Mr\.?|Monsieur)[ \t\u00A0\u202F]*$',
          caseSensitive: false)
      .hasMatch(head)) {
    return 'm';
  }
  if (RegExp(
          r'(?:^|[^\wÀ-ÿ])(?:Mme|Mlle|Mrs\.?|Madame|Mademoiselle)'
          r'[ \t\u00A0\u202F]*$',
          caseSensitive: false)
      .hasMatch(head)) {
    return 'f';
  }
  return null;
}

/// Segments (minuscules, sans doublons) d'une mention de nom — insensible
/// à l'ordre et à la casse : « Dubreuil Thomas » et « Thomas Dubreuil »
/// produisent le même ensemble.
///
/// Une civilité de genre **en tête** (« m. », « mme ») n'est pas un segment :
/// `NomMinusculesDetector` l'inclut dans la mention, `NameDetector` la laisse
/// en clair ; sans ce retrait, « m. antoine lacombe » et « M. Antoine
/// Lacombe » (même personne, casses différentes) recevaient deux jetons
/// (P2-145). Le sexe qu'elle indique est rendu par [_genreEnTete].
Set<String> _nameSegments(String value) {
  final mots = value
      .toLowerCase()
      .replaceAll(',', ' ')
      .split(RegExp(r'\s+'))
      .where((segment) => segment.isNotEmpty)
      .toList();
  if (mots.length > 1 && _civilitesGenre.containsKey(mots.first)) {
    mots.removeAt(0);
  }
  return mots.toSet();
}

/// Civilités de genre (minuscules, point compris) et sexe indiqué.
const Map<String, String> _civilitesGenre = {
  'm.': 'm', 'm': 'm', 'mr': 'm', 'mr.': 'm', 'monsieur': 'm', //
  'mme': 'f', 'mme.': 'f', 'mlle': 'f', 'mlle.': 'f', 'madame': 'f', //
  'mademoiselle': 'f',
};

/// Sexe indiqué par une civilité de genre en tête de [value], ou `null`.
String? _genreEnTete(String value) {
  final premier = value.trimLeft().split(RegExp(r'\s+')).first.toLowerCase();
  return _civilitesGenre[premier];
}

/// Résout le jeton d'une entité `nom`, en fusionnant les mentions
/// **partielles** avec une identité déjà établie dans le même document —
/// sans quoi une re-mention par le seul patronyme (« Dr Costa » après
/// « Dr Nadia Costa »), par initiale + patronyme (« S. Reynaud » après
/// « Mme Sandra Reynaud ») ou à ordre nom/prénom inversé (« Thomas
/// Dubreuil » après « Dubreuil Thomas ») recevrait à tort un jeton séparé,
/// laissant croire au LLM qu'il s'agit d'une personne différente.
///
/// Règle : les segments de la nouvelle mention et ceux d'une identité déjà
/// connue sont comparés par **inclusion** (l'un est un sous-ensemble de
/// l'autre), pas par égalité stricte — c'est ce qui permet à un patronyme
/// seul (« Costa », un segment) de rejoindre une identité plus complète
/// (« Nadia Costa », deux segments), tout en refusant de fusionner deux
/// mentions dont les segments se contredisent (« Morel Hélène » ne
/// contient pas « Antoine » : ne fusionne jamais avec « MOREL Antoine »,
/// même patronyme partagé). Quand une mention plus complète rejoint une
/// identité déjà établie sous une forme partielle, l'identité est mise à
/// jour vers la forme la plus riche, pour que les mentions suivantes
/// continuent de s'y rattacher correctement. **Valeur restaurée** (P2-400) :
/// plus d'harmonisation. Chaque écriture exacte reçoit son jeton, `[NOM_1]` pour
/// la première, `[NOM_1.2]`, `[NOM_1.3]`… pour les suivantes ([_jetonDeSurface]),
/// donc un jeton n'a qu'une valeur et la restauration est exacte.
///
/// **Ambiguïté assumée** : si la mention correspond à *plusieurs*
/// identités déjà établies et distinctes (deux personnes homonymes déjà
/// identifiées séparément dans le document), aucune fusion n'est risquée —
/// mieux vaut un jeton supplémentaire qu'une mauvaise attribution
/// d'identité.
String _resolveNomToken(
  DetectedEntity entity,
  _Etat etat,
  int docId,
  String text, {
  DetectedEntity? suivante,
}) {
  final segmentsSeuls = _nameSegments(entity.value);
  // « MAS, Pierre » rendu en deux entités (P2-416) : le patronyme seul porte
  // aussi le prénom qui le suit, sinon il rejoindrait par inclusion une autre
  // personne du même patronyme (« Claire MAS ») ou serait rejoint par elle
  // (« Bastien MAS ») : le LLM lirait une seule personne.
  final prenomSuivant = _prenomDerrierePatronyme(entity, suivante, text, etat);
  var segments = segmentsSeuls;
  if (prenomSuivant != null) segments = {...segmentsSeuls, prenomSuivant};
  final gender =
      _genderBefore(text, entity.start) ?? _genreEnTete(entity.value);
  // Deux civilités de sexe différent désignent deux personnes, même avec un
  // patronyme commun (un couple).
  bool compatible(_NomIdentity identity) =>
      !(gender != null && identity.gender != null && gender != identity.gender);

  // Seules les identités qui partagent au moins un segment avec la mention
  // peuvent correspondre (les deux sens de l'inclusion l'exigent) : l'index
  // évite de comparer chaque mention à toutes les identités du dossier (P2-64).
  List<_NomIdentity> rattachables(Set<String> segs) => etat
      .candidats(segs)
      .where(
        (identity) =>
            (etat.regle == RegleNoms.inclusion || identity.doc == docId) &&
            compatible(identity) &&
            (segs.every(identity.segments.contains) ||
                identity.segments.every(segs.contains)),
      )
      .toList();
  var matches = rattachables(segments);
  // Le prénom porté ne doit jamais créer d'ambiguïté (reprise 1) : si, avec
  // lui, la mention correspond à plusieurs identités (« M. Pierre MAS » coupé
  // en « Pierre » et « MAS » : deux identités pour une personne), on revient à
  // la résolution du patronyme seul, celle d'avant P2-416.
  if (prenomSuivant != null && matches.length > 1) {
    segments = segmentsSeuls;
    matches = rattachables(segments);
  }

  if (matches.length == 1) {
    final identity = matches.single;
    identity.doc = docId;
    identity.gender ??= gender;
    if (segments.length > identity.segments.length) {
      // Forme la plus complète rencontrée : l'identité la reprend pour que les
      // mentions suivantes s'y rattachent. La **valeur** restaurée, elle, n'est
      // plus harmonisée (P2-400) : chaque écriture a son propre jeton.
      final anciens = identity.segments;
      identity.segments = segments;
      etat.reindexe(identity, anciens);
    }
    return _jetonDeSurface(identity, entity.value, etat);
  }

  // Entre documents d'un dossier (N1, `agent/specs/P2-05.md` § 5) : seule une
  // identité complète identique (deux segments au moins) rejoint une identité
  // d'un document précédent ; une mention partielle reçoit un nouveau jeton.
  if (matches.isEmpty &&
      etat.regle == RegleNoms.identiteComplete &&
      segments.length >= 2) {
    final anterieures = etat
        .candidats(segments)
        .where((identity) =>
            identity.doc != docId &&
            compatible(identity) &&
            identity.segments.length == segments.length &&
            segments.every(identity.segments.contains))
        .toList();
    if (anterieures.length == 1) {
      final identity = anterieures.single;
      identity.doc = docId;
      identity.gender ??= gender;
      return _jetonDeSurface(identity, entity.value, etat);
    }
  }

  final token =
      _freshToken(EntityType.nom, etat.counterByType, etat.zoneValeurs);
  etat.attribues.add(token);
  etat.mapping[token] = entity.value;
  etat.ajouteIdentite(_NomIdentity(segments, token, gender, docId,
      surfaces: {entity.value: token}));
  return token;
}

/// Prénom (minuscules) écrit juste derrière [entity] après une virgule
/// (« MAS, Pierre »), ou `null`. Ne s'applique qu'à un patronyme **seul** déjà
/// établi comme patronyme dans le texte (`etat.patronymes`, établi par
/// « Claire MAS » ou « Mme MAS ») : une liste de prénoms (« Marie, Pierre »)
/// n'est pas un « NOM, Prénom » et garde sa résolution d'avant. Même ligne,
/// virgule et blancs simples seulement. Sens « masquer au moins autant » :
/// séparer deux personnes ne démasque rien.
String? _prenomDerrierePatronyme(
  DetectedEntity entity,
  DetectedEntity? suivante,
  String text,
  _Etat etat,
) {
  if (suivante == null || suivante.type != EntityType.nom) return null;
  final seul = entity.value.trim();
  if (seul.contains(RegExp(r'[\s,]')) ||
      !etat.patronymes.contains(seul.toLowerCase())) {
    return null;
  }
  final prenom = suivante.value.trim();
  if (prenom.isEmpty || prenom.contains(RegExp(r'[\s,]'))) return null;
  // Reprise 1 : le mot suivant n'est porté que s'il est un prénom (casse
  // « Prénom », connu de la liste des prénoms) et ni un patronyme établi ni un
  // mot en capitales : « MAS, DUPONT » ou « MAS, Martin » (avec « Mme MARTIN »
  // plus loin) est une énumération de patronymes, pas un « NOM, Prénom ».
  final bas = prenom.toLowerCase();
  final casseTitre = prenom == bas.replaceRange(0, 1, bas[0].toUpperCase());
  if (!casseTitre || etat.patronymes.contains(bas) || !_estPrenomConnu(bas)) {
    return null;
  }
  final entre = text.substring(entity.end, suivante.start);
  if (!RegExp(r'^,[ \t\u00A0]?$').hasMatch(entre)) return null;
  return prenom.toLowerCase();
}

/// [mot] (minuscules) est-il dans la liste des prénoms français, avec ou sans
/// accents ?
bool _estPrenomConnu(String mot) {
  const accents = {
    'à': 'a', 'â': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
    'î': 'i', 'ï': 'i', 'ô': 'o', 'ö': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', //
    'ÿ': 'y', 'ç': 'c', 'œ': 'oe', 'æ': 'ae', 'ñ': 'n', //
  };
  final plie = mot.split('').map((c) => accents[c] ?? c).join();
  return frenchFirstNames.contains(mot) || frenchFirstNames.contains(plie);
}

/// Jeton de l'écriture [valeur] d'une identité déjà établie (P2-400) : celui
/// qu'elle a déjà reçu, sinon la variante suivante (`[NOM_1.2]`, `[NOM_1.3]`…).
/// Le numéro de variante saute tout jeton déjà présent dans le texte
/// d'origine, comme [_freshToken] pour le numéro de base.
String _jetonDeSurface(
  _NomIdentity identity,
  String valeur,
  _Etat etat,
) {
  final existant = identity.surfaces[valeur];
  if (existant != null) return existant;
  final base = identity.token.substring(0, identity.token.length - 1);
  var k = identity.variantes;
  String token;
  do {
    k++;
    token = '$base.$k]';
  } while (
      tolerantTokenPattern(token).hasMatch(_zoneCrochets(etat.zoneValeurs)));
  identity.variantes = k;
  identity.surfaces[valeur] = token;
  etat.attribues.add(token);
  etat.mapping[token] = valeur;
  return token;
}

/// `[NOM_n.k]`, `k` quelconque, avec la même tolérance que
/// [tolerantTokenPattern] : un texte qui contient une variante du numéro [n]
/// interdit ce numéro de base (P2-400), sinon une restauration remplacerait
/// ce passage par la valeur d'une personne.
RegExp _variantesDuNumero(int n) => RegExp(
      r'\[\s*NOM(?:\\?[ _])*'
      '$n'
      r'\.[0-9]+\s*\\?\]',
      caseSensitive: false,
    );

/// Prochain jeton libre pour [type] : saute tout numéro dont le jeton figure
/// déjà dans le texte d'origine (comparaison tolérante, la même que celle de
/// la restauration). Sans cela, un texte qui contient `[NOM_1]` serait
/// confondu avec un jeton généré et `restore` réinjecterait la valeur d'une
/// personne à la place du texte de l'utilisateur.
String _freshToken(
  EntityType type,
  Map<EntityType, int> counterByType,
  String text,
) {
  var next = counterByType[type] ?? 0;
  String token;
  do {
    next++;
    token = '[${entityTypeLabel(type)}_$next]';
  } while (tolerantTokenPattern(token).hasMatch(_zoneCrochets(text)) ||
      (type == EntityType.nom &&
          _variantesDuNumero(next).hasMatch(_zoneCrochets(text))));
  counterByType[type] = next;
  return token;
}

/// Dernier texte examiné et ses segments `[...]` sans crochet intérieur, joints
/// par un saut de ligne. Un motif de jeton commence par `[` et finit par `]` sans
/// autre crochet : il ne peut se trouver que dans un tel segment. Relever ces
/// segments une fois par texte, au lieu d'appliquer le motif au texte entier pour
/// chaque nouveau jeton, évite un coût quadratique (P2-64).
String? _texteExamine;
String _zoneExaminee = '';

String _zoneCrochets(String text) {
  if (!identical(text, _texteExamine)) {
    _texteExamine = text;
    _zoneExaminee = [
      for (final m in RegExp(r'\[[^\[\]]*\]').allMatches(text)) m[0]!
    ].join('\n');
  }
  return _zoneExaminee;
}
