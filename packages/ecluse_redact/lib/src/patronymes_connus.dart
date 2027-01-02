part of 'ecluse.dart';

/// Pourquoi une entrée de [PatronymesConnus] est refusée (P2-243). Le motif ne
/// porte jamais la valeur refusée : une liste de patients est une donnée de
/// l'application, elle ne doit finir ni dans un message d'exception ni dans un
/// journal.
enum MotifPatronymeRefuse {
  /// Entrée vide ou faite d'espaces.
  vide,

  /// Un seul mot de moins de deux lettres.
  tropCourt,

  /// Un seul mot **écrit en capitales** qui est un sigle exclu du détecteur de
  /// noms (« EVA », « HTA »…) : il serait ignoré sans message, ce que la règle 4
  /// de `CLAUDE.md` interdit. Depuis P2-253, la même entrée écrite avec une
  /// majuscule initiale et des minuscules (« Eva ») est acceptée : le prénom
  /// d'une patiente ne rend plus toute la liste inutilisable. Dans le texte, le
  /// sigle « EVA » en capitales n'est jamais masqué à cause de la liste.
  sigleExclu,

  /// Plus de [PatronymesConnus.motsMax] mots : ce n'est plus un nom.
  tropDeMots,
}

/// Levée par [PatronymesConnus.new] et [Dossier.ajouterPatronymes] quand au
/// moins une entrée est refusée. **Rien n'est retenu** (tout ou rien) : une
/// liste à moitié acceptée serait un masquage que l'application ne voit pas.
///
/// Le message donne, par motif, **le nombre** d'entrées refusées : jamais une
/// entrée, jamais son rang dans la liste.
final class PatronymesRefusesException implements Exception {
  PatronymesRefusesException(Map<MotifPatronymeRefuse, int> parMotif)
      : parMotif = Map.unmodifiable(parMotif);

  /// Nombre d'entrées refusées, par motif (les motifs à zéro sont absents).
  final Map<MotifPatronymeRefuse, int> parMotif;

  /// Nombre total d'entrées refusées.
  int get total => parMotif.values.fold(0, (a, b) => a + b);

  @override
  String toString() => 'PatronymesRefusesException : $total entrée(s) '
      'refusée(s), liste non retenue (${[
        for (final e in parMotif.entries) '${e.key.name} : ${e.value}'
      ].join(', ')}).';
}

/// Liste de patronymes fournie par l'application **avant** la première pièce
/// d'un [Dossier] (patients, salariés, planning) : option B de
/// `agent/specs/P2-219.md`, décisions du 21 novembre dans `DECISIONS.md`.
///
/// **Ce que la liste fait.** Elle amorce la deuxième passe de `NameDetector`
/// comme un patronyme établi par une pièce précédente : un patronyme seul
/// (« Le dossier de Verdier », « VERDIER ») est masqué dès la première pièce.
/// Elle amorce aussi `NomMinusculesDetector` (P2-1606) : un nom de la liste
/// écrit en minuscules (« vu verdier ») est masqué.
///
/// **Coût accepté** (décision 375) : le mot ordinaire homonyme d'un nom de la
/// liste est masqué partout, même en minuscules (« un petit effort » quand la
/// liste contient « Petit », « le marchand est venu » avec « Marchand »). Aucune
/// garde de mot courant n'est posée : essayée par P2-1590, elle ne reconnaissait
/// aucun des patronymes-mots du jeu. Exception : un nom aussi passé à
/// `ajouterNomsDejaMasques` garde la règle de ce canal (le sas de la démo).
///
/// **Ce qu'elle ne fait pas** (`LIMITES.md` § 8) : une liste est une liste de
/// *mots*, pas de personnes. Un nom qui est aussi un mot courant (« Petit »,
/// « Marchand ») ou une commune (« Vesoul ») est masqué partout où il s'écrit
/// avec une majuscule, y compris dans « Petit déjeuner » : l'application le
/// déclenche en le fournissant. La comparaison se fait mot à mot : un nom à
/// particule (« de La Fontaine ») ou à plusieurs mots ne correspond à rien. Un
/// pluriel n'est pas rattrapé ; des fautes de frappe, seules la lettre doublée
/// et l'échange de deux lettres le sont (P2-1840). Deux noms de la liste côte à
/// côte (« Verdier Lenoir ») donnent un seul jeton.
///
/// **Opacité**, même règle que `TableDeCorrespondance` : [toString] ne dit que
/// le nombre d'entrées ; pas d'`==` ; le type n'est ni une `Iterable` ni une
/// `Map`, donc `jsonEncode` le refuse ; [vider] efface la copie de la
/// bibliothèque. Aucune valeur dans un message d'exception, aucun compte dans
/// le journal d'audit, aucune écriture sur disque. L'application garde ses
/// propres copies de sa liste : l'opacité protège de l'affichage accidentel,
/// pas de la mémoire du processus.
final class PatronymesConnus {
  /// Nombre de mots au-delà duquel une entrée n'est plus un nom.
  static const int motsMax = 4;

  /// Construit la liste depuis [noms], en une passe : toute entrée refusée lève
  /// [PatronymesRefusesException] (comptes par motif, sans valeur) et la liste
  /// n'est pas construite. Les doublons (casse et blancs ignorés) comptent pour
  /// une entrée.
  factory PatronymesConnus(Iterable<String> noms) {
    final entrees = <String>{};
    final seuls = <String>{};
    final refus = <MotifPatronymeRefuse, int>{};
    void refuse(MotifPatronymeRefuse m) => refus[m] = (refus[m] ?? 0) + 1;
    for (final brut in noms) {
      final mots = brut.trim().split(RegExp(r'\s+'))
        ..removeWhere((m) => m.isEmpty);
      if (mots.isEmpty) {
        refuse(MotifPatronymeRefuse.vide);
      } else if (mots.length > motsMax) {
        refuse(MotifPatronymeRefuse.tropDeMots);
      } else if (mots.length == 1 && mots.first.runes.length < 2) {
        refuse(MotifPatronymeRefuse.tropCourt);
      } else if (mots.length == 1 &&
          mots.first == mots.first.toUpperCase() &&
          NameDetector.estSigleExclu(mots.first)) {
        refuse(MotifPatronymeRefuse.sigleExclu);
      } else {
        entrees.add(mots.join(' ').toLowerCase());
        if (mots.length > 1 && !_estNomAParticule(mots)) {
          seuls.addAll(_motsSeuls(mots));
        }
      }
    }
    if (refus.isNotEmpty) throw PatronymesRefusesException(refus);
    return PatronymesConnus._(entrees, {...entrees, ...seuls});
  }

  PatronymesConnus._(this._entrees, this._noms);

  /// Liste vide (pour l'état d'un dossier sans liste).
  PatronymesConnus._vide()
      : _entrees = <String>{},
        _noms = <String>{};

  /// « de La Fontaine », « Le Gall » : des particules et **un seul** autre mot.
  /// C'est un seul nom, déjà cherché en entier (P2-1063) ; en retenir le
  /// dernier mot couperait la mention entière en deux jetons.
  static bool _estNomAParticule(List<String> mots) =>
      mots.any((m) => _particules.contains(m.toLowerCase())) &&
      mots.where((m) => !_particules.contains(m.toLowerCase())).length == 1;

  /// Les mots d'une entrée de plusieurs mots qui valent aussi seuls. Chacun est
  /// jugé seul et écarté **sans refuser l'entrée** : une particule, une
  /// civilité, un titre ou une marque de naissance n'est pas un nom (le retenir
  /// masquerait « La », « Docteur » ou « Née » partout) ; une initiale, un mot
  /// d'une lettre et un sigle exclu en capitales suivent la règle d'une entrée
  /// d'un seul mot. Une élision (« d'Artigues ») donne aussi le mot détaché.
  static Iterable<String> _motsSeuls(List<String> mots) sync* {
    for (final brut in mots) {
      if (_initiales.hasMatch(brut)) continue;
      final mot = brut.replaceAll(_bordsSansLettre, '');
      final elision = _elision.firstMatch(mot);
      for (final m in [mot, if (elision != null) mot.substring(elision.end)]) {
        if (m.runes.length < 2) continue;
        final bas = m.toLowerCase();
        final titre = bas[0].toUpperCase() + bas.substring(1);
        if (_particules.contains(bas) ||
            _jamaisSeuls.contains(bas) ||
            NameDetector.estCiviliteDeGenre(m) ||
            NameDetector.estCiviliteDeGenre(titre) ||
            NameDetector.estTitreProfessionnel(m) ||
            NameDetector.estTitreProfessionnel(titre) ||
            (m == m.toUpperCase() && NameDetector.estSigleExclu(m))) {
          continue;
        }
        yield bas;
      }
    }
  }

  static const Set<String> _particules = {
    'de', 'du', 'des', 'le', 'la', 'les', 'van', 'von', 'der', 'den', 'di', //
    'da', 'del', 'della', 'das', 'do', 'dos', 'el', 'al', 'ben', 'bin', //
    'bint', 'ibn', 'ter', 'ten', 'zu', 'af', //
  };

  /// Marques de naissance et civilités plurielles.
  static const Set<String> _jamaisSeuls = {
    'né', 'née', 'ne', 'nee', 'ép', 'ep', 'épouse', 'epouse', 'veuve', //
    'vve', 'dit', 'dite', 'et', //
    'mm', 'mmes', 'mesdames', 'messieurs', 'mesdemoiselles', //
  };

  static final RegExp _initiales = RegExp(r'^(?:\p{L}\.-?)+$', unicode: true);
  static final RegExp _bordsSansLettre =
      RegExp(r'^[^\p{L}]+|[^\p{L}]+$', unicode: true);
  static final RegExp _elision =
      RegExp(r"^[dDlL]['’](?=\p{Lu})", unicode: true);

  // Minuscules, blancs normalisés : les entrées, et les mots de celles qui en
  // ont plusieurs. Privé : visible seulement de la bibliothèque `ecluse.dart`
  // (détection), jamais d'un appelant.
  final Set<String> _noms;
  final Set<String> _entrees;

  /// Nombre d'entrées distinctes (les mots d'une entrée ne comptent pas).
  int get length => _entrees.length;

  bool get isEmpty => _noms.isEmpty;
  bool get isNotEmpty => _noms.isNotEmpty;

  /// Efface la copie en mémoire. Ne touche pas aux copies de l'application.
  void vider() {
    _entrees.clear();
    _noms.clear();
  }

  /// Jamais un nom : seulement le nombre d'entrées.
  @override
  String toString() => 'PatronymesConnus($length nom${length > 1 ? 's' : ''})';
}

/// Clés de zone : le témoin, mis quand une écriture sans accent a été ajoutée,
/// et l'extinction de la règle (seconde lecture de l'union, P2-1827).
final Object _cleTemoinAccents = Object();
final Object _cleSansAccents = Object();

class _TemoinAccents {
  bool appliquee = false;
}

/// P2-1827 : les écritures de [vue], en minuscules, qui ne diffèrent d'une
/// entrée de [noms] que par les accents (« Maelric » pour « Maëlric », et
/// l'inverse) ou, entre deux mots, par les blancs (P2-1854). Elles sont ensuite traitées comme l'entrée elle-même, par les
/// mêmes détecteurs : la liste est tapée à part du texte, souvent sur un autre
/// clavier. Les accents ne sont repliés qu'ici, le texte n'est jamais réécrit.
///
/// Même coût qu'une entrée exacte (décision 375) : « Côté » sur la liste masque
/// aussi « cote », et l'inverse.
Set<String> _ecrituresSansAccent(String vue, Set<String> noms) {
  if (noms.isEmpty || drapeau(_cleSansAccents) == true) return const {};
  // Le texte replié, et pour chacun de ses caractères sa position dans `vue`.
  final replie = StringBuffer();
  final positions = <int>[];
  var accentue = false;
  // P2-1854 : entre deux mots, une espace insécable, une tabulation ou
  // plusieurs espaces valent une espace simple. Jamais un retour à la ligne :
  // deux lignes ne font pas un nom.
  var blancsReplies = false;
  var dansUnBlanc = false;
  for (var i = 0; i < vue.length; i++) {
    final blanc = _blancsDeListe.contains(vue[i]);
    if (blanc && (dansUnBlanc || vue[i] != ' ')) blancsReplies = true;
    if (blanc && dansUnBlanc) continue;
    dansUnBlanc = blanc;
    final lu = blanc ? ' ' : _replieAccent(vue[i]);
    if (!blanc && lu != vue[i].toLowerCase()) accentue = true;
    if (lu.isEmpty) continue;
    replie.write(lu);
    positions.add(i);
  }
  final texte = replie.toString();
  final ecritures = <String>{};
  // Les suites de lettres du texte : une entrée dont la première n'y est pas
  // ne peut pas s'y trouver, le texte n'est alors pas parcouru pour elle (une
  // liste compte parfois des milliers de noms).
  final presentes = {for (final m in _suiteDeLettres.allMatches(texte)) m[0]!};
  for (final nom in noms) {
    final cle =
        [for (var i = 0; i < nom.length; i++) _replieAccent(nom[i])].join();
    // Sans accent d'un côté ni de l'autre, seule l'écriture exacte existe,
    // sauf pour un nom de plusieurs mots autrement espacé dans le texte.
    if (cle.isEmpty ||
        (!accentue && cle == nom && !(blancsReplies && nom.contains(' ')))) {
      continue;
    }
    final tete = _suiteDeLettres.firstMatch(cle)?[0];
    if (tete != null && !presentes.contains(tete)) continue;
    for (var i = texte.indexOf(cle); i >= 0; i = texte.indexOf(cle, i + 1)) {
      final bout = i + cle.length;
      if ((i > 0 && _lettreDeListe.hasMatch(texte[i - 1])) ||
          (bout < texte.length && _lettreDeListe.hasMatch(texte[bout]))) {
        continue;
      }
      // Les diacritiques qui suivent la dernière lettre en font partie.
      final fin = bout < texte.length ? positions[bout] : vue.length;
      final ecrit = vue.substring(positions[i], fin).toLowerCase();
      // « le » n'est pas une écriture de « Lê », ni « de » de « Dé » : un mot
      // grammatical serait masqué partout.
      if (ecrit != nom &&
          !NameDetector.estGrammatical(ecrit) &&
          !PatronymesConnus._particules.contains(ecrit)) {
        ecritures.add(ecrit);
      }
    }
  }
  if (ecritures.isNotEmpty) {
    signale<_TemoinAccents>(_cleTemoinAccents, (t) => t.appliquee = true);
  }
  return ecritures;
}

/// La tabulation et les espaces d'Unicode (catégorie Zs).
const String _blancsDeListe =
    '\t \u00a0\u1680\u2000\u2001\u2002\u2003\u2004\u2005'
    '\u2006\u2007\u2008\u2009\u200a\u202f\u205f\u3000';
final RegExp _lettreDeListe = RegExp(r'\p{L}', unicode: true);
final RegExp _suiteDeLettres = RegExp(r'\p{L}+', unicode: true);

/// [caractere] (une unité de code) en minuscule et sans accent ; vide pour un
/// diacritique combinant (texte décomposé).
String _replieAccent(String caractere) {
  final code = caractere.codeUnitAt(0);
  if (code >= 0x300 && code <= 0x36F) return '';
  var bas = caractere.toLowerCase();
  // Une minuscule de plusieurs unités décalerait les positions.
  if (bas.length != 1) bas = caractere;
  return _lettresSansAccent[bas] ?? bas;
}

const Map<String, String> _lettresSansAccent = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ç': 'c', //
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ì': 'i', 'í': 'i', 'î': 'i', //
  'ï': 'i', 'ñ': 'n', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', //
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ý': 'y', 'ÿ': 'y', //
};

/// Longueur à partir de laquelle une entrée d'un seul mot est aussi reconnue
/// écrite avec une faute de frappe (P2-1840). En dessous, la mesure P2-1828
/// trouve trop de mots ordinaires à une faute d'un nom.
const int _lettresPourUneFaute = 6;

/// Mots de [texte] qui sont une entrée de [noms] avec **une lettre doublée**
/// (« Zelggof ») ou **deux lettres voisines échangées** (« Zeglof »), accents
/// repliés. Rend pour chacun (en minuscules, comme il est écrit) les entrées
/// qu'il déforme.
///
/// Ni lettre oubliée ni lettre voisine sur le clavier : « matin » serait pris
/// pour « Martin ». La variante vaut pour le seul appel, elle n'entre jamais
/// dans la liste du dossier ; le texte n'est pas réécrit.
Map<String, Set<String>> _variantesAUneFaute(String texte, Set<String> noms) {
  final entrees = <String, Set<String>>{};
  for (final nom in noms) {
    if (nom.length < _lettresPourUneFaute || !_motEntier.hasMatch(nom)) {
      continue;
    }
    entrees.putIfAbsent(_replie(nom), () => {}).add(nom);
  }
  final variantes = <String, Set<String>>{};
  if (entrees.isEmpty) return variantes;
  final vus = <String>{};
  for (final m in _motDuTexte.allMatches(texte)) {
    final bas = m[0]!.toLowerCase();
    if (bas.length < _lettresPourUneFaute ||
        !vus.add(bas) ||
        noms.contains(bas)) {
      continue;
    }
    final cle = _replie(bas);
    for (var i = 0; i + 1 < cle.length; i++) {
      final String candidat;
      if (cle[i] == cle[i + 1]) {
        candidat = cle.substring(0, i) + cle.substring(i + 1);
      } else {
        candidat =
            cle.substring(0, i) + cle[i + 1] + cle[i] + cle.substring(i + 2);
      }
      final trouvees = entrees[candidat];
      if (trouvees != null) {
        variantes.putIfAbsent(bas, () => {}).addAll(trouvees);
      }
    }
  }
  return variantes;
}

final RegExp _motDuTexte = RegExp(r'\p{L}[\p{L}\p{M}]*', unicode: true);
final RegExp _motEntier = RegExp(r'^\p{L}+$', unicode: true);

String _replie(String mot) {
  const avec = 'àâäéèêëîïôöùûüÿç';
  const sans = 'aaaeeeeiioouuuyc';
  final cle = StringBuffer();
  for (var i = 0; i < mot.length; i++) {
    final j = avec.indexOf(mot[i]);
    cle.write(j < 0 ? mot[i] : sans[j]);
  }
  return cle.toString();
}
