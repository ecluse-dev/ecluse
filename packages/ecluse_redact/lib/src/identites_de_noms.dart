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
      {Map<String, String>? surfaces,
      this.variantes = 1,
      this.exacteSeulement = false})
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

  /// P2-1563 : l'identité a été rejointe à segments identiques alors que
  /// d'autres la recoupaient. Elle n'accueille plus une mention plus complète
  /// ou plus courte, qui reste ambiguë.
  bool exacteSeulement;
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
/// d'identité. **Segments identiques** (P2-1563) : ils passent avant cette
/// ambiguïté. « Julie Zorbel » répété après « Julie » et « M. Zorbel » recoupe
/// trois identités mais n'en répète qu'une, et la reprend. À plusieurs
/// identités identiques (« M. Zorbel », « Mme Zorbel »), seul le même sexe,
/// ou son absence des deux côtés, départage.
String _resolveNomToken(
  DetectedEntity entity,
  _Etat etat,
  int docId,
  String text,
) {
  final segments = _nameSegments(entity.value);
  final gender =
      _genderBefore(text, entity.start) ?? _genreEnTete(entity.value);
  // Deux civilités de sexe différent désignent deux personnes, même avec un
  // patronyme commun (un couple).
  bool compatible(_NomIdentity identity) =>
      !(gender != null && identity.gender != null && gender != identity.gender);

  // Seules les identités qui partagent au moins un segment avec la mention
  // peuvent correspondre (les deux sens de l'inclusion l'exigent) : l'index
  // évite de comparer chaque mention à toutes les identités du dossier (P2-64).
  final matches = etat
      .candidats(segments)
      .where(
        (identity) =>
            (etat.regle == RegleNoms.inclusion || identity.doc == docId) &&
            compatible(identity) &&
            (segments.every(identity.segments.contains) ||
                identity.segments.every(segments.contains)),
      )
      .toList();

  final identiques = [
    for (final identity in matches)
      if (identity.segments.length == segments.length &&
          segments.every(identity.segments.contains))
        identity
  ];

  _NomIdentity? retenue;
  if (matches.length == 1) {
    if (!matches.single.exacteSeulement || identiques.length == 1) {
      retenue = matches.single;
    }
  } else {
    final memeSexe = identiques.where((i) => i.gender == gender).toList();
    final departagees = memeSexe.length == 1 ? memeSexe : identiques;
    if (departagees.length == 1) {
      retenue = departagees.single..exacteSeulement = true;
    }
  }

  if (retenue != null) {
    final identity = retenue;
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
  if (identiques.isEmpty &&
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
      if (matches.isNotEmpty) identity.exacteSeulement = true;
      return _jetonDeSurface(identity, entity.value, etat);
    }
  }

  final token = _freshToken(
      EntityType.nom, etat.counterByType, etat.zoneValeurs,
      depart: etat.decalage);
  etat.attribues.add(token);
  etat.mapping[token] = entity.value;
  etat.ajouteIdentite(_NomIdentity(segments, token, gender, docId,
      surfaces: {entity.value: token}));
  return token;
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
      r'\[\s*NOM(?:\\?[ _\u00a0\u202f\u2009])*'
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
  String text, {
  int depart = 0,
}) {
  var next = counterByType[type] ?? depart;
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
