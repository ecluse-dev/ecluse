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

/// Partie locale d'un mot, ou déjà ponctuée par la transcription
/// (« marie.durand », « O’Brinaquin »).
const String _localePonctuee = "$_motDicte(?:[.'’]$_motDicte){0,4}";

/// La même, avec au moins un point ou une apostrophe.
const String _localeAvecSigne = "$_motDicte(?:[.'’]$_motDicte){1,4}";

/// Fin d'adresse : extension de la liste fermée.
const String _extensionDictee = '(?:fr|com|org|net|eu)$_finDeMotDicte';

/// Domaine dont le point de l'extension est écrit, dicté ou perdu.
const String _domaineTermine =
    '$_motDicte(?:(?:\\.|$_pointDicte)$_motDicte){0,3}?'
    '(?:\\.|$_pointDicte|$_blancsDictes)$_extensionDictee';

const String _debutPonctue = "(?<![\\p{L}\\p{M}\\p{N}._'’-])";

/// Ce qui précède une adresse qu'on donne : « écrivez à », « le mail »,
/// « c'est », un deux-points.
const String _apresAnnonce =
    '(?<=(?:(?<![\\p{L}\\p{M}])(?:à|mail|email|e-mail|mél|courriel|adresse|'
    'est|voici|donné|donne)|:)$_blancsDictes)';

/// Partie locale ponctuée (P2-970) : « marie.durand arobase example fr »,
/// « O’Brinaquin arobase example point fr ». Expression à part.
final RegExp _emailLocalePonctuee = RegExp(
    '$_debutPonctue($_localeAvecSigne)$_arobaseDictee$_domaineTermine',
    caseSensitive: false,
    unicode: true);

/// Point écrit dans le domaine (« zanmin arobase example.fr ») : la partie
/// locale d'un mot suffit, comme pour le point dicté.
final RegExp _emailDomaineEcrit = RegExp(
    '$_debutPonctue($_motDicte)$_arobaseDictee'
    '$_motDicte(?:\\.$_motDicte){0,3}?\\.$_extensionDictee',
    caseSensitive: false,
    unicode: true);

/// Tous les points perdus, partie locale d'un mot (« le mail zanmin arobase
/// example fr ») : sans annonce, « dictez arobase orange fr » serait pris.
final RegExp _emailSansAucunPoint = RegExp(
    '$_apresAnnonce$_debutPonctue($_motDicte)$_arobaseDictee'
    '$_motDicte$_blancsDictes$_extensionDictee',
    caseSensitive: false,
    unicode: true);

/// Point perdu dans la partie locale (P2-970) : « écrivez à zélvina durand
/// arobase example point fr ». Le mot qui précède n'est pris qu'entre une
/// annonce et la partie locale : sans cette borne, « le service » ou
/// « Secrétariat » devant une adresse étaient masqués une fois sur deux.
final RegExp _emailDeuxMots = RegExp(
    '$_apresAnnonce$_debutPonctue($_motDicte)$_blancsDictes($_localePonctuee)'
    '$_arobaseDictee$_domaineTermine',
    caseSensitive: false,
    unicode: true);

/// Vrai pour un prénom de la table des prénoms, qui attend des capitales sans
/// accents.
bool _estPrenomDicte(String mot) {
  const avec = 'ÀÂÄÉÈÊËÎÏÔÖÙÛÜŸÇ';
  const sans = 'AAAEEEEIIOOUUUYC';
  return Ecluse._lecteurDePaires.estPrenom([
    for (final c in mot.toUpperCase().split(''))
      avec.contains(c) ? sans[avec.indexOf(c)] : c,
  ].join());
}

/// Sans annonce, les deux mots sont pris quand le premier est un prénom connu
/// (« marie durand arobase example fr »).
final RegExp _emailPrenomEtNom = RegExp(
    '$_debutPonctue($_motDicte)$_blancsDictes($_localePonctuee)'
    '$_arobaseDictee$_domaineTermine',
    caseSensitive: false,
    unicode: true);

/// Mots qui annoncent une adresse sans en faire partie.
const Set<String> _motsQuiAnnoncent = {
  'mail', 'mails', 'email', 'mél', 'mel', 'courriel', 'courriels', 'adresse', //
  'adresses', 'contact', 'contacts', 'identifiant', 'compte', 'destinataire',
  'expéditeur', 'copie', 'envoi', 'boîte', 'messagerie', 'voici', 'voilà',
  'merci', 'bonjour', 'bonsoir', 'chez', 'au', 'aux', 'vers', 'pour', 'son',
  'sa', 'ses', 'mon', 'ma', 'mes', 'ton', 'ta', 'tes', 'notre', 'votre',
  'leur', 'ce', 'cette', 'pro', 'perso', 'personnel', 'professionnel',
  'nouveau', 'nouvelle', 'suivant', 'suivante', 'donc', 'alors', 'aussi',
  'soit', 'là', 'ci', 'ancien', 'ancienne', 'actuel', 'actuelle', 'principal',
  'secondaire', 'direct', 'directe', 'toujours', 'bien', 'comme', 'sous',
  'dans', 'ne', 'pas', 'non', 'oui', 'si', 'il', 'elle', 'on', 'je', 'tu',
  'nous', 'vous', 'ils', 'elles', 'y', 'qui', 'dont', 'où', 'quand', 'les',
  'des', 'ces', 'tout', 'toute', 'seul', 'seule', 'même', 'autre',
};

/// Vrai quand [mot], devant la partie locale, n'est visiblement pas un prénom.
/// Un prénom de la table échappe aux listes de prose : « marie » et « pierre »
/// sont aussi des mots de la langue.
bool _motQuiAnnonce(String mot) {
  final bas = mot.toLowerCase();
  if (_motsQuiAnnoncent.contains(bas) ||
      _motsAutourDeLArobase.contains(bas) ||
      NameDetector.estTitreProfessionnel(mot) ||
      NameDetector.estCiviliteDeGenre(mot)) {
    return true;
  }
  return !_estPrenomDicte(mot) && _prosePresDeLArobase(mot);
}

/// Vrai quand la partie locale est de la prose, élision comprise (« c’est
/// arobase », « l’adresse arobase »).
bool _localeDeProse(String locale) {
  final elision = RegExp(r"^(?:[cdjlmnst]|qu)['’]", caseSensitive: false)
      .firstMatch(locale);
  return _prosePresDeLArobase(
      elision == null ? locale : locale.substring(elision.end));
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
        for (final forme in [
          _emailLocalePonctuee,
          _emailDomaineEcrit,
          _emailSansAucunPoint,
        ])
          ...forme.allMatches(text).where((m) => !_localeDeProse(m[1]!)),
        ..._emailDeuxMots
            .allMatches(text)
            .where((m) => !_motQuiAnnonce(m[1]!) && !_localeDeProse(m[2]!)),
        ..._emailPrenomEtNom.allMatches(text).where((m) =>
            _estPrenomDicte(m[1]!) &&
            !_motQuiAnnonce(m[1]!) &&
            !_localeDeProse(m[2]!)),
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
