import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_reid/ecluse_reid.dart' show ReferenceDate;

import 'adresse_detector.dart';
import 'etablissement_detector.dart';
import 'minuscules_recapitalise_detector.dart';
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
/// Formats couverts : `JJ/MM/AAAA`, `JJ-MM-AAAA`, `JJ.MM.AAAA` (année sur 2 ou
/// 4 chiffres, blancs facultatifs autour des séparateurs : `12 / 03 / 1950`),
/// blancs seuls (`12 03 1950`, contexte obligatoire), ISO `AAAA-MM-JJ`, et la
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

  /// Contexte déclencheur : « né(e) [à lieu] le [:] », « date de naissance
  /// [:] », « naissance : » (deux-points obligatoire, sinon « la naissance
  /// du projet »), « DDN [:] », « DOB [:] ».
  static final String _contexte =
      '(?<![\\wÀ-ÿ])(?:né(?:e)?(?:\\(e\\))?$_lieu(?:$_b+le)?$_b*:?'
      '|n\\.$_b+le$_b*:?'
      '|date$_s*(?:de$_s+)?nais(?:s(?:ance)?)?\\.?$_b*:?'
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
      '|born$_b+on$_b*:?)';

  /// Séparation entre le contexte et la date (P2-39) : des blancs, un `|` ou un
  /// `;` (tableau, CSV), ou **un seul** saut de ligne (étiquette seule sur sa
  /// ligne, valeur sur la suivante). Une ligne vide ou une ligne étrangère
  /// entre les deux interrompt la détection.
  static const String _sepContexte =
      '(?:[ \\t\\u00A0\\u202F"\'>=:\\u001F(]+|$_b*[|;]$_b*|$_b*\\r?\\n$_b*)';

  static const String _jours =
      '(?:lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche)$_b+';

  /// Les formes de date reconnues (sans contexte).
  static final String _formesDeDate =
      '\\d{1,2}$_b*[\\/\\-.]$_b*\\d{1,2}$_b*[\\/\\-.]$_b*(?:\\d{4}|\\d{2}(?!\\d))'
      '|\\d{1,2}$_b+\\d{1,2}$_b+\\d{4}(?!\\d)'
      '|\\d{4}-\\d{2}-\\d{2}'
      // Date compacte JJMMAAAA (exports de logiciels), bornes de jour et de mois.
      '|(?:0[1-9]|[12]\\d|3[01])(?:0[1-9]|1[0-2])(?:19|20)\\d{2}(?!\\d)'
      '|\\d{1,2}(?:er|ᵉʳ)?$_bl(?:${_months.join('|')})\\.?$_bl(?:\\d{4}|\\d{2}(?!\\d))';

  /// Jour du mois en toutes lettres, de « premier » à « trente et un ».
  static const String _jourLettres =
      'premier|vingt(?:$_tiretNombre(?:et$_tiretNombre)?'
      'un|$_tiretNombre(?:deux|trois|quatre|cinq|six|sept|huit|neuf))?'
      '|trente(?:$_tiretNombre(?:et$_tiretNombre)?un)?'
      '|$_dixLettres|$_adolescents|$_unitesLettres';

  /// Année en toutes lettres, de 1800 à 2099, telle qu'on la dicte : « mille
  /// neuf cent soixante-quatre », « dix-neuf cent soixante-treize », « deux
  /// mille six ». Une année ronde (« dix-neuf cent », « deux mille ») est lue.
  static const String _anneeLettres =
      '(?:mille$_b+(?:huit|neuf)$_b+cent|dix$_tiretNombre(?:huit|neuf)$_b+cent'
      '|deux$_b+mille)(?:$_b+$_ageLettres)?';

  /// Date de naissance dictée (P2-772) : jour, mois et année, tous en toutes
  /// lettres. Elle n'est lue que derrière le contexte de naissance de
  /// [_pattern] et exige l'année : « née le douze mars dernier » n'est pas une
  /// date complète, et le résultat est le même qu'une date chiffrée. Mesure
  /// P2-768 : 0 / 60 de ces dates masquées avant cette forme.
  static final String _dateDictee =
      '(?:$_jourLettres)$_b+(?:${_moisFrancais.join('|')})$_b+$_anneeLettres'
      '(?![\\wÀ-ÿ])';

  static final RegExp _pattern = RegExp(
    '$_contexte$_sepContexte(?:$_jours)?($_formesDeDate|$_dateDictee)',
    caseSensitive: false,
  );

  /// Cellule entière qui est une date (colonne « Date de naissance », P2-78).
  static final RegExp _celluleDate = RegExp(
    '^(?:$_formesDeDate)\$',
    caseSensitive: false,
  );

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

  /// Détecteurs en minuscules dont l'entité déborde sur « née le » + jour
  /// (P2-772, sonde de #1240) : ils lisent le texte recapitalisé, donc
  /// « Née Le Douze Février » comme un nom propre, et étendent une adresse ou
  /// un établissement jusqu'au jour et au mois. Même configuration que dans
  /// `Ecluse.defaultDetectors`.
  static const List<EntityDetector> _voisinsMinuscules = [
    MinusculesRecapitaliseDetector(AdresseDetector(), communesSeules: true),
    MinusculesRecapitaliseDetector(EtablissementDetector(), bornerFin: true),
  ];

  static final RegExp _commenceParChiffre = RegExp(r'^\d');

  /// Fin du plus long voisin en minuscules qui commence avant [start] et
  /// recouvre son début ; [start] si aucun.
  ///
  /// Pourquoi : la date dictée est plus longue que ce voisin, elle gagne
  /// `resolveOverlaps`, et le voisin est écarté **en entier** (547 phrases
  /// de la sonde, « 25000 besançon née le douze février mille neuf cent… »).
  /// La date cède donc la part que le voisin masque déjà : rien n'est moins
  /// masqué, les deux restent des entités distinctes.
  static int _finDuVoisin(List<DetectedEntity> voisins, int start) {
    var fin = start;
    for (final v in voisins) {
      if (v.start < start && v.end > fin) fin = v.end;
    }
    return fin;
  }

  @override
  List<DetectedEntity> detect(String text) {
    final results = <DetectedEntity>[];
    List<DetectedEntity>? voisins;
    for (final match in _pattern.allMatches(text)) {
      final group = match.group(1)!;
      var start = match.end - group.length;
      if (!_commenceParChiffre.hasMatch(group)) {
        // Date dictée : le voisin en minuscules n'est cherché que si elle existe.
        voisins ??= [
          for (final d in _voisinsMinuscules) ...d.detect(text),
        ];
        final fin = _finDuVoisin(voisins, start);
        if (fin > start) {
          start = fin;
          while (start < match.end && text[start].trim().isEmpty) {
            start++;
          }
          if (start >= match.end) continue;
        }
      }
      results.add(
        DetectedEntity(
          type: EntityType.dateNaissance,
          start: start,
          end: match.end,
          value: text.substring(start, match.end),
          confidence: 0.7,
        ),
      );
    }
    // Colonne « Date de naissance » d'un tableau à en-tête (P2-78) : l'en-tête
    // est le contexte, la cellule doit être une date entière.
    final deja = [...results];
    for (final c in cellulesDeNaissance(text)) {
      final valeur = text.substring(c.start, c.end);
      if (!_celluleDate.hasMatch(valeur)) continue;
      if (_chevauche(deja, c.start, c.end)) continue;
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
    final ref = reference;
    if (ref != null) _ajouteNaissancesImplicites(text, ref, results);
    return results;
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
