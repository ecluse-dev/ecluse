import 'dart:math' as math;

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_reid/ecluse_reid.dart' show ReferenceDate;

import 'adresse_detector.dart';
import 'etablissement_detector.dart';
import 'mots_neutres.dart' show estMotNeutre;
import 'name_detector.dart';
import 'nom_minuscules_detector.dart';
import 'tableau_csv.dart';

/// Détecteur heuristique de dates de naissance — **v0 de démonstration**.
///
/// Une date seule (`12/03/1985`) n'indique pas qu'il s'agit d'une naissance :
/// ce détecteur exige un contexte explicite (« né(e) le », « date de
/// naissance », « DDN ») immédiatement avant la date pour limiter les faux
/// positifs. Confiance modérée (0.7) : le contexte est un indice textuel,
/// pas une validation structurelle.
///
/// Libellés anglais ou techniques (P2-1017) : « date_of_birth », « DOB »,
/// « birth » ou « birthday » comme clé, précédés ou non d'un préfixe à tiret
/// bas (« patient_birth »).
///
/// Formats couverts : `JJ/MM/AAAA`, `JJ-MM-AAAA`, `JJ.MM.AAAA` (année sur 2 ou
/// 4 chiffres, blancs facultatifs autour des séparateurs : `12 / 03 / 1950`),
/// blancs seuls (`12 03 1950` ou `12 03 50`, contexte obligatoire),
/// `12/mars/1950`, `12 du 03 1950`, `AAAAMMJJ` collée (P2-1843), `JJMMAA` collé derrière
/// « DDN » ou « né(e) le » seulement, ISO `AAAA-MM-JJ`, et la
/// forme textuelle française
/// `12 mars 1985` (dont l'ordinal `1er mars 1985`). La date peut suivre son
/// étiquette après un `|` ou un `;`, ou sur la ligne suivante, ou derrière une
/// clé de données (`"date_naissance": "…"`, `<naissance>…</naissance>`, `ddn=…`).
final class DateNaissanceDetector implements EntityDetector {
  const DateNaissanceDetector({this.reference});

  /// Date de référence injectée par l'appelant (P2-474), jamais l'horloge.
  ///
  /// Elle active une règle de plus : une date complète suivie ou précédée,
  /// dans la même phrase et à au plus [_distanceAge] caractères, d'un âge en
  /// années **cohérent** avec elle (écart d'au plus un an avec l'âge calculé à
  /// cette date) est une date de naissance (« Le 14/03/1958, 68 ans »), sans
  /// mot de naissance. Sans référence, la règle est inactive : un âge ne peut
  /// être comparé à une date qu'à un instant donné, et lire l'horloge rendrait
  /// le masquage irreproductible (décision « P2-07 » n° 3).
  ///
  /// Une durée comptée depuis une date est toujours cohérente avec elle
  /// (« Mise en service le 12/03/2016, garantie 10 ans ») : la cohérence ne la
  /// filtre pas. La règle exige donc que la date et l'âge se rapportent à
  /// **une** personne désignée (reprise 2, deux sondes de #832) : un empan du
  /// détecteur de noms, ou une civilité au singulier suivie d'un mot, accolé
  /// à la date. Un nom commun (« les résidents », « le patient ») ou deux
  /// mots capitalisés (« Projet Associatif ») n'en sont pas une : la règle ne
  /// devine jamais un nom. Sans personne désignée, la date reste en clair.
  final ReferenceDate? reference;

  /// Distance maximale entre la date et l'âge (fiche P2-474).
  static const int _distanceAge = 40;

  /// Date complète à année sur 4 chiffres, sans contexte (P2-474). L'année
  /// sur deux chiffres est exclue : son siècle est ambigu, la cohérence avec
  /// l'âge ne peut pas être vérifiée sans deviner.
  static final RegExp _dateComplete = RegExp(
    '(?<![\\d/.\\-])(?:'
    '(\\d{1,2})$_b*([/\\-.])$_b*(\\d{1,2})$_b*\\2$_b*(\\d{4})'
    '|(\\d{4})-(\\d{2})-(\\d{2})'
    '|(\\d{1,2})(?:er|ᵉʳ)?$_b+(${_moisFrancais.join('|')})$_b+(\\d{4})'
    ')(?![\\d/\\-]|\\.\\d)',
    caseSensitive: false,
  );

  /// Mois français en toutes lettres, dans l'ordre (index + 1 = numéro).
  static const _moisFrancais = [
    'janvier', 'f[ée]vrier', 'mars', 'avril', 'mai', 'juin', 'juillet',
    'ao[ûu]t', 'septembre', 'octobre', 'novembre', 'd[ée]cembre', //
  ];

  static final List<RegExp> _moisLus = [
    for (final m in _moisFrancais) RegExp('^$m\$', caseSensitive: false),
  ];

  /// Âge en années : « 68 ans », « 1 an », nombre isolé.
  static final RegExp _age = RegExp(
    '(?<![\\wÀ-ÿ.,/\\-])(\\d{1,3})$_b*ans?(?![\\wÀ-ÿ])',
    caseSensitive: false,
  );

  /// Mot qui fait d'un « N ans » une durée et non un âge (« depuis 3 ans »,
  /// « il y a 2 ans », « pour 3 ans »), juste avant le nombre.
  static final RegExp _avantDuree = RegExp(
    '(?<![\\wÀ-ÿ])(?:depuis|il$_b+y$_b+a|pendant|durant|dans|sous|pour|'
    'apr[èe]s|avant|en|sur|à|de|d[\'’]|voil[àa]|environ|plus$_b+de|'
    'moins$_b+de|tous$_b+les|chaque|(?:dur[ée]e|anciennet[ée]|d[ée]lai)$_b*:)$_b*\$',
    caseSensitive: false,
  );

  /// Tournure qui ne peut introduire qu'un âge : « âgé(e) de », « âge : ».
  /// Avec une personne désignée dans la phrase, elle l'emporte sur « le » ou
  /// « du » devant la date (« Mme X, entrée le D, âgée de 67 ans »).
  static final RegExp _avantAgeExplicite = RegExp(
    '(?<![\\wÀ-ÿ])(?:[aâ]g[ée]e?$_b+de|[aâ]ge$_b*:)$_b*\$',
    caseSensitive: false,
  );

  /// Civilité au singulier suivie d'un mot qui n'est ni un article ni « et »
  /// (« Mme zorglub ») : « Madame la directrice » ne désigne pas un nom.
  static final RegExp _civilite = RegExp(
    '(?<![\\wÀ-ÿ])(?:(?:M|Dr|Pr)\\.|Mme|Mlle|Mr|Madame|Monsieur|Mademoiselle|'
    'Docteur)$_b+(?!(?:le|la|les|un|une|de|du|des|et)(?![\\wÀ-ÿ])|l[\'’])'
    '[A-Za-zÀ-ÖØ-öø-ÿ][\\wÀ-ÿ\'’\\-]+',
    caseSensitive: false,
  );

  /// Civilité en tête d'un empan du détecteur de noms.
  static final RegExp _civiliteEnTete = RegExp(
    '^(?:(?:M|Dr|Pr)\\.|(?:Mme|Mlle|Mr|Madame|Monsieur|Mademoiselle|Docteur)'
    '(?![\\wÀ-ÿ]))',
    caseSensitive: false,
  );

  /// Pluriel ou groupe : en tête d'un empan (« Mmes X et Y »), ou juste avant
  /// lui (« M. et Mme X »).
  static final RegExp _groupeEnTete = RegExp(
    '^(?:MM\\.|Mmes|Mlles|Messieurs|Mesdames|Mesdemoiselles)(?![\\wÀ-ÿ])|'
    '$_b(?:et|&)$_b',
    caseSensitive: false,
  );
  static final RegExp _groupeAvant = RegExp(
    '(?:[^,\\s]$_b+(?:et|&)|(?<![\\wÀ-ÿ])(?:MM\\.|Mmes|Mlles|Messieurs|'
    'Mesdames|Mesdemoiselles))$_b+\$',
    caseSensitive: false,
  );

  /// Mot collé devant un nom sans civilité : « rue Jean Moulin », « Projet
  /// Marie Quenelle » ne désignent pas une personne ; « la résidente Marie
  /// Quenelle » si.
  static final RegExp _motAvant = RegExp('[\\wÀ-ÿ\'’]$_b*\$');
  static final RegExp _roleAvant = RegExp(
    '(?<![\\wÀ-ÿ])(?:patiente?|r[ée]sidente?|usag(?:er|[èe]re)|'
    'b[ée]n[ée]ficiaire|madame|monsieur)$_b+\$',
    caseSensitive: false,
  );

  /// Institution ou lieu en tête d'un empan du détecteur de noms (« École
  /// Jules Ferry », « Saint Claude ») : le nom propre n'y désigne pas une
  /// personne. Liste fermée, en plus des empans du détecteur
  /// d'établissements.
  static final RegExp _institutionEnTete = RegExp(
    '^(?:[ée]coles?|coll[èe]ge|lyc[ée]e|universit[ée]|institut|centre|maison|'
    'foyer|r[ée]sidence|clinique|h[ôo]pital|fondation|association|soci[ée]t[ée]|'
    'entreprise|atelier|service|p[ôo]le|unit[ée]|pavillon|b[âa]timent|salle|'
    'espace|jardin|parc|stade|gymnase|cr[èe]che|mairie|commune|rue|avenue|'
    'boulevard|place|square|impasse|all[ée]e|chemin|quai|pont|mont|saint|'
    'sainte|st|ste|ch[âa]teau)(?![\\wÀ-ÿ])',
    caseSensitive: false,
  );

  /// Séparateurs permis entre une personne, une date et un âge accolés :
  /// blancs, ponctuation, parenthèses, cellules. Le `;` n'en est pas un.
  static const String _sepAccole = '[ \\t\\u00A0\\u202F,:|()\\[\\]\\-–—]*';

  static final RegExp _seulementSeparateurs = RegExp('^$_sepAccole\$');

  /// Idem, devant un âge : « (D) a 68 ans », « D, âgée de 68 ans ».
  static final RegExp _versAge = RegExp(
    '^$_sepAccole(?:(?:(?:il|elle)$_b+)?a|soit|(?:est$_b+)?[aâ]g[ée]e?$_b+de|'
    '[aâ]ge$_b*:)?$_sepAccole\$',
    caseSensitive: false,
  );

  /// Étiquette de durée, de contrat ou d'âge d'une chose (reprise 1) : avant
  /// l'âge, elle fait du « N ans » une durée (« Ancienneté 10 ans »,
  /// « Bail signé le …, renouvelé, 10 ans », « Âge du dossier 10 ans »).
  static final RegExp _etiquetteDuree = RegExp(
    '(?<![\\wÀ-ÿ])(?:anciennet[ée]|dur[ée]e|validit[ée]|garantie|terme|'
    'p[ée]riode|d[ée]lai|engagement|renouvel[\\wÀ-ÿ]*|anniversaire|noces|'
    'bail|contrat|cdd|cdi|mandat|convention|agr[ée]ment|abonnement|'
    'pr[ée]avis|amortissement|[aâ]ge$_b+(?:du|des|de$_b+la|de$_b+l)|'
    'franchi[\\wÀ-ÿ]*|mari[ée]e?s|mariage|cr[ée][ée]e?s?|cr[ée]ation|'
    'inaugur[\\wÀ-ÿ]*|ouverture|fond[ée]e?s?|fondation|mise$_b+en$_b+service|'
    'acquis[\\wÀ-ÿ]*|construit[\\wÀ-ÿ]*|pose)(?![\\wÀ-ÿ])',
    caseSensitive: false,
  );

  /// Verbe de cumul ou mot de suivi devant l'âge : « totalise 26 ans »,
  /// « cumule 3 ans », « suivi 3 ans » (reprise 1).
  static final RegExp _avantCumul = RegExp(
    '(?<![\\wÀ-ÿ])(?:(?:totalis|cumul|compt|comptabilis|affich)'
    '(?:e|es|ent|ait|aient|ant)|suivie?s?|recul|prise$_b+en$_b+charge)$_b*\$',
    caseSensitive: false,
  );

  /// Distance, avant le premier des deux (date ou âge), où une étiquette de
  /// durée est cherchée (« Mise en service le 12/03/2016 »).
  static const int _distanceEtiquette = 30;

  /// Portée maximale de la phrase autour de la date et de l'âge, de chaque
  /// côté, pour chercher une personne : borne le coût.
  static const int _porteePhrase = 120;

  /// Suite qui fait d'un « N ans » une durée (« 2 ans plus tard »).
  static final RegExp _apresDuree = RegExp(
    '^$_b*(?:plus$_b+(?:tard|t[ôo]t)|apr[èe]s|auparavant|avant|de$_b|d[\'’])',
    caseSensitive: false,
  );

  /// Fin de phrase ou de ligne. Un `;` en est une (reprise 2 : « Mme X ;
  /// D ; programme 14 ans »), comme les points de suspension (U+2026) ; un
  /// `.` collé au mot suivant ou celui d'une civilité abrégée, non.
  static final RegExp _finDePhrase = RegExp(
    '[\\n\\r;\\u2026]|(?<!(?<![\\wÀ-ÿ])(?:M|MM|Dr|Pr|Me))[.!?](?=\\s)',
  );

  @override
  EntityType get type => EntityType.dateNaissance;

  static const _months = [
    'janvier', 'février', 'fevrier', 'mars', 'avril', 'mai', 'juin',
    'juillet', 'août', 'aout', 'septembre', 'octobre', 'novembre',
    'décembre', 'decembre', //
    // Abréviations françaises (P2-83) ; le point est facultatif plus bas.
    'janv', 'févr', 'fevr', 'fév', 'fev', 'avr', 'juil', 'déc', //
    // Mois anglais (« DOB: 12 March 1950 »), contexte de naissance obligatoire.
    'january', 'february', 'march', 'april', 'may', 'june', 'july', 'august',
    'september', 'october', 'november', 'december', 'jan', 'feb', 'mar', 'apr',
    'jun', 'jul', 'aug', 'sept', 'sep', 'oct', 'nov', 'dec', //
  ];

  // `[ \t]` plutôt que `\s` partout : une date de naissance (ou son
  // contexte déclencheur « né(e) le ») ne traverse jamais un saut de
  // ligne dans un document réel — `\s` matcherait aussi le saut de ligne,
  // au risque de fusionner deux lignes sans rapport en une fausse date.
  // Les espaces insécables (U+00A0, U+202F) comptent comme des espaces :
  // fréquents dans les exports de traitement de texte.
  static const String _b = '[ \\t\\u00A0\\u202F]';

  /// Blanc interne d'une date en lettres (P2-673) : des blancs, ou **une seule**
  /// fin de ligne entre eux (« 17 avril⏎1973 », texte extrait d'un PDF ou
  /// recoupé à largeur fixe). Une ligne vide l'interrompt.
  static const String _bl = '(?:$_b+|$_b*\\r?\\n$_b*)';

  /// Séparateur de mots d'une clé de données (P2-52) : blanc, `_` ou `-`
  /// (`date_naissance`, `date-naissance`, `date naissance`).
  static const String _s = '[ _\\-\\t\\u00A0\\u202F]';

  /// Lieu de naissance facultatif entre « né(e) » et « le » (« né à Paris
  /// le … ») : 1 à 3 mots, pour ne pas ouvrir la porte à une phrase entière.
  static const String _lieu =
      "(?:$_b+(?:à|au|aux|en)$_b+[\\wÀ-ÿ'’-]+(?:$_b+[\\wÀ-ÿ'’-]+){0,2}"
      '(?:$_b*\\([^)\\n]{1,20}\\))?)?';

  /// Nombre de 0 à 99 en toutes lettres (P2-532) : « soixante-treize »,
  /// « quatre-vingt-dix-neuf », « vingt et un », trait d'union ou blanc.
  ///
  /// Pourquoi : un âge écrit en lettres faisait perdre sa prise à la règle
  /// « Âgée de N ans (D) » (P2-526 : 27/27 dates en clair, contre 0/24 avec
  /// l'âge en chiffres). La forme reste ancrée sur « âgé(e) de » ou « âge : »
  /// de [_contexte] : un nombre en lettres seul (« garantie dix ans ») n'ouvre
  /// rien. Les formes régionales (« septante », « nonante ») et les nombres
  /// de 100 et plus ne sont pas lus.
  static const String _tiretNombre = '(?:-|$_b)';
  static const String _unitesLettres = 'un|une|deux|trois|quatre|cinq|six|'
      'sept|huit|neuf';
  static const String _adolescents = 'onze|douze|treize|quatorze|quinze|seize';
  static const String _dixLettres = 'dix(?:$_tiretNombre(?:sept|huit|neuf))?';
  static const String _ageLettres = '(?:z[ée]ro'
      '|quatre${_tiretNombre}vingts?(?:$_tiretNombre'
      '(?:$_unitesLettres|$_adolescents|$_dixLettres))?'
      '|soixante(?:$_tiretNombre(?:et$_tiretNombre)?(?:un|onze)'
      '|$_tiretNombre(?:$_unitesLettres|$_adolescents|$_dixLettres))?'
      '|(?:vingt|trente|quarante|cinquante)'
      '(?:$_tiretNombre(?:et$_tiretNombre)?un|$_tiretNombre(?:$_unitesLettres))?'
      '|$_dixLettres|$_adolescents|$_unitesLettres)';

  /// Jour du mois écrit en toutes lettres (P2-1756) : « premier », « douze »,
  /// « vingt-huit », « trente et un ».
  static const String _jourLettres = '(?:premier|1er'
      '|vingt(?:$_tiretNombre(?:et$_tiretNombre)?(?:$_unitesLettres))?'
      '|trente(?:$_tiretNombre(?:et$_tiretNombre)?un)?'
      '|$_dixLettres|$_adolescents|$_unitesLettres)';

  /// Année d'une date dont le jour est en lettres : en chiffres, ou « mille
  /// neuf cent … » et « deux mille … ».
  static const String _anneeLettres = '(?:\\d{4}(?!\\d)|\\d{2}(?!\\d)'
      '|(?:mille${_tiretAnnee}neuf${_tiretAnnee}cents?'
      '|deux${_tiretAnnee}mille)'
      '(?:$_tiretAnnee(?:et$_tiretAnnee)?$_finAnnee)?(?![\\wÀ-ÿ]))';

  /// Séparateur des mots d'une année en lettres : il admet **une** fin de
  /// ligne (P2-1793), sinon la fin de l'année restait lisible après le jeton.
  static const String _tiretAnnee = '(?:-(?:\\r?\\n)?|$_bl)';

  /// Début d'une année en lettres, avant les dizaines et les unités.
  static final RegExp _teteAnnee = RegExp(
    '(?:mille${_tiretAnnee}neuf${_tiretAnnee}cents?|deux${_tiretAnnee}mille)',
    caseSensitive: false,
  );

  /// Mot-nombre à majuscule en tête de ligne : « Deux chutes signalées » ouvre
  /// une phrase, ce n'est pas la fin de l'année écrite au-dessus. Sensible à
  /// la casse : une suite en minuscules ou tout en capitales reste lue.
  static final RegExp _lignePhraseNombre = RegExp(
    '\\r?\\n$_b*(?:Et|Une?|Deux|Trois|Quatre|Cinq|Six|Sept|Huit|Neuf|Dix|Onze'
    '|Douze|Treize|Quatorze|Quinze|Seize|Vingt|Trente|Quarante|Cinquante'
    '|Soixante|Septante|Octante|Huitante|Nonante|Zéro)(?![a-zA-ZÀ-ÿ])',
  );

  /// [date] sans la ligne suivante que l'année en lettres aurait prise.
  static String _sansLigneSuivante(String date) {
    if (!date.contains('\n')) return date;
    final tete = _teteAnnee.firstMatch(date);
    if (tete == null) return date;
    final suite = _lignePhraseNombre.allMatches(date, tete.end).firstOrNull;
    return suite == null ? date : date.substring(0, suite.start);
  }

  /// De 1 à 99 à la fin d'une année (P2-1793) : comme [_ageLettres], plus
  /// « septante », « octante », « huitante », « nonante » et « soixante et
  /// douze ». Une forme non lue laissait la date masquée à moitié.
  static const String _finAnnee =
      '(?:z[ée]ro|quatre${_tiretAnnee}vingts?(?:$_tiretAnnee(?:et$_tiretAnnee)?'
      '(?:$_unitesLettres|$_adolescents|$_dixAnnee))?'
      '|soixante(?:$_tiretAnnee(?:et$_tiretAnnee)?'
      '(?:$_dixAnnee|$_adolescents|$_unitesLettres))?'
      '|(?:vingt|trente|quarante|cinquante|septante|octante|huitante|nonante)'
      '(?:$_tiretAnnee(?:et$_tiretAnnee)?un|$_tiretAnnee(?:$_unitesLettres))?'
      '|$_dixAnnee|$_adolescents|$_unitesLettres)';
  static const String _dixAnnee = 'dix(?:$_tiretAnnee(?:sept|huit|neuf))?';

  /// Mois en chiffres romains, I à XII (P2-1756).
  static const String _moisRomain = '(?:XII|XI|X|IX|VIII|VII|VI|IV|V|III|II|I)';

  /// « date de naissance **est** [le | du | fixée au] » (P2-917) : écrit en
  /// phrase, le libellé laissait la date en clair. Le verbe est obligatoire :
  /// un « le » seul après une fin de ligne ouvrirait « date de naissance⏎Le
  /// 12/03, visite ».
  static const String _estLe = '${_bl}est(?:$_bl(?:le|du|fix[ée]e${_bl}au))?';

  /// P2-1017 : de qui est la date (« date de naissance **de l’employé** : »,
  /// « **du propriétaire** : »), trois mots au plus. Le deux-points ou le signe
  /// égal qui suit est obligatoire : sans lui, « date de naissance du résident
  /// mise à jour le … » ouvrirait la détection sur une date de suivi.
  static const String _deQui = "$_b+(?:de$_b+l['’]|de$_b+la$_b+|du$_b+|des$_b+|"
      'de$_b+|of$_b+(?:the$_b+)?)'
      // Le point d’une civilité ne coupe pas (« de M. X : »).
      '(?:(?:M|Mr|Dr|Pr)\\.$_b*)?'
      '[\\wÀ-ÿ\'’-]+(?:$_b+[\\wÀ-ÿ\'’-]+){0,2}(?=$_b*[:=])';

  /// Contexte déclencheur : « né(e) [à lieu] le [:] », « date de naissance
  /// [:] », « naissance : » (deux-points obligatoire, sinon « la naissance
  /// du projet »), « DDN [:] », « DOB [:] ».
  static final String _contexte =
      // Le tiret bas n'interdit plus le départ : « patient_date_of_birth ».
      '(?<![A-Za-z0-9À-ÿ])(?:né(?:e)?(?:\\(e\\))?s?$_lieu(?:${_bl}le)?(?:$_b*:)?'
      '|n\\.$_b+le$_b*:?'
      // Avant le libellé nu, qui s'arrêterait devant « de l'employé ».
      '|(?:date$_s*(?:de$_s+)?naissance|date$_s*of$_s*birth|DDN|DOB)$_deQui'
      '|date$_s*(?:de$_s+)?nais(?:s(?:ance)?)?(?:\\.|$_estLe)?$_b*:?'
      // « âge : 87 ans (12/09/1938) » : un âge puis une date entre parenthèses.
      '|[aâ]g[ée]e?(?:$_b+de|$_b*:)?$_b*(?:\\d{1,3}|$_ageLettres)$_b*ans$_b*(?=\\()'
      '|D\\.?N\\.?$_b*:?'
      '|naissance(?=["\']?$_b*[:=>])'
      // « Naiss. 12/03/1950 », « Naiss : … », « Naissance le/du … » (P2-83).
      '|naiss(?:\\.$_b*:?|(?=$_b*:))'
      '|naissance$_b+(?:le|du)$_b*:?'
      '|D\\.?D\\.?N\\.?$_b*:?'
      '|DOB$_b*:?'
      '|date$_s*of$_s*birth$_b*:?'
      '|birth$_s*date$_b*:?'
      '|born$_b+on$_b*:?'
      // « birth », « birthday » seulement comme clé (« "birth": », « <birth> »),
      // jamais dans une phrase ni dans une balise fermante (P2-1017).
      '|birth(?:day)?(?<!</[\\w.:\\-]{0,40}birth(?:day)?)(?=["\']?$_b*[:=>]))';

  /// Séparation entre le contexte et la date (P2-39) : des blancs, un `|` ou un
  /// `;` (tableau, CSV), ou **un seul** saut de ligne (étiquette seule sur sa
  /// ligne, valeur sur la suivante). Une ligne vide ou une ligne étrangère
  /// entre les deux interrompt la détection.
  static const String _sepContexte =
      '(?:[ \\t\\u00A0\\u202F"\'>=:\\u001F(]+|$_b*[|;]$_b*|$_b*\\r?\\n$_b*)';

  static const String _jours =
      '(?:lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche)$_b+';

  /// Mois et année (« janvier 1933 », « 01/1933 », P2-1853) : ils resserrent
  /// nettement. L'année seule reste lisible, elle sert au soin.
  ///
  /// Jamais derrière un jour : sinon le lieu facultatif de « né à Dole le 12
  /// mars 1933 » avale « le 12 », et le jour reste en clair.
  ///
  /// La forme est essayée avant le regard en arrière, et celui-ci n'a qu'une
  /// façon de lire les blancs : sinon une longue suite de blancs est relue à
  /// chaque position (quatre minutes pour 20 000 blancs).
  static final String _moisEtAnnee = '(?=$_formeMoisEtAnnee)'
      '(?<!(?:\\d(?:er|ᵉʳ)?|(?<![\\wÀ-ÿ])$_jourLettres)'
      '$_b*(?:[\\/\\-]$_b*)?(?:\\r?\\n$_b*)?)$_formeMoisEtAnnee';

  static final String _formeMoisEtAnnee =
      '(?:(?:${_months.join('|')})\\.?$_bl(?:19|20)\\d{2}(?!\\d)'
      '|(?:0?[1-9]|1[0-2])/(?:19|20)\\d{2}(?![\\d/\\-]))';

  /// « née en janvier 1933 ». « né en » n'ouvre que le mois et l'année : il se
  /// dit aussi d'une chose (« le projet est né en vingt et un mai »).
  static final RegExp _neEn = RegExp(
    '(?<![A-Za-z0-9À-ÿ])né(?:e)?(?:\\(e\\))?$_lieu${_bl}en$_bl($_moisEtAnnee)',
    caseSensitive: false,
  );

  /// Les formes de date reconnues (sans contexte), mois et année compris.
  static final String _formesDeDate = '$_formesCompletes|$_moisEtAnnee';

  /// Les dates à jour, mois et année.
  static final String _formesCompletes =
      '\\d{1,2}$_b*[\\/\\-.]$_b*\\d{1,2}$_b*[\\/\\-.]$_b*(?:\\d{4}|\\d{2}(?!\\d))'
      '|\\d{1,2}$_b+\\d{1,2}$_b+\\d{4}(?!\\d)'
      // « 13 01 33 » (P2-1843) : sans séparateur écrit, le jour et le mois
      // doivent être plausibles, et « ch » sans numéro derrière est une
      // quantité ou une référence, pas la suite d'une date.
      '|(?:0?[1-9]|[12]\\d|3[01])$_b+(?:0?[1-9]|1[0-2])$_b+\\d{2}(?!\\d)'
      '(?!$_b*ch(?![\\wÀ-ÿ])(?!$_b*\\.?$_b*(?:n°$_b*)?\\d))'
      // « 13/janv/1933 », « 13 du 01 1933 » (P2-1843).
      '|\\d{1,2}(?:er|ᵉʳ)?$_b*/$_b*(?:${_months.join('|')})\\.?$_b*/$_b*'
      '(?:\\d{4}(?!\\d)|\\d{2}(?!\\d))'
      '|\\d{1,2}(?:er|ᵉʳ)?$_bl'
      'du$_bl(?:0?[1-9]|1[0-2])$_bl'
      '(?:\\d{4}(?!\\d)|\\d{2}(?!\\d))'
      '|\\d{4}-\\d{2}-\\d{2}'
      // AAAAMMJJ collée (P2-1843), exports de logiciels.
      '|(?:19|20)\\d{2}(?:0[1-9]|1[0-2])(?:0[1-9]|[12]\\d|3[01])(?!\\d)'
      // Date compacte JJMMAAAA (exports de logiciels), bornes de jour et de mois.
      '|(?:0[1-9]|[12]\\d|3[01])(?:0[1-9]|1[0-2])(?:19|20)\\d{2}(?!\\d)'
      '|\\d{1,2}(?:er|ᵉʳ)?$_bl(?:${_months.join('|')})\\.?$_bl(?:\\d{4}|\\d{2}(?!\\d))'
      // « 12-mars-1950 » (P2-1575), exports de logiciels : un tiret des deux
      // côtés du mois, et comme le reste seulement derrière un contexte.
      '|\\d{1,2}(?:er|ᵉʳ)?$_tiret(?:${_months.join('|')})\\.?$_tiret'
      '(?:\\d{4}(?!\\d)|\\d{2}(?!\\d))'
      // « douze mars mille neuf cent cinquante » (P2-1756).
      // « 12.III.1950 », « 3 XII 1929 » (P2-1756).
      '|\\d{1,2}$_b*[\\/\\-.]$_b*$_moisRomain$_b*[\\/\\-.]$_b*'
      '(?:\\d{4}(?!\\d)|\\d{2}(?!\\d))'
      '|\\d{1,2}(?:er|ᵉʳ)?$_b+$_moisRomain$_b+\\d{4}(?!\\d)'
      // Le jour n'est pas la fin d'un nombre plus long : « né en vingt et un
      // mai » lit « vingt et » comme un lieu, et le projet « né en … » avec lui.
      '|(?=$_jourLettres)(?<![\\wÀ-ÿ])(?<!(?:vingt|trente|dix)(?:$_b+et)?$_b+)$_jourLettres$_bl(?:${_months.join('|')})\\.?$_bl'
      '$_anneeLettres';

  /// Trait d'union, ou sa forme insécable et typographique.
  static const String _tiret = '[\\-\u2010\u2011]';

  static final RegExp _pattern = RegExp(
    '$_contexte$_sepContexte(?:$_jours)?($_formesCompletes)',
    caseSensitive: false,
  );

  /// Mois et année derrière un contexte, à part de [_pattern] : réunis, le
  /// lieu facultatif de « née à Dole 12031933 en mars 2024 » avalait la date
  /// complète et « mars 2024 » la remplaçait.
  static final RegExp _patternMoisEtAnnee = RegExp(
    '$_contexte$_sepContexte(?:$_jours)?($_moisEtAnnee)',
    caseSensitive: false,
  );

  /// « nés le », « nées le », « né(e)s le » et la case de formulaire
  /// « né(e) le » (P2-1833) : eux seuls annoncent une seconde date de
  /// naissance. « né le » et « née le » désignent une personne.
  static final RegExp _neAuPluriel = RegExp(
    '^(?:née?s|né\\(e\\)s?)(?![\\wÀ-ÿ])',
    caseSensitive: false,
  );

  /// « … et le 22/10/2018 », essayée seulement au bout d'une date lue derrière
  /// [_neAuPluriel] : « réunis le … et le … » n'est pas touché.
  static final RegExp _secondeDate = RegExp(
    '${_bl}et${_bl}le$_bl(?:$_jours)?($_formesDeDate)',
    caseSensitive: false,
  );

  /// Six chiffres collés JJMMAA (« DDN 280872 », « né(e) le 191082 »,
  /// P2-1665). Sans siècle ni séparateur, c'est aussi la forme d'un numéro de
  /// lot ou d'une référence : seuls ces deux libellés l'ouvrent, et le jour
  /// et le mois doivent être plausibles.
  static final RegExp _sixChiffres = RegExp(
    '(?<![A-Za-z0-9À-ÿ])(?:né(?:e)?(?:\\(e\\))?s?$_lieu${_bl}le|n\\.$_b+le'
    '|DDN|D\\.D\\.N\\.?)'
    '$_sepContexte(?:$_jours)?'
    '((?:0[1-9]|[12]\\d|3[01])(?:0[1-9]|1[0-2])\\d{2})(?!\\d)',
    caseSensitive: false,
  );

  /// « Naissance;12/03/1951 » (P2-1794), formulaire à deux colonnes lu en
  /// texte ou rendu par un tableur : « Naissance » est la case entière, la date
  /// la suivante. En tête de case seulement : « depuis la naissance ;
  /// 12/03/2024 » ne date personne.
  /// Le mot d'abord, la tête de case ensuite (regard en arrière) : dans
  /// l'autre ordre, chaque tabulation d'une longue suite repartait, et le coût
  /// devenait quadratique.
  static final RegExp celluleNaissance = RegExp(
    '(naissance)'
    '(?<=(?:^|[\\r\\n;|\\t,])[ \\t\\u00A0\\u202F]*["\']?naissance)'
    // `(?!$_b)` : la date n'est essayée qu'au bout des blancs, jamais à chaque
    // retour arrière (un regard en arrière des dates en lettres les relit).
    '["\']?[ \\u00A0\\u202F]*[;:|,\\t]$_b*(?!$_b)["\']?(?:$_jours)?(?!$_b)'
    '($_formesDeDate)',
    caseSensitive: false,
  );

  /// Cellule entière qui est une date (colonne « Date de naissance », P2-78).
  static final RegExp _celluleDate = RegExp(
    '^(?:$_formesDeDate)\$',
    caseSensitive: false,
  );

  /// « Besançon, le 13/01/1933 », « à Dole le … », « Dole (39), … » : un lieu,
  /// puis la date au bout de la case (P2-1896). Aucun autre chiffre que le
  /// département entre parenthèses.
  static final RegExp _lieuPuisDate = RegExp(
    r'^\p{L}[\p{L}\p{M} \u00A0\u202F’\x27.\-]*(?:\(\d{1,5}\))?'
    r'(?:[ \u00A0\u202F]*,[ \u00A0\u202F]*(?:le[ \u00A0\u202F]+)?'
    r'|[ \u00A0\u202F]+le[ \u00A0\u202F]+)'
    '($_formesDeDate)\$',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _dateDansUneCase = RegExp(
    '(?<![0-9])(?:$_formesDeDate)(?![0-9])',
    caseSensitive: false,
  );

  static void _ajouteDateDeCase(
    String text,
    CelluleNom c,
    List<DetectedEntity> deja,
    Set<int> prises,
    List<DetectedEntity> results,
  ) {
    if (_chevauche(deja, c.start, c.end) || !prises.add(c.start)) return;
    results.add(
      DetectedEntity(
        type: EntityType.dateNaissance,
        start: c.start,
        end: c.end,
        value: text.substring(c.start, c.end),
        confidence: 0.7,
      ),
    );
  }

  /// Vrai si [triees] (triées par début, disjointes) chevauche `[debut, fin)`.
  static bool _chevauche(List<DetectedEntity> triees, int debut, int fin) {
    var lo = 0;
    var hi = triees.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (triees[mid].start < fin) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo > 0 && triees[lo - 1].end > debut;
  }

  @override
  List<DetectedEntity> detect(String text) {
    final results = <DetectedEntity>[];
    final lus = _pattern.allMatches(text).toList();
    // Aucun recouvrement : les formes de [_pattern] exigent un séparateur, un
    // mois écrit ou huit chiffres.
    lus.addAll(_sixChiffres.allMatches(text));
    // Le mois et l'année, seulement là où aucune date complète n'est lue.
    for (final motif in [_patternMoisEtAnnee, _neEn]) {
      for (final m in motif.allMatches(text)) {
        if (lus.any((l) => l.start < m.end && l.end > m.start)) continue;
        lus.add(m);
      }
    }
    for (final match in lus) {
      final lu = match.group(1)!;
      final start = match.end - lu.length;
      final group = _sansLigneSuivante(lu);
      results.add(
        DetectedEntity(
          type: EntityType.dateNaissance,
          start: start,
          end: start + group.length,
          value: group,
          confidence: 0.7,
        ),
      );
      if (!_neAuPluriel.hasMatch(match.group(0)!)) continue;
      final seconde = _secondeDate.matchAsPrefix(text, match.end);
      if (seconde == null) continue;
      final date = seconde.group(1)!;
      results.add(
        DetectedEntity(
          type: EntityType.dateNaissance,
          start: seconde.end - date.length,
          end: seconde.end,
          value: date,
          confidence: 0.7,
        ),
      );
    }
    for (final match in celluleNaissance.allMatches(text)) {
      final group = match.group(2)!;
      final start = match.end - group.length;
      if (results.any((r) => r.start < match.end && r.end > start)) continue;
      results.add(
        DetectedEntity(
          type: EntityType.dateNaissance,
          start: start,
          end: match.end,
          value: group,
          confidence: 0.7,
        ),
      );
    }
    // Colonne « Date de naissance » d'un tableau à en-tête (P2-78) : l'en-tête
    // est le contexte, la cellule doit être une date entière.
    final deja = [...results]..sort((a, b) => a.start - b.start);
    final prises = <int>{};
    final colonnes = [
      ...cellulesDeNaissance(text),
      ...cellulesDeNaissanceAEnteteCoupe(text),
    ];
    for (var c in [...colonnes, ..._suiteApresLignesVides(text, colonnes)]) {
      // « 04/07/1948 * » : le renvoi ne fait pas partie de la date (P2-1728).
      final renvoi = _dateAvecRenvoi.firstMatch(text.substring(c.start, c.end));
      if (renvoi != null) {
        c = (start: c.start, end: c.start + renvoi.group(1)!.length);
      }
      final valeur = text.substring(c.start, c.end);
      if (!_celluleDate.hasMatch(valeur)) {
        // « Besançon, le 13/01/1933 » : seule la date de la fin est masquée.
        final lieu = _lieuPuisDate.firstMatch(valeur);
        if (lieu == null) continue;
        final debut = c.end - lieu.group(1)!.length;
        _ajouteDateDeCase(
            text, (start: debut, end: c.end), deja, prises, results);
        continue;
      }
      if (_chevauche(deja, c.start, c.end)) continue;
      // Les deux lectures de colonne peuvent rendre la même cellule.
      if (!prises.add(c.start)) continue;
      results.add(
        DetectedEntity(
          type: EntityType.dateNaissance,
          start: c.start,
          end: c.end,
          value: valeur,
          confidence: 0.7,
        ),
      );
    }
    // P2-1896 : sous « Lieu de naissance », toute date de la case.
    final lieux = cellulesDeLieuDeNaissance(text);
    for (final c in [...lieux, ..._suiteApresLignesVides(text, lieux)]) {
      for (final m
          in _dateDansUneCase.allMatches(text.substring(c.start, c.end))) {
        _ajouteDateDeCase(
            text,
            (start: c.start + m.start, end: c.start + m.end),
            deja,
            prises,
            results);
      }
    }
    _ajouteNaissancesDeCoordonnees(text, results);
    _ajouteNaissancesACoteDUnAge(text, results);
    _ajouteNaissancesColleesAUnNom(text, results);
    final ref = reference;
    if (ref != null) {
      _ajouteNaissancesImplicites(text, ref, results);
      _ajouteAnniversaires(text, results);
    }
    return results;
  }

  /// Suite d'une colonne de naissance après des lignes vides (P2-1692).
  ///
  /// La lecture d'un tableau s'arrête à la ligne vide : dans un tableur ou un
  /// `.odt`, la moitié d'une liste restait alors en clair, les noms masqués
  /// laissant croire le texte protégé. La colonne continue tant que la ligne
  /// porte autant de cellules. Une case sans date (« NC », « 1950 »), une
  /// ligne de blancs ou un intertitre ne l'arrêtent pas (P2-1728) : dans le
  /// doute, la suite est masquée. Un second tableau qui a son en-tête, lui,
  /// l'arrête, comme une longue phrase ou cinq intertitres de suite (P2-1772).
  ///
  /// Seules les rangées situées après une interruption sont rendues. Une ligne
  /// déjà parcourue pour la même colonne n'est pas relue : coût linéaire.
  static List<CelluleNom> _suiteApresLignesVides(
      String text, List<CelluleNom> cellules) {
    // Colonne à suivre : ligne d'ancrage, puis séparateur, rang, largeur.
    final ancres = <({int debut, int fin, String sep, int rang, int largeur})>[
      ..._entetesSuivisDUneLigneVide(text),
    ];
    for (final c in cellules) {
      final debut = c.start == 0 ? 0 : text.lastIndexOf('\n', c.start - 1) + 1;
      final fin = text.indexOf('\n', c.end);
      if (fin < 0) continue;
      final sep = _separateurDe(text, c, debut, fin);
      if (sep == null) continue;
      ancres.add((
        debut: debut,
        fin: fin,
        sep: sep,
        rang: sep.allMatches(text.substring(debut, c.start)).length,
        largeur: sep.allMatches(text.substring(debut, fin)).length + 1,
      ));
    }
    ancres.sort((a, b) => a.debut.compareTo(b.debut));
    final sortie = <CelluleNom>[];
    // Par colonne (séparateur, rang, largeur) : fin de ce qui est parcouru.
    final parcouru = <(String, int, int), int>{};
    for (final a in ancres) {
      final (:debut, fin: finAncre, :sep, :rang, :largeur) = a;
      final colonne = (sep, rang, largeur);
      if (debut < (parcouru[colonne] ?? 0)) continue;
      var fin = finAncre;
      var interrompu = false; // au moins une ligne vide ou un intertitre
      var coupure = false; // la ligne précédente en était une
      var titres = 0;
      while (fin + 1 < text.length) {
        final ici = fin + 1;
        var suivant = text.indexOf('\n', ici);
        if (suivant < 0) suivant = text.length;
        final ligne = text.substring(ici, suivant);
        if (ligne.trim().isEmpty) {
          interrompu = coupure = true;
          titres = 0;
          fin = suivant;
          continue;
        }
        final champs = ligne.split(sep);
        if (champs.length != largeur) {
          // Intertitre de groupe (« Étage 2 », « Liste au 05/01/2027 »), seul
          // sur sa ligne. Au-delà de 40 caractères, la ponctuation finale
          // le distingue d'une phrase.
          final titre = ligne.trim();
          if (champs.length != 1 ||
              titres >= 4 ||
              titre.length > 80 ||
              titre.length > 40 && _phraseFinie.hasMatch(titre)) {
            break;
          }
          titres++;
          interrompu = coupure = true;
          fin = suivant;
          continue;
        }
        final champ = champs[rang];
        var valeur = champ.trim();
        // L'en-tête se juge sur la case telle qu'écrite : sans ses guillemets,
        // « "date ?" » passait pour un intitulé et arrêtait la colonne.
        if (coupure && _estUnEntete(champs, valeur)) break;
        // Export CSV qui cite ses cases (P2-1749, mesure P2-1740).
        if (valeur.length > 1 &&
            valeur.startsWith('"') &&
            valeur.endsWith('"')) {
          valeur = valeur.substring(1, valeur.length - 1).trim();
        }
        final renvoi = _dateAvecRenvoi.firstMatch(valeur);
        if (renvoi != null) valeur = renvoi.group(1)!;
        if (interrompu && _celluleDate.hasMatch(valeur)) {
          var d = ici + champ.indexOf(valeur);
          for (var k = 0; k < rang; k++) {
            d += champs[k].length + 1;
          }
          sortie.add((start: d, end: d + valeur.length));
        }
        coupure = false;
        titres = 0;
        fin = suivant;
      }
      parcouru[colonne] = fin;
    }
    return sortie;
  }

  /// En-têtes de naissance qu'une ligne vide sépare de leur première rangée
  /// (P2-1728) : la lecture de tableau n'y voit aucune cellule. Une rangée
  /// factice lui fait dire quels rangs sont des colonnes de naissance.
  static Iterable<({int debut, int fin, String sep, int rang, int largeur})>
      _entetesSuivisDUneLigneVide(String text) sync* {
    var debut = 0;
    while (debut < text.length) {
      final fin = text.indexOf('\n', debut);
      if (fin < 0) return;
      var apres = text.indexOf('\n', fin + 1);
      if (apres < 0) apres = text.length;
      if (fin - debut <= 400 && text.substring(fin + 1, apres).trim().isEmpty) {
        final entete = text.substring(debut, fin).replaceAll('\r', '');
        for (final sep in const [';', '\t', '|', ',']) {
          if (!entete.contains(sep)) continue;
          final largeur = sep.allMatches(entete).length + 1;
          final factice = List.filled(largeur, 'x').join(sep);
          final lues = cellulesDeNaissance('$entete\n$factice');
          for (final c in lues) {
            if (c.start <= entete.length) continue;
            yield (
              debut: debut,
              fin: fin,
              sep: sep,
              rang: (c.start - entete.length - 1) ~/ 2,
              largeur: largeur,
            );
          }
          if (lues.isNotEmpty) break;
        }
      }
      debut = fin + 1;
    }
  }

  /// Vrai si la rangée qui suit une ligne vide ou un intertitre ouvre un
  /// autre tableau. [valeur] est sa case au rang de la naissance.
  static bool _estUnEntete(List<String> champs, String valeur) {
    // Une case vide au rang ne dit rien : « Patient;;Motif » peut être un
    // en-tête comme une rangée. Dans le doute, la suite est masquée.
    if (valeur.isEmpty) return false;
    final v = valeur.toLowerCase();
    // « date inconnue » est une case de donnée, pas un intitulé.
    if (v.startsWith('date') && !_valeurManquante.hasMatch(v)) return true;
    // Un en-tête nomme toutes ses colonnes : une rangée à case vide est une
    // personne dont la case de naissance porte un mot (P2-1772).
    return !champs.any((c) => c.trim().isEmpty) &&
        !champs.any(_chiffre.hasMatch) &&
        _lettre.hasMatch(v) &&
        !_valeurManquante.hasMatch(v);
  }

  static final RegExp _phraseFinie = RegExp(r'[.!?…]$');
  static final RegExp _chiffre = RegExp(r'\d');
  static final RegExp _lettre = RegExp('[a-zà-ÿ]', caseSensitive: false);

  /// Ce qu'écrit une case de naissance qui n'a pas la date.
  static final RegExp _valeurManquante = RegExp(
    r'^\(?(?:date )?(?:nc|n\.c\.|n/c|nd|n\.d\.|n/a|na|x+|inconnue?|néant|illisible|'
    r'manquante?|absente?|'
    r'non (?:communiqué|renseigné|connu|précisé)(?:e|\(e\))?|'
    r'à (?:compléter|vérifier|préciser|confirmer|voir)|sans date|ne sait pas|'
    r'voir (?:le )?dossier|aucune?|idem|pm|inc\.?)\)?'
    r'\s*[?*.]*$',
  );

  /// Date d'une case de naissance suivie d'un renvoi : « * », « (*) », « ? »,
  /// « ° », « (1) », « ¹ ».
  static final RegExp _dateAvecRenvoi = RegExp(
    '^($_formesDeDate)$_b*'
    '(?:\\*+|\\(\\*\\)|\\?|\\(\\?\\)|°|\\(\\d{1,2}\\)|[¹²³⁴-⁹])\$',
    caseSensitive: false,
  );

  /// Séparateur de colonnes accolé à la cellule [c] de la ligne
  /// `[debut, fin)`, blancs et guillemets ignorés ; `null` s'il n'y en a pas.
  static String? _separateurDe(String text, CelluleNom c, int debut, int fin) {
    const ignores = ' \u00A0\u202F"\r';
    var i = c.start - 1;
    while (i >= debut && ignores.contains(text[i])) {
      i--;
    }
    if (i >= debut && '\t;|,'.contains(text[i])) return text[i];
    var j = c.end;
    while (j < fin && ignores.contains(text[j])) {
      j++;
    }
    if (j < fin && '\t;|,'.contains(text[j])) return text[j];
    return null;
  }

  /// Adresse électronique, pour reconnaître une ligne de coordonnées. Lue du
  /// début du mot seulement : sinon une longue ligne sans blanc coûte le carré
  /// de sa longueur.
  static final RegExp _courriel =
      RegExp(r'(?<![\w.+\-])[\w.+\-]+@[\w\-]+(?:\.[\w\-]+)+');

  /// Numéro français (`0X…` ou `+33 (0)X…`), même usage.
  static final RegExp _telephone =
      RegExp('(?<!\\d)(?:\\+33(?:$_b|[.\\-])*(?:\\(0\\)(?:$_b|[.\\-])*)?|0)'
          '[1-9](?:(?:$_b|[.\\-])*\\d){8}(?!\\d)');

  /// Date complète à année sur quatre chiffres qui occupe **tout un champ**
  /// d'une ligne : bornée par le bord de la ligne ou par un séparateur de
  /// coordonnées (tiret entouré de blancs, barre, puce, virgule). L'année est
  /// le seul groupe.
  static final RegExp _champDate = RegExp(
    '(?:^|[–—•·|,]|(?<=$_b)-(?=$_b))$_b*'
    '((?:\\d{1,2}$_b*([/.\\-])$_b*\\d{1,2}$_b*\\2$_b*'
    '|\\d{1,2}(?:er|ᵉʳ)?$_b+(?:${_moisFrancais.join('|')})$_b+)'
    '(\\d{4}))'
    '(?=$_b*(?:\$|[–—•·|,]|(?<=$_b)-$_b))',
    caseSensitive: false,
  );

  /// Date précédée du gâteau d'anniversaire, pictogramme des CV mis en page.
  static final RegExp _dateAuGateau = RegExp(
    '🎂\uFE0F?$_b*(?::$_b*)?'
    '((?:\\d{1,2}$_b*([/.\\-])$_b*\\d{1,2}$_b*\\2$_b*'
    '|\\d{1,2}(?:er|ᵉʳ)?$_b+(?:${_moisFrancais.join('|')})$_b+)'
    '(\\d{4}))(?!\\d)',
    caseSensitive: false,
  );

  /// Années de naissance plausibles sur un CV. Bornes fixes : le détecteur ne
  /// lit pas l'horloge. Une date plus récente est une date de document.
  static bool _anneeDeNaissance(String annee) {
    final a = int.parse(annee);
    return a >= 1920 && a <= 2012;
  }

  bool _ligneDeCoordonnees(String ligne) =>
      _courriel.hasMatch(ligne) && _telephone.hasMatch(ligne);

  /// P2-1362 : « courriel – téléphone – 24/06/1999 – Bât. B » et « 🎂 27-02-1988 »,
  /// date de naissance sans libellé (P2-1342 : 12 sur 67 en clair).
  ///
  /// La date n'est lue que si elle occupe seule son champ, sur une ligne qui
  /// porte **à la fois** un courriel et un téléphone. Deux lignes voisines de
  /// cette sorte font une liste de personnes, où la date peut être une entrée
  /// en poste : rien n'est lu. Une ligne qui commence par « | » est une ligne
  /// de tableau, lue par son en-tête.
  void _ajouteNaissancesDeCoordonnees(
      String text, List<DetectedEntity> results) {
    final deja = [...results]..sort((a, b) => a.start.compareTo(b.start));
    void ajoute(int debut, int fin) {
      if (_chevauche(deja, debut, fin)) return;
      results.add(
        DetectedEntity(
          type: EntityType.dateNaissance,
          start: debut,
          end: fin,
          value: text.substring(debut, fin),
          confidence: 0.6,
        ),
      );
    }

    for (final m in _dateAuGateau.allMatches(text)) {
      if (!_anneeDeNaissance(m.group(3)!)) continue;
      ajoute(m.end - m.group(1)!.length, m.end);
    }
    if (!text.contains('@')) return;
    final lignes = text.split('\n');
    var debutLigne = 0;
    for (var i = 0; i < lignes.length; i++) {
      final brute = lignes[i];
      final ligne = brute.trimRight();
      final offset = debutLigne;
      debutLigne += brute.length + 1;
      if (ligne.trimLeft().startsWith('|') || !_ligneDeCoordonnees(ligne)) {
        continue;
      }
      if ((i > 0 && _ligneDeCoordonnees(lignes[i - 1])) ||
          (i + 1 < lignes.length && _ligneDeCoordonnees(lignes[i + 1]))) {
        continue;
      }
      for (final m in _champDate.allMatches(ligne)) {
        if (!_anneeDeNaissance(m.group(3)!)) continue;
        // La date finit la correspondance : la suite n'est que regardée.
        final fin = offset + m.end;
        ajoute(fin - m.group(1)!.length, fin);
      }
    }
  }

  /// Règle « date + âge » (P2-474). Additive : n'ajoute qu'une date qui ne
  /// chevauche aucune entité déjà trouvée.
  void _ajouteNaissancesImplicites(
      String text, ReferenceDate ref, List<DetectedEntity> results) {
    final ages = <(int, int, int, bool)>[];
    for (final m in _age.allMatches(text)) {
      final avant = text.substring(m.start < 24 ? 0 : m.start - 24, m.start);
      final explicite = _avantAgeExplicite.hasMatch(avant);
      if (!explicite &&
          (_avantDuree.hasMatch(avant) || _avantCumul.hasMatch(avant))) {
        continue;
      }
      final fin = m.end + 16 > text.length ? text.length : m.end + 16;
      if (_apresDuree.hasMatch(text.substring(m.end, fin))) continue;
      ages.add((m.start, m.end, int.parse(m.group(1)!), explicite));
    }
    if (ages.isEmpty) return;
    final deja = [...results]..sort((a, b) => a.start.compareTo(b.start));
    // Les noms ne sont cherchés qu'au premier couple date + âge cohérent.
    List<(int, int)>? personnes;
    for (final m in _dateComplete.allMatches(text)) {
      final date = _lireDate(m);
      if (date == null) continue;
      final calcule = _ageA(date, ref);
      if (calcule == null) continue;
      if (_chevauche(deja, m.start, m.end)) continue;
      for (final (aDebut, aFin, explicite)
          in _agesCoherents(text, ages, m.start, m.end, calcule)) {
        personnes ??= _personnesDesignees(text);
        if (!_designe(
            text, personnes, m.start, m.end, aDebut, aFin, explicite)) {
          continue;
        }
        results.add(
          DetectedEntity(
            type: EntityType.dateNaissance,
            start: m.start,
            end: m.end,
            value: m.group(0)!,
            confidence: 0.6,
          ),
        );
        break;
      }
    }
  }

  /// Années de rédaction admises par la règle « date à côté d'un âge »
  /// (P2-1802). Le détecteur ne lit pas l'horloge : « année de la date + âge »
  /// doit donner une année où le texte a pu être écrit. Bornes fixes, écrites
  /// aussi dans `LIMITES.md`.
  static const int _redactionMin = 2015;
  static const int _redactionMax = 2036;

  /// En dessous de cet âge, « N ans » est le plus souvent une durée
  /// (« convention 3 ans ») : il faut en plus un mot qui désigne une personne.
  static const int _ageSansPersonne = 16;

  /// Date entière, année sur deux ou quatre chiffres.
  static final String _dateACote =
      '(?:\\d{1,2}(?<sep>[/.\\-])\\d{1,2}\\k<sep>(?:\\d{4}|\\d{2})'
      '|\\d{4}-\\d{2}-\\d{2}'
      '|\\d{1,2}(?:er|ᵉʳ)?$_b+(?:${_moisFrancais.join('|')})$_b+\\d{4})';

  /// Quelques signes entre la date et l'âge, bornés : coût linéaire. Ni saut
  /// de ligne, ni point, ni `;`.
  static const String _liaison = '[ \\t\\u00A0\\u202F,:()\\[\\]\\-–—]{0,6}';

  static final RegExp _dateApresAge = RegExp(
    '$_liaison(?:du$_b{1,3})?($_dateACote)(?![\\d/\\-]|\\.\\d)',
    caseSensitive: false,
  );

  static final RegExp _dateAvantAge = RegExp(
    '(?<![\\d/.\\-])($_dateACote)$_liaison\$',
    caseSensitive: false,
  );

  /// Mots qui font de « N ans » une durée ou l'âge à la date d'un événement.
  /// « de » n'en est un que derrière un mot de durée : « patiente de 78 ans ».
  static final RegExp _avantAgeQuiNEstPasActuel = RegExp(
    '(?<![\\wÀ-ÿ])(?:depuis|il$_b+y$_b+a|pendant|durant|dans|sous|pour|'
    'apr[èe]s|avant|en|sur|à|voil[àa]|environ|plus$_b+de|moins$_b+de|'
    'tous$_b+les|chaque|'
    '(?:suivi|recul|exp[ée]rience|pr[êe]t|peine|historique|formation)'
    '$_b+de)$_b*\$',
    caseSensitive: false,
  );

  static final RegExp _motDePersonne = RegExp(
    '(?<![\\wÀ-ÿ])(?:(?:M|Dr|Pr)\\.|(?:Mme|Mlle|Mr|Madame|Monsieur|enfant|'
    'b[ée]b[ée]|fils|fille|gar[çc]on|patiente?|r[ée]sidente?|n[ée]e?|'
    '[âa]g[ée]e?)(?![\\wÀ-ÿ]))',
    caseSensitive: false,
  );

  static const String _motNom = '[A-ZÀ-ÖØ-Þ][\\wÀ-ÿ\'’\\-]+';

  /// Devant une date suivie d'un âge : un ou deux noms qui ouvrent la phrase
  /// (« Zorvor, 12/03/48 (78 ans) »).
  static final RegExp _nomEnTete = RegExp(
    '^[ \\t•*\\-]*(?:(?:Nom|Patiente?|R[ée]sidente?|Enfant)$_b*:?$_b+)?'
    '($_motNom)(?:$_b+($_motNom))?\$',
  );

  /// Ou une personne désignée juste devant (« Visite de M. Zorvor, »).
  static final RegExp _personneEnFin = RegExp(
    '(?<![\\wÀ-ÿ])(?:(?:M|Dr|Pr)\\.|Mme|Mlle|Mr|Madame|Monsieur|'
    'Mademoiselle|Enfant|Patiente?|R[ée]sidente?)$_b+$_motNom'
    '(?:$_b+$_motNom){0,2}\$',
  );

  static final RegExp _separateursEnFin =
      RegExp('[ \\t\\u00A0\\u202F,:()\\[\\]\\-–—]+\$');

  /// Un âge d'établissement, de lieu ou de projet (« École Jules Ferry,
  /// 44 ans ») : sans personne désignée, la date reste lisible.
  static final RegExp _motDeLieu = RegExp(
    '(?<![\\wÀ-ÿ])(?:[ée]cole|coll[èe]ge|lyc[ée]e|association|ehpad|'
    'r[ée]sidence|rue|avenue|boulevard|espace|accueil|projet|maison|foyer|'
    'b[âa]timent|soci[ée]t[ée]|entreprise)(?![\\wÀ-ÿ])',
    caseSensitive: false,
  );

  /// Une date écrite **avant** l'âge est souvent celle d'un événement
  /// (« entrée 04/11/2001, 25 ans ») : elle doit ouvrir la phrase ou suivre
  /// une personne.
  static bool _suitUnePersonne(String devant) {
    final texte = devant.replaceFirst(_separateursEnFin, '');
    if (texte.trim().isEmpty) return true;
    final tete = _nomEnTete.firstMatch(texte);
    if (tete != null &&
        !_motDeLieu.hasMatch(texte) &&
        [tete.group(1), tete.group(2)]
            .every((m) => m == null || !estMotNeutre(m.toLowerCase()))) {
      return true;
    }
    final fin = _personneEnFin.firstMatch(texte);
    return fin != null && !_groupeAvant.hasMatch(texte.substring(0, fin.start));
  }

  /// « Patiente de 78 ans (12/03/48) » (P2-1802) : une date entière collée à
  /// un âge dont elle peut être la naissance est masquée, sans mot de
  /// naissance ni date de référence.
  void _ajouteNaissancesACoteDUnAge(String text, List<DetectedEntity> results) {
    final deja = [...results]..sort((a, b) => a.start.compareTo(b.start));
    // Une même date peut toucher deux âges.
    final prises = <int>{};
    for (final m in _age.allMatches(text)) {
      final age = int.parse(m.group(1)!);
      final apres = _dateApresAge.matchAsPrefix(text, m.end);
      final debutFenetre = m.start < 32 ? 0 : m.start - 32;
      final fenetre = text.substring(debutFenetre, m.start);
      final avant = _dateAvantAge.firstMatch(fenetre);
      if (apres == null && avant == null) continue;
      if (_apresDuree
          .hasMatch(text.substring(m.end, math.min(m.end + 16, text.length)))) {
        continue;
      }
      for (final (debut, valeur) in [
        if (apres != null)
          (apres.end - apres.group(1)!.length, apres.group(1)!),
        if (avant != null) (debutFenetre + avant.start, avant.group(1)!),
      ]) {
        if (!_compatible(valeur, age)) continue;
        final premier = math.min(debut, m.start);
        final (phraseDebut, phraseFin) = _phrase(text, premier, premier);
        final devant = text.substring(
            math.max(phraseDebut, premier - _distanceEtiquette), m.start);
        if (_etiquetteDuree.hasMatch(devant) ||
            _avantCumul.hasMatch(devant) ||
            _avantAgeQuiNEstPasActuel
                .hasMatch(text.substring(math.max(0, m.start - 24), m.start))) {
          continue;
        }
        final tete = text.substring(phraseDebut, premier);
        if (debut < m.start && !_suitUnePersonne(tete)) continue;
        if (_motDeLieu.hasMatch(tete) && !_civilite.hasMatch(tete)) continue;
        if (age < _ageSansPersonne &&
            !_motDePersonne.hasMatch(text.substring(phraseDebut, phraseFin))) {
          continue;
        }
        final fin = debut + valeur.length;
        if (_chevauche(deja, debut, fin) || !prises.add(debut)) continue;
        results.add(
          DetectedEntity(
            type: EntityType.dateNaissance,
            start: debut,
            end: fin,
            value: valeur,
            confidence: 0.6,
          ),
        );
      }
    }
  }

  /// Dernière année lue comme une naissance derrière un nom (P2-1851). Borne
  /// fixe, écrite aussi dans `LIMITES.md` : le détecteur ne lit pas l'horloge.
  static const int _naissanceMaxColleeAUnNom = 2010;

  /// Sur deux chiffres, dernière année lue comme celle d'un rendez-vous.
  static const int _dernierRendezVousCourt = 27;

  /// Date `jj/mm/aa(aa)`, le même séparateur deux fois, sans chiffre ensuite.
  static const String _dateChiffres =
      '\\d{1,2}([/.\\-])\\d{1,2}\\1(?:\\d{4}|\\d{2})(?![\\d/\\-]|\\.\\d)';

  static final RegExp _dateQuelconque = RegExp(_dateChiffres);

  /// Ce qui colle une date à un nom : parenthèse, virgule (avec ou sans
  /// « du »), « du », « ° », « * », tiret ou blanc. Ni saut de ligne, ni `:`,
  /// ni `;`, ni mot (« opérée le »). Chaque blanc est borné : coût linéaire.
  static final RegExp _apresLeNom = RegExp(
    '(?:$_b{0,3}(?:\\($_b{0,3}|,$_b{0,3}(?:du$_b{1,3})?|[°*\\-–—]$_b{0,3}'
    '|du$_b{1,3})|$_b{1,3})'
    '(\\d{1,2}([/.\\-])\\d{1,2}\\2(?:\\d{4}|\\d{2})(?![\\d/\\-]|\\.\\d))',
    caseSensitive: false,
  );

  /// « Mme Zorvor (12/03/1948) » (P2-1851, règle de P2-1803) : une date collée
  /// à un nom que les détecteurs de noms trouvent, jusqu'à l'année 2010, est
  /// masquée sans mot de naissance ni âge. Aucun nom n'est deviné ici.
  void _ajouteNaissancesColleesAUnNom(
      String text, List<DetectedEntity> results) {
    // Sans date assez ancienne, les noms ne sont pas cherchés (le détecteur de
    // noms coûte cher, et les dates d'un écrit courant sont récentes).
    if (!_dateQuelconque
        .allMatches(text)
        .any((m) => _neeAvantLaBorne(m.group(0)!))) {
      return;
    }
    final deja = [...results]..sort((a, b) => a.start.compareTo(b.start));
    final prises = <int>{};
    final autresDates = _casesDUneAutreDate(text);
    for (final finNom in _finsDeNom(text)) {
      final m = _apresLeNom.matchAsPrefix(text, finNom);
      if (m == null) continue;
      final valeur = m.group(1)!;
      if (!_neeAvantLaBorne(valeur)) continue;
      final debut = m.end - valeur.length;
      if (autresDates.contains(debut)) continue;
      if (_chevauche(deja, debut, m.end) || !prises.add(debut)) continue;
      results.add(
        DetectedEntity(
          type: EntityType.dateNaissance,
          start: debut,
          end: m.end,
          value: valeur,
          confidence: 0.6,
        ),
      );
    }
  }

  /// En-tête de colonne, entier, d'une date qui n'est pas une naissance.
  /// Liste fermée : sous un intitulé inconnu (« Date »), la date reste masquée.
  static final RegExp _enteteDUneAutreDate = RegExp(
    '^(?:date\\s*(?:(?:de\\s+la|de\\s+l[\'’]|de|d[\'’]|du)\\s*)?)?'
    '(?:(?:derni[èe]re|prochaine?)\\s+)?'
    '(?:(?:d[ée]but|fin)(?:\\s+(?:de\\s+|d[\'’]\\s*)|(?=\$)))?'
    '(?:(?:admission|admise?(?:\\(e\\))?\\s+le|entr[ée]e|sortie|intervention|'
    'vaccin(?:ation)?|[ée]ch[ée]ance|embauche|contrat|signature|visite|'
    'consultation|rendez-vous|rdv|hospitalisation|arriv[ée]e|d[ée]part|'
    'd[ée]c[èe]s|greffe|diagnostic|s[ée]jour)'
    '(?:\\s+(?:pr[ée]vue|en\\s+[ée]tablissement))?'
    '(?:\\s*\\(jj/mm/(?:aa){1,2}\\))?)?\$',
    caseSensitive: false,
  );

  /// Colonne des personnes. Sans elle, la ligne n'est pas lue comme un en-tête
  /// de tableau : « Bonjour, départ » est de la prose, et la lire comme un
  /// en-tête laissait en clair les naissances des lignes suivantes.
  static final RegExp _enteteDesPersonnes = RegExp(
    '^(?:nom(?:s)?(?:\\s+(?:et\\s+)?pr[ée]nom(?:s)?|\\s+de\\s+famille|'
    '\\s+du\\s+(?:patient|r[ée]sident|salari[ée]))?|'
    'pr[ée]nom(?:s)?(?:\\s+(?:et\\s+)?nom)?|patient(?:e|\\(e\\))?|'
    'r[ée]sident(?:e|\\(e\\))?|salari[ée](?:e|\\(e\\))?|'
    'b[ée]n[ée]ficiaire|usager|agent|[ée]l[èe]ve|enfant)\$',
    caseSensitive: false,
  );

  /// Débuts des cases placées sous un tel en-tête (tableau à tabulations ou à
  /// virgules) : « Zorvor Julie⇥12/03/2008 » sous « Date d'admission » n'est
  /// pas une naissance. Le tableau finit à la première ligne d'une autre
  /// largeur, ligne vide comprise. Un seul passage sur le texte.
  static Set<int> _casesDUneAutreDate(String text) {
    final cases = <int>{};
    for (final sep in const ['\t', ',']) {
      if (!text.contains(sep)) continue;
      var rangs = const <int>{};
      var largeur = 0;
      var debut = 0;
      for (final ligne in text.split('\n')) {
        final champs = ligne.split(sep);
        if (rangs.isNotEmpty && champs.length == largeur) {
          var ici = debut;
          for (var k = 0; k < champs.length; k++) {
            // Entre virgules, la case ne doit pas continuer en phrase :
            // « Patient, sortie » suivi de « M. X, 04/11/1948 dort. » est de
            // la prose. Entre tabulations, c'est un tableau.
            if (rangs.contains(k) &&
                (sep == '\t' || _caseDate.hasMatch(champs[k]))) {
              final blancs = _avantLaCase.matchAsPrefix(champs[k])!.end;
              cases.add(ici + blancs);
            }
            ici += champs[k].length + 1;
          }
        } else {
          largeur = champs.length;
          rangs = largeur < 2 ||
                  _chiffre.hasMatch(ligne) ||
                  !champs.any((c) => _enteteDesPersonnes.hasMatch(_intitule(c)))
              ? const {}
              : {
                  for (var k = 0; k < largeur; k++)
                    if (_estUneAutreDate(champs[k])) k,
                };
        }
        debut += ligne.length + 1;
      }
    }
    return cases;
  }

  /// Une date, au plus suivie de ce qu'un export y ajoute : heure, signe,
  /// parenthèse, « - SIGLE » ou une seconde date.
  static final RegExp _caseDate = RegExp('^[\\s"\']*$_dateChiffres'
      '(?:[ ]{1,3}(?:\\d{1,2}[:hH]\\d{0,2}(?::\\d{2})?|J\\+\\d+|au[ ]+'
      '\\d{1,2}[/.\\-]\\d{1,2}[/.\\-]\\d{2,4}|-[ ]+[A-Z]{2,6}|'
      '\\([^()]{0,20}\\)|matin|soir))?[ ]{0,3}[.;?]?["\'\\s]*\$');

  static final RegExp _avantLaCase = RegExp('[\\s"\']*');
  static final RegExp _apresLaCase = RegExp('["\'\\s:]+\$');

  /// Le champ sans guillemets, blancs ni deux-points. Un champ long n'est pas
  /// un intitulé : il est écarté avant la dernière expression, dont le coût
  /// croît comme le carré de sa longueur.
  static String _intitule(String champ) {
    final net = champ.trim();
    if (net.length > 60) return '';
    return net
        .substring(_avantLaCase.matchAsPrefix(net)!.end)
        .replaceFirst(_apresLaCase, '');
  }

  static bool _estUneAutreDate(String champ) {
    final titre = _intitule(champ);
    return titre.isNotEmpty &&
        _enteteDUneAutreDate.hasMatch(titre) &&
        titre.toLowerCase() != 'date';
  }

  /// Un mot de lieu juste devant le nom, sans ponctuation entre les deux.
  static final RegExp _motDeLieuColle = RegExp(
    '${_motDeLieu.pattern}$_b+(?:(?:de|du|la|le)$_b+){0,2}\$',
    caseSensitive: false,
  );

  /// « BTS Comptabilité – 12/03/2005 » : un intitulé pris pour un nom date un
  /// diplôme, pas une naissance.
  static final RegExp _diplome = RegExp(
    '(?:BTS|BEP|CAP|DUT|BUT|Licence|Master|Bac|Brevet|Dipl[ôo]me)'
    '(?![\\wÀ-ÿ])',
  );

  /// Fins des noms que les détecteurs de noms masquent. Contrairement à
  /// [_personnesDesignees], « Mme Y » de « M. et Mme Y » ou le nom derrière
  /// « née » comptent : il suffit que le nom soit masqué. Un nom pris dans un
  /// établissement ou une adresse est écarté.
  static Iterable<int> _finsDeNom(String text) sync* {
    final exclus = [
      ...const EtablissementDetector().detect(text),
      ...const AdresseDetector().detect(text),
    ]..sort((a, b) => a.start.compareTo(b.start));
    final List<DetectedEntity> noms;
    try {
      noms = [
        ...const NameDetector().detect(text),
        ...const NomMinusculesDetector().detect(text),
      ].where((e) => e.type == EntityType.nom).toList()
        ..sort((a, b) => a.start.compareTo(b.start));
    } on TableauAmbiguException {
      // Le détecteur de noms refuse ce tableau : la façade refuse l'envoi
      // avec son motif. Seul, ce détecteur n'ajoute rien ici.
      return;
    }
    // Fins cumulées : un seul passage sur les deux listes triées.
    var i = 0;
    var finMax = 0;
    for (final nom in noms) {
      while (i < exclus.length && exclus[i].start <= nom.start) {
        if (exclus[i].end > finMax) finMax = exclus[i].end;
        i++;
      }
      if (finMax > nom.start) continue;
      if (i < exclus.length && exclus[i].start < nom.end) continue;
      // « École Jules Ferry », « Espace Bébés » : le nom est celui d'un lieu.
      final avant = text.substring(math.max(0, nom.start - 16), nom.start);
      if (_motDeLieuColle.hasMatch(avant) ||
          _motDeLieu.matchAsPrefix(text, nom.start) != null ||
          _diplome.matchAsPrefix(text, nom.start) != null) {
        continue;
      }
      yield nom.end;
    }
  }

  /// Vrai si [date] existe et peut être une naissance jusqu'à la borne. Sur
  /// deux chiffres, « 11 » à « 27 » restent lisibles : « Mme X, 12/03/24 » est
  /// presque toujours un rendez-vous.
  static bool _neeAvantLaBorne(String date) {
    final champs = date.split(RegExp(r'[/.\-]'));
    final jour = int.parse(champs[0]);
    final mois = int.parse(champs[1]);
    final lue = int.parse(champs[2]);
    if (jour < 1 || jour > 31 || mois < 1 || mois > 12) return false;
    final int annee;
    if (champs[2].length == 4) {
      if (lue < 1900 || lue > _naissanceMaxColleeAUnNom) return false;
      annee = lue;
    } else {
      const borne = _naissanceMaxColleeAUnNom - 2000;
      if (lue > borne && lue <= _dernierRendezVousCourt) return false;
      annee = lue <= borne ? 2000 + lue : 1900 + lue;
    }
    // 1900 n'est pas bissextile, 2000 l'est : « 29/02/00 » existe.
    return DateTime.utc(annee, mois, jour).day == jour;
  }

  /// Vrai si [date] existe et peut être la naissance d'une personne de [age]
  /// ans au moment d'une rédaction admise. Une année sur deux chiffres est
  /// essayée dans les deux siècles.
  static bool _compatible(String date, int age) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(date);
    final champs = date.split(RegExp(r'[/.\- \u00A0\u202F\t]+'));
    final jour = int.parse(
        m != null ? m.group(3)! : champs.first.replaceAll(RegExp(r'\D'), ''));
    final mois = m != null
        ? int.parse(m.group(2)!)
        : int.tryParse(champs[1]) ??
            _moisLus.indexWhere((r) => r.hasMatch(champs[1])) + 1;
    final annee = m != null ? m.group(1)! : champs.last;
    if (jour < 1 || jour > 31 || mois < 1 || mois > 12) return false;
    final lue = int.parse(annee);
    return [
      if (annee.length == 2) ...[1900 + lue, 2000 + lue] else lue
    ].any((a) =>
        a + age >= _redactionMin &&
        a + age <= _redactionMax &&
        DateTime.utc(a, mois, jour).day == jour);
  }

  /// « fêtera ses 83 ans le 14/03/2027 » (P2-1455) : le jour, le mois et
  /// l'âge donnent la date de naissance entière. Le groupe est la date, avec
  /// ou sans année.
  static final RegExp _anniversaire = RegExp(
    '(?<![\\wÀ-ÿ])(?:f[êe]t(?:e|era|erait|ait|er)|(?:a|avait|aura)$_b+f[êe]t[ée]|'
    '(?:a$_b+)?souffl(?:e|era|ait|[ée])|aura|a$_b+eu|atteindra|atteint)'
    '$_b+(?:(?:bient[ôo]t|aussi)$_b+)?(?:(?:ses|les)$_b+)?'
    '(?:\\d{1,3}|$_ageLettres)$_b*(?:ans|bougies)'
    '(?:$_b*,)?$_bl(?:le|ce)$_bl(?:$_jours)?'
    // L'année garde le séparateur du jour et, derrière des blancs, a quatre
    // chiffres : « le 14/03 - 12 personnes » ne prend pas le 12.
    '(\\d{1,2}$_b*([/.\\-])$_b*\\d{1,2}'
    '(?:\\2(?:\\d{4}|\\d{2})(?!\\d)|$_b*\\2$_b*(?:19|20)\\d\\d(?!\\d))?'
    '(?![\\d/\\-]|\\.\\d)'
    '|\\d{1,2}(?:er|ᵉʳ)?$_bl(?:${_moisFrancais.join('|')})'
    '(?:$_bl(?:19|20)\\d\\d)?(?![\\wÀ-ÿ]))',
    caseSensitive: false,
  );

  /// Ce qui peut séparer la personne du verbe : « , qui », « va », « , née
  /// X, », une parenthèse (« (chambre 12) »).
  static final RegExp _versLeVerbe = RegExp(
    '^(?:$_b|,|\\([^()\\n]{0,30}\\)|(?<![\\wÀ-ÿ])(?:née?$_b+[\\wÀ-ÿ\'’\\-]+|'
    'qui|va|doit|bient[ôo]t|aussi|[ée]galement)(?![\\wÀ-ÿ]))*\$',
    caseSensitive: false,
  );

  /// Sujet qui désigne une personne sans la nommer.
  static final RegExp _sujetPersonne = RegExp(
    '(?<![\\wÀ-ÿ])(?:il|elle|(?:le|la)$_b+(?:r[ée]sidente?|patiente?)|'
    'l[\'’](?:usag(?:er|[èe]re)|b[ée]n[ée]ficiaire))'
    '(?:$_b+(?:qui|va|doit|bient[ôo]t|aussi))*$_b+\$',
    caseSensitive: false,
  );

  /// Ce qui a un anniversaire sans être né : devant « il » ou « elle », ou
  /// juste devant un nom (« le contrat de Mme X »), rien n'est lu.
  static const String _choses = 'association|amicale|soci[ée]t[ée]|entreprise|'
      '[ée]tablissement|structure|foyer|r[ée]sidence|ehpad|service|club|'
      'contrat|bail|mariage|couple|maison|institut|fondation|mairie';

  static final RegExp _chose = RegExp(
    '(?<![\\wÀ-ÿ])(?:$_choses)s?(?![\\wÀ-ÿ])',
    caseSensitive: false,
  );

  static final RegExp _choseDe = RegExp(
    '(?<![\\wÀ-ÿ])(?:$_choses)$_b+(?:de$_b+|d[\'’])\$',
    caseSensitive: false,
  );

  static final RegExp _agent = RegExp(
    '(?<![\\wÀ-ÿ])par$_b+\$',
    caseSensitive: false,
  );

  /// Règle « anniversaire » (P2-1455), avec la date de référence seulement.
  void _ajouteAnniversaires(String text, List<DetectedEntity> results) {
    final deja = [...results]..sort((a, b) => a.start.compareTo(b.start));
    List<(int, int)>? personnes;
    for (final m in _anniversaire.allMatches(text)) {
      final date = m.group(1)!;
      final debut = m.end - date.length;
      if (_chevauche(deja, debut, m.end)) continue;
      // La phrase et la précédente, bornées.
      final (phrase, _) = _phrase(text, m.start, m.end);
      final avant = text.substring(phrase, m.start);
      var sujet = false;
      if (_sujetPersonne.hasMatch(avant)) {
        final large = text.substring(
            m.start < _porteePhrase ? 0 : m.start - _porteePhrase, m.start);
        // « la résidente » contient « résident », pas « résidence ».
        sujet = !_chose.hasMatch(large);
      }
      if (!sujet) {
        personnes ??= _personnesDesignees(text);
        sujet = _personneDevant(text, personnes, m.start);
      }
      if (!sujet) continue;
      results.add(
        DetectedEntity(
          type: EntityType.dateNaissance,
          start: debut,
          end: m.end,
          value: date,
          confidence: 0.6,
        ),
      );
    }
  }

  /// Vrai si une personne de [personnes] (triées par début) est le sujet du
  /// verbe qui commence à [verbe].
  static bool _personneDevant(
      String text, List<(int, int)> personnes, int verbe) {
    var lo = 0;
    var hi = personnes.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (personnes[mid].$1 < verbe) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    // Les empans de deux détecteurs peuvent se chevaucher : les derniers.
    for (var i = lo - 1; i >= 0 && i >= lo - 4; i--) {
      final (d, f) = personnes[i];
      if (f > verbe || verbe - f > 45) continue;
      if (!_versLeVerbe.hasMatch(text.substring(f, verbe))) continue;
      final avant = text.substring(d < 24 ? 0 : d - 24, d);
      // « , présidée par M. X, fêtera » : X n'est pas le sujet.
      if (_choseDe.hasMatch(avant) || _agent.hasMatch(avant)) continue;
      return true;
    }
    return false;
  }

  /// Les âges de [ages] (triés par début) cohérents avec [calcule], à au plus
  /// [_distanceAge] caractères de `[debut, fin)`, dans la même phrase, sans
  /// étiquette de durée devant eux.
  static Iterable<(int, int, bool)> _agesCoherents(String text,
      List<(int, int, int, bool)> ages, int debut, int fin, int calcule) sync* {
    // Premier âge qui finit au plus tôt à `debut - _distanceAge`.
    var lo = 0;
    var hi = ages.length;
    final borne = debut - _distanceAge;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (ages[mid].$1 < borne) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    for (var i = lo > 0 ? lo - 1 : 0; i < ages.length; i++) {
      final (aDebut, aFin, age, explicite) = ages[i];
      if (aDebut > fin + _distanceAge) break;
      final String entre;
      if (aDebut >= fin) {
        entre = text.substring(fin, aDebut);
      } else if (aFin <= debut) {
        entre = text.substring(aFin, debut);
      } else {
        continue;
      }
      if (entre.length > _distanceAge) continue;
      if (_finDePhrase.hasMatch(entre)) continue;
      if ((age - calcule).abs() > 1) continue;
      final premier = aDebut < debut ? aDebut : debut;
      final (phraseDebut, _) = _phrase(text, premier, premier);
      final etiquette = text.substring(
          premier - _distanceEtiquette > phraseDebut
              ? premier - _distanceEtiquette
              : phraseDebut,
          aDebut);
      if (_etiquetteDuree.hasMatch(etiquette)) continue;
      yield (aDebut, aFin, explicite);
    }
  }

  /// Empans des personnes désignées dans [text], triés : ceux du détecteur de
  /// noms et les civilités suivies d'un mot, hors établissements et adresses
  /// (« Résidence Marie Curie »), groupes (« M. et Mme X ») et noms sans
  /// civilité collés derrière un mot (« rue Jean Moulin »).
  static List<(int, int)> _personnesDesignees(String text) {
    final exclus = [
      ...const EtablissementDetector().detect(text),
      ...const AdresseDetector().detect(text),
    ];
    final candidats = [
      for (final e in const NameDetector().detect(text))
        if (e.type == EntityType.nom) (e.start, e.end),
      for (final e in const NomMinusculesDetector().detect(text))
        if (e.type == EntityType.nom) (e.start, e.end),
      for (final m in _civilite.allMatches(text)) (m.start, m.end),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final triees = [...exclus]..sort((a, b) => a.start.compareTo(b.start));
    // Fins cumulées : les empans de deux détecteurs peuvent se chevaucher.
    final gardees = <(int, int)>[];
    var i = 0;
    var finMax = 0;
    for (final (d, f) in candidats) {
      while (i < triees.length && triees[i].start <= d) {
        if (triees[i].end > finMax) finMax = triees[i].end;
        i++;
      }
      if (finMax > d) continue;
      if (i < triees.length && triees[i].start < f) continue;
      final empan = text.substring(d, f);
      if (_groupeEnTete.hasMatch(empan)) continue;
      if (_institutionEnTete.hasMatch(empan)) continue;
      final avant = text.substring(d < 24 ? 0 : d - 24, d);
      if (_groupeAvant.hasMatch(avant)) continue;
      if (!_civiliteEnTete.hasMatch(empan) &&
          _motAvant.hasMatch(avant) &&
          !_roleAvant.hasMatch(avant)) {
        continue;
      }
      gardees.add((d, f));
    }
    return gardees;
  }

  /// Vrai si la date `[dDebut, dFin)` et l'âge `[aDebut, aFin)` se rapportent
  /// à une personne de [personnes].
  ///
  /// La date suit la personne (« Mme X, D, …, N ans »), ou les trois se
  /// suivent sans autre mot, dans un autre ordre (« Mme X, N ans, D » ;
  /// « D, N ans, X » et « N ans, X, D » en tête de phrase). « Mme X, opérée
  /// D » est une date d'événement, quel que soit le mot entre les deux.
  static bool _designe(String text, List<(int, int)> personnes, int dDebut,
      int dFin, int aDebut, int aFin, bool explicite) {
    final ageApres = aDebut >= dFin;
    final lo = ageApres ? dDebut : aDebut;
    final hi = ageApres ? aFin : dFin;
    final (pDebut, pFin) = _phrase(text, lo, hi);
    var i = 0;
    var j = personnes.length;
    while (i < j) {
      final mid = (i + j) >> 1;
      if (personnes[mid].$1 < pDebut) {
        i = mid + 1;
      } else {
        j = mid;
      }
    }
    bool separe(int a, int b) =>
        a <= b && _seulementSeparateurs.hasMatch(text.substring(a, b));
    bool versAge(int a, int b) =>
        a <= b && _versAge.hasMatch(text.substring(a, b));
    for (; i < personnes.length && personnes[i].$1 < pFin; i++) {
      final (d, f) = personnes[i];
      if (explicite) return true;
      if (separe(f, dDebut)) return true; // X, D … N ans ; N ans, X, D
      if (ageApres) {
        if (!separe(pDebut, dDebut)) continue; // « le D » : un événement
        if (versAge(dFin, aDebut) && separe(aFin, d)) return true;
        if (separe(dFin, d) && versAge(f, aDebut)) return true;
      } else if (separe(aFin, dDebut)) {
        if (versAge(f, aDebut)) return true; // X, N ans, D
        if (separe(pDebut, aDebut) && separe(dFin, d)) return true;
      }
    }
    // P2-509 : deux gabarits sans personne trouvée par les détecteurs, dans
    // l'ordre date puis âge seulement (« D, N ans » en tête de phrase reste
    // refusé, voir les témoins intacts du test).
    return ageApres && _gabaritSansNom(text, pDebut, dDebut, dFin, aDebut);
  }

  /// Rôle au singulier, avec son déterminant, juste devant la date (« Le
  /// résident (D) a N ans ») : « le résident » désigne une personne, à la
  /// différence de « les résidents » ou d'un nom d'institution.
  static final RegExp _roleDeterminant = RegExp(
    '(?<![\\wÀ-ÿ])(?:le|la|ce|cette|un|une)$_b+'
    '(?:r[ée]sident|patient|usager|b[ée]n[ée]ficiaire)(?:e|[èe]re)?'
    '[ \\t\\u00A0\\u202F,:(\\[]*\$',
    caseSensitive: false,
  );

  /// Verbe d'âge obligatoire après la date de ce gabarit : « a N ans »,
  /// « est âgée de N ans ». Un simple blanc ou une virgule ne suffit pas.
  static final RegExp _versAgeVerbe = RegExp(
    '^[ \\t\\u00A0\\u202F,:)\\]]*(?:(?:il|elle)$_b+)?'
    '(?:a|(?:est$_b+)?[aâ]g[ée]e?$_b+de)$_b+\$',
    caseSensitive: false,
  );

  /// Un ou deux mots capitalisés (ou en capitales) en tête de phrase, puis un
  /// tiret entouré de blancs : « Quenelle Zorglub - ». Aucun nom n'est deviné
  /// ailleurs : la forme exige la tête de phrase, le tiret, l'âge après un
  /// second tiret, et refuse les mots d'institution et de document.
  static final RegExp _motsNomTiret = RegExp(
    '^$_b*([A-ZÀ-Ý][a-zà-ÿ]+|[A-ZÀ-Ý]{2,})(?:$_b+([A-ZÀ-Ý][a-zà-ÿ]+|[A-ZÀ-Ý]{2,}))?'
    '$_b+[-–—]$_b+\$',
  );

  /// Mots de titre ou d'objet qui, en tête de « X - D - N ans », désignent une
  /// chose et non une personne (« Projet Associatif - D - 30 ans »).
  static final RegExp _motDeChose = RegExp(
    '^(?:projet|plan|contrat|bail|convention|programme|dossier|b[âa]timent|'
    'v[ée]hicule|[ée]quipement|chaudi[èe]re|logement|local|locaux|garantie|'
    'licence|abonnement|assurance|mandat|loi|d[ée]cret|charte|r[èe]glement|'
    'label|certificat|agr[ée]ment|autorisation|rapport|[ée]tude|site|'
    'application|logiciel|version|cr[ée]ation|fondation|ouverture)\$',
    caseSensitive: false,
  );

  static bool _gabaritSansNom(
      String text, int pDebut, int dDebut, int dFin, int aDebut) {
    final avant =
        text.substring(dDebut - 40 > pDebut ? dDebut - 40 : pDebut, dDebut);
    if (_roleDeterminant.hasMatch(avant) &&
        _versAgeVerbe.hasMatch(text.substring(dFin, aDebut))) {
      return true;
    }
    final entre = text.substring(dFin, aDebut);
    if (!RegExp('^$_b+[-–—]$_b+\$').hasMatch(entre)) return false;
    final tete = text.substring(pDebut, dDebut);
    // La fenêtre de phrase est bornée : on exige un vrai début de phrase.
    if (pDebut > 0 && !'\n\r;\u2026.!?'.contains(text[pDebut - 1])) {
      return false;
    }
    final m = _motsNomTiret.firstMatch(tete);
    if (m == null) return false;
    for (final i in [1, 2]) {
      final mot = m.group(i);
      if (mot == null) continue;
      if (_motDeChose.hasMatch(mot) || estMotNeutre(mot.toLowerCase())) {
        return false;
      }
    }
    if (_institutionEnTete.hasMatch(tete)) return false;
    return true;
  }

  /// Bornes de la phrase qui contient `[lo, hi)`, limitées à [_porteePhrase]
  /// caractères de chaque côté.
  static (int, int) _phrase(String text, int lo, int hi) {
    final debut = lo - _porteePhrase < 0 ? 0 : lo - _porteePhrase;
    final fin =
        hi + _porteePhrase > text.length ? text.length : hi + _porteePhrase;
    var phraseDebut = debut;
    var phraseFin = fin;
    final fenetre = text.substring(debut, fin);
    for (final f in _finDePhrase.allMatches(fenetre)) {
      final s = debut + f.start;
      final e = debut + f.end;
      if (e <= lo) {
        phraseDebut = e;
      } else if (s >= hi) {
        phraseFin = s;
        break;
      }
    }
    return (phraseDebut, phraseFin);
  }

  /// Lit la date de [m] en (année, mois, jour) ; `null` si elle n'existe pas.
  static (int, int, int)? _lireDate(RegExpMatch m) {
    final int a, mo, j;
    if (m.group(4) != null) {
      j = int.parse(m.group(1)!);
      mo = int.parse(m.group(3)!);
      a = int.parse(m.group(4)!);
    } else if (m.group(5) != null) {
      a = int.parse(m.group(5)!);
      mo = int.parse(m.group(6)!);
      j = int.parse(m.group(7)!);
    } else {
      j = int.parse(m.group(8)!);
      final nom = m.group(9)!;
      final i = _moisLus.indexWhere((r) => r.hasMatch(nom));
      if (i < 0) return null;
      mo = i + 1;
      a = int.parse(m.group(10)!);
    }
    if (mo < 1 || mo > 12 || j < 1) return null;
    const jours = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    if (j > jours[mo - 1]) return null;
    if (mo == 2 && j == 29 && !_bissextile(a)) return null;
    return (a, mo, j);
  }

  static bool _bissextile(int a) =>
      a % 4 == 0 && (a % 100 != 0 || a % 400 == 0);

  /// Âge révolu à [ref] d'une personne née à [date] ; `null` si la date est
  /// postérieure à la référence.
  static int? _ageA((int, int, int) date, ReferenceDate ref) {
    final (a, m, j) = date;
    final (ra, rm, rj) = ref;
    if (a > ra || (a == ra && (m > rm || (m == rm && j > rj)))) return null;
    var age = ra - a;
    if (rm < m || (rm == m && rj < j)) age--;
    return age;
  }
}
