part of 'ecluse.dart';

/// Libellé du jeton qui protège un littéral de forme jeton du texte d'entrée
/// (P2-400, reprise 1).
const String _libelleLitteral = 'LITTERAL';

/// Forme d'un jeton dans le texte d'entrée, **tous types** : `[LIBELLE_n]` ou
/// `[LIBELLE_n.k]`, avec la tolérance de [tolerantTokenPattern] (casse, blancs
/// autour du libellé, soulignement facultatif ou échappé, crochets échappés à
/// la Markdown) et **aucune** autour du point, comme la restauration. Les deux
/// crochets échappés, ou aucun : une barre oblique devant le seul crochet
/// ouvrant n'est pas prise (elle reste devant le jeton de protection).
///
/// Pourquoi tous les types et toute variante, et pas seulement les jetons
/// attribués : la restauration remplace tout ce qu'elle reconnaît, et un
/// jeton que ce texte n'a pas encore reçu (document suivant d'un dossier,
/// numérotation de session, repli d'une variante sur sa base) le serait aussi.
/// Un passage de cette forme n'est jamais laissé tel quel dans le texte envoyé.
final RegExp _formeLitterale = () {
  final sep = r'(?:\\?[ _\u00a0\u202f\u2009])*';
  final libelles = [
    for (final t in EntityType.values) entityTypeLabel(t),
    _libelleLitteral,
  ].map((l) => RegExp.escape(l).replaceAll('_', sep)).join('|');
  final interieur = '\\s*(?:$libelles)$sep[0-9]+(?:\\.[0-9]+)?\\s*';
  return RegExp(
    '\\\\\\[$interieur\\\\\\]|\\[$interieur\\\\?\\]',
    caseSensitive: false,
  );
}();

/// Passages de [text] qui ont la forme d'un jeton et qu'aucune entité de
/// [entites] (triées, sans chevauchement) ne touche. Un passage qui recouvre
/// une entité, même en partie, est écarté : il fait alors partie de la valeur
/// masquée (c'est le cas d'un littéral dans une adresse), que la protection
/// des numéros (`_freshToken`) couvre.
List<({int start, int end})> _litterauxHorsEntites(
    String text, List<DetectedEntity> entites) {
  if (!text.contains('[')) return const [];
  // Formes que la restauration signale comme jeton déformé (P2-648) : sans
  // neutralisation, un texte d'utilisateur qui les contient reviendrait avec
  // un signal « jeton non restauré » à tort (P2-654). Mêmes motifs que le
  // signalement : on neutralise exactement ce qu'il signalerait.
  final candidats = <({int start, int end})>[
    for (final m in _formeLitterale.allMatches(text))
      (start: m.start, end: m.end),
    for (final m in _formeJetonSeparateur.allMatches(text))
      (start: m.start, end: m.end),
    for (final m in _formeJetonCrochetFermantPerdu.allMatches(text))
      (start: m.start, end: m.end),
  ]..sort((a, b) => a.start.compareTo(b.start));
  final trouves = <({int start, int end})>[];
  var i = 0;
  var fin = 0;
  for (final m in candidats) {
    if (m.start < fin) continue;
    while (i < entites.length && entites[i].end <= m.start) {
      i++;
    }
    if (i < entites.length && entites[i].start < m.end) continue;
    trouves.add(m);
    fin = m.end;
  }
  return trouves;
}

/// Jeton `[LITTERAL_n]` du passage [valeur] : un par passage distinct, même
/// jeton à chaque occurrence. Il est attribué comme tout jeton (carte, jetons
/// du dossier) pour que la restauration, le dossier et la session le traitent
/// comme un jeton émis.
///
/// Le numéro évite tout numéro dont le jeton figure dans le texte d'entrée,
/// valeurs d'entités comprises (`etat.zoneEntree`, P2-400 reprise 2) : une
/// valeur de secret qui contiendrait `[LITTERAL_1]` ne doit pas partager son
/// numéro avec un littéral du même texte. Entre documents d'un dossier, un
/// numéro déjà attribué ne peut pas être repris ; c'est la restauration en une
/// passe, qui ne relit jamais une valeur insérée, qui le rend sans effet.
String _jetonDeLitteral(String valeur, _Etat etat) {
  final cle = '\u0000litteral\u0000$valeur';
  var jeton = etat.tokenByIdentity[cle];
  if (jeton == null) {
    do {
      etat.litteraux++;
      jeton = '[${_libelleLitteral}_${etat.litteraux}]';
    } while (tolerantTokenPattern(jeton).hasMatch(etat.zoneEntree));
    etat.tokenByIdentity[cle] = jeton;
    etat.attribues.add(jeton);
  }
  etat.mapping[jeton] = valeur;
  return jeton;
}

/// Refuse, **avant toute modification de l'état**, un texte qui demanderait
/// plus de numéros qu'il n'en reste à un dossier à numérotation décalée
/// (P2-652). Borne haute des numéros nécessaires : le nombre de valeurs
/// distinctes (casse ignorée) par type ; une identité déjà connue n'en
/// consomme pas, donc le refus est parfois prudent, jamais tardif. Sans effet
/// hors option.
void _verifieMargeDeNumerotation(List<DetectedEntity> entites, _Etat etat) {
  if (etat.decalage == 0) return;
  final distinctes = <EntityType, Set<String>>{};
  for (final e in entites) {
    (distinctes[e.type] ??= {}).add(e.value.toLowerCase());
  }
  for (final e in distinctes.entries) {
    final utilises =
        (etat.counterByType[e.key] ?? etat.decalage) - etat.decalage;
    if (utilises + e.value.length > _margeNumerotation) {
      throw const NumerotationEpuiseeException();
    }
  }
}
