part of 'ecluse.dart';

// E-mail dicté (P2-776, décision 195) : « prénom point nom arobase domaine
// point fr », où la transcription écrit les mots « point » et « arobase ».
//
// `EmailDetector` ne lit pas cette forme, et les détecteurs de noms n'en
// prenaient que « prénom point » : le nom de famille partait en clair dans
// 102 cas sur 120, sans avertissement (mesure P2-771).
//
// Pourquoi exiger toute la forme (un « point » avant « arobase », un « point »
// et une extension après) : « arobase » ou « point » seuls sont des mots de la
// langue ; leur suite complète ne se rencontre que dans une adresse dictée.

/// Blancs d'une même ligne : une adresse ne traverse jamais une fin de ligne.
const String _blancsDictes = r'[ \t\u00A0\u202F]{1,4}';

/// Un morceau d'adresse. Toutes les répétitions sont bornées : le coût reste
/// linéaire sur une longue suite de « a point a point ».
const String _motDicte = r'[\p{L}\p{N}][\p{L}\p{M}\p{N}_-]{0,63}';

const String _pointDicte = '${_blancsDictes}point$_blancsDictes';

const String _finDeMotDicte = r'(?![\p{L}\p{M}\p{N}_-])';

/// L'extension courante la plus proche est préférée : dans « … point org point
/// elle rappelle », le second « point » est la ponctuation dictée, pas la suite
/// du domaine. À défaut, toute extension en lettres convient.
final RegExp _emailDicte = RegExp(
    '(?<![\\p{L}\\p{M}\\p{N}])$_motDicte(?:$_pointDicte$_motDicte){1,5}'
    '${_blancsDictes}arobase$_blancsDictes$_motDicte'
    '(?:(?:$_pointDicte$_motDicte){0,3}?$_pointDicte'
    '(?:fr|com|org|net|eu)$_finDeMotDicte'
    '|(?:$_pointDicte$_motDicte){0,3}$_pointDicte'
    '\\p{L}{2,24}$_finDeMotDicte)',
    caseSensitive: false,
    unicode: true);

/// Point du domaine perdu (P2-955) : « prénom point nom arobase domaine fr ».
/// Expression à part, jamais une branche de [_emailDicte] : dans deux adresses
/// qui se suivent, une branche de plus arrêtait la première à « fr » et la
/// seconde repartait en clair (sonde de #1483).
final RegExp _emailDomaineSansPoint = RegExp(
    '(?<![\\p{L}\\p{M}\\p{N}])$_motDicte(?:$_pointDicte$_motDicte){1,5}'
    '${_blancsDictes}arobase$_blancsDictes$_motDicte'
    '(?:$_pointDicte$_motDicte){0,3}?$_blancsDictes'
    '(?:fr|com|org|net|eu)$_finDeMotDicte',
    caseSensitive: false,
    unicode: true);

/// La virgule que la transcription pose entre les morceaux (P2-956).
const String _sepDicte = ',?$_blancsDictes';

const String _pointSouple = '${_sepDicte}point$_sepDicte';

/// Liaisons de la partie locale : « point », « tiret », « tiret du bas ».
const String _liaisonLocale = '$_sepDicte(?:point|tiret'
    '(?:${_blancsDictes}du${_blancsDictes}bas)?)$_sepDicte';

/// Les graphies du signe : « arobase », « arrobase », « a robase ».
const String _arobaseDictee =
    '$_sepDicte(?:arr?obase|a${_blancsDictes}robase)$_sepDicte';

/// Graphies de transcription (P2-956), dans une expression à part : élargir
/// [_emailDicte] pouvait déplacer le début ou la fin d'une adresse voisine et
/// la laisser en clair.
final RegExp _emailGraphies = RegExp(
    '(?<![\\p{L}\\p{M}\\p{N}])$_motDicte(?:$_liaisonLocale$_motDicte){1,5}'
    '$_arobaseDictee$_motDicte'
    '(?:(?:$_pointSouple$_motDicte){0,3}?$_pointSouple'
    '(?:fr|com|org|net|eu)$_finDeMotDicte'
    '|(?:$_pointSouple$_motDicte){0,3}$_pointSouple'
    '\\p{L}{2,24}$_finDeMotDicte)',
    caseSensitive: false,
    unicode: true);

/// Point perdu (P2-894) : « prénom nom@example org ». La transcription garde
/// l'arobase et perd la ponctuation ; `EmailDetector` exige un point avant
/// l'extension et « @example org » partait en clair.
///
/// Trois bornes contre les masquages à tort : la partie locale est collée à
/// l'arobase ; le domaine, collé lui aussi, n'a aucun point (sinon l'adresse
/// est entière et le mot suivant n'en fait pas partie) ; l'extension vient
/// d'une liste fermée. La partie locale seule est prise : le mot qui la
/// précède (le prénom) relève des détecteurs de noms.
const String _libellePointPerdu = r'[\p{L}\p{N}][\p{L}\p{M}\p{N}_-]{0,62}';

final RegExp _emailPointPerdu = RegExp(
    '(?<![\\p{L}\\p{M}\\p{N}._%+@-])'
    '[\\p{L}\\p{N}_%+-][\\p{L}\\p{M}\\p{N}._%+-]{0,63}'
    '@$_libellePointPerdu(?:$_blancsDictes$_libellePointPerdu)?'
    '$_blancsDictes(?:fr|com|org|net|eu)$_finDeMotDicte',
    caseSensitive: false,
    unicode: true);

/// Partie locale d'un seul mot (P2-954) : « zanmin arobase example point fr »,
/// ou prénom et nom collés par la transcription. Aucun « point » avant
/// l'arobase : l'adresse doit alors être complète derrière elle, avec une
/// extension de la liste fermée.
///
/// Le mot devant « arobase » n'est pas pris s'il sert à parler du signe
/// (« tapez arobase orange point fr », « la touche arobase ») : liste fermée.
final RegExp _emailDicteUnMot = RegExp(
    '(?<![\\p{L}\\p{M}\\p{N}_-])($_motDicte)'
    '${_blancsDictes}arobase$_blancsDictes$_motDicte'
    '(?:$_pointDicte$_motDicte){0,3}?$_pointDicte'
    '(?:fr|com|org|net|eu)$_finDeMotDicte',
    caseSensitive: false,
    unicode: true);

/// Mots-outils et mots qui parlent du signe lui-même.
const Set<String> _motsAutourDeLArobase = {
  'a', 'à', 'affiche', 'ajouté', 'ajouter', 'ajoutez', 'après', 'avant', //
  'avec', 'caractère', 'de', 'devant', 'dicte', 'du', 'écrire', 'écrit',
  'écrivez', 'en', 'est', 'et', 'l', 'la', 'le', 'manque', 'met', 'mettez',
  'mettre', 'mot', 'ou', 'oublié', 'par', 'puis', 'que', 'remplacer', 'saisir',
  'saisissez', 'sans', 'signe', 'sur', 'symbole', 'tape', 'tapez', 'taper',
  'touche', 'un', 'une',
};

/// Vrai quand le mot devant « arobase » n'est visiblement pas une adresse :
/// mot-outil, verbe conjugué ou nom commun des listes fermées du paquet. Un
/// patronyme homographe d'un de ces mots reste en clair, comme avant P2-954.
bool _prosePresDeLArobase(String mot) {
  final bas = mot.toLowerCase();
  return _motsAutourDeLArobase.contains(bas) ||
      estVerbeConjugue(bas) ||
      _motCourantDeCellule(bas);
}

/// E-mails dictés de [text], aux bornes des mots d'origine. Confiance 0,7,
/// celle des arobases déguisées d'`EmailDetector`.
List<DetectedEntity> _emailsDictes(String text) => [
      for (final m in [
        ..._emailDicte.allMatches(text),
        ..._emailDicteUnMot
            .allMatches(text)
            .where((m) => !_prosePresDeLArobase(m[1]!)),
        ..._emailDomaineSansPoint.allMatches(text),
        ..._emailGraphies.allMatches(text),
        ..._emailPointPerdu.allMatches(text),
      ])
        DetectedEntity(
          type: EntityType.email,
          start: m.start,
          end: m.end,
          value: m[0]!,
          confidence: 0.7,
          tier: DetectorTier.pattern,
        ),
    ];
