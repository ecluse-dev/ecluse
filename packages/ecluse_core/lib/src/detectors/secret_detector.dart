import 'dart:convert';
import 'dart:math' show min;

import '../detection/detector.dart';
import '../detection/detector_tier.dart';
import '../detection/normalized_text.dart';
import '../entity.dart';
import '../resolver.dart';
import 'iban_detector.dart';
import 'nir_detector.dart';

/// Détecteur de secrets : clés d'API, jetons, clés privées, chaînes de
/// connexion avec mot de passe (spec : `agent/specs/P1-07-secrets.md`), et
/// mots de passe ou codes écrits derrière leur libellé (P2-1006).
///
/// Un secret n'est pas une donnée personnelle, mais le risque est le même :
/// un texte collé dans un LLM tiers (code, journal, configuration) contient
/// parfois une clé qui donne accès à un système, et l'envoyer est une fuite
/// irréversible. Tier `pattern` : **aucun de ces formats n'a de clé de
/// contrôle** que nous vérifions ; la confiance est celle d'un motif (préfixe
/// + longueur fixes), comme pour le téléphone et l'email.
///
/// **Sources des formats** (préfixes non revérifiés du jour auprès des
/// fournisseurs : leurs documentations n'étaient pas accessibles à l'auteur,
/// la liste exige un entretien) :
/// - GitHub : préfixes `ghp_`/`gho_`/`ghu_`/`ghs_`/`ghr_` (36 caractères) et
///   `github_pat_` (82) — règles du projet gitleaks, source secondaire ;
/// - AWS : identifiants d'accès `AKIA`/`ASIA`/`ABIA`/`ACCA` + 16 caractères
///   base32 — gitleaks ;
/// - Google : `AIza` + 35 — gitleaks ;
/// - Stripe : `sk_live_`/`rk_live_` — gitleaks ; les clés de test ne sont
///   volontairement pas couvertes ;
/// - Slack : `xox[abprs]-` — gitleaks ;
/// - Anthropic : `sk-ant-api03-…` — gitleaks ;
/// - OpenAI : marqueur `T3BlbkFJ` (« OpenAI » en base64) des clés récentes,
///   et ancien format `sk-` + 48 alphanumériques — gitleaks / usage courant ;
/// - PEM : `-----BEGIN … PRIVATE KEY-----`, RFC 7468.
///
/// Ajouts de P2-1079 (pages lues le 24 décembre 2026) :
/// - documentés par l'éditeur : Slack `xapp-`, `xwfp-`, `xoxe.…`
///   (docs.slack.dev), SID Twilio = deux lettres + 32 hexadécimaux
///   (twilio.com, « What is a SID » ; `SK` = clé d'API), Stripe clés
///   d'organisation `sk_org_live_` (docs.stripe.com/keys). Slack ne documente
///   ni longueur ni alphabet : un minimum est retenu ;
/// - **non confirmés chez l'éditeur** (usage courant, sources secondaires) :
///   Stripe `whsec_`, Square `sq0atp-`, `sq0csp-`, `EAAA`, Google `GOCSPX-`
///   et `ya29.`, adresse de webhook Slack.
/// Ajouts de P2-1460 (pages lues le 27 décembre 2026) :
/// - GitLab `glpat-` : préfixe documenté (docs.gitlab.com, « Token
///   overview ») ; longueur, alphabet et suffixe à points **non confirmés** ;
/// - SendGrid : longueur de 69 caractères documentée (support.sendgrid.com) ;
///   préfixe `SG.` et découpage 22 + 43 **non confirmés** ;
/// - jeton à trois parties (JWT, RFC 7519, non relu) : reconnu à ses deux
///   premières parties, qui se décodent en objets JSON.
///
/// P2-1461 : `Authorization: Basic` (RFC 7617, non relue) et les variables
/// `*_PASS`.
///
/// Les expressions ci-dessous sont **réécrites par nous** : la licence de
/// gitleaks n'a pas été lue sur le dépôt, aucun motif n'est recopié.
///
/// **Hors périmètre, volontairement** : détection par entropie (identifiants
/// de commit, hachages et UUID auraient le même aspect), clé ou jeton sans
/// préfixe ni libellé (la clé secrète AWS nue en est une), mot de passe écrit
/// **sans** libellé.
///
/// Pas de `DigitCompaction` : un secret est lu tel qu'il est écrit.
final class SecretDetector implements Detector {
  const SecretDetector();

  @override
  DetectorTier get tier => DetectorTier.pattern;

  @override
  String get name => 'secret';

  @override
  Future<List<DetectedEntity>> detect(NormalizedText text) async =>
      _detectSync(text.raw);

  /// Préfixe + longueur exacts.
  static const double _prefixConfidence = 0.95;

  /// Bloc PEM complet, de `BEGIN` à `END`.
  static const double _pemConfidence = 1.0;

  /// Bloc PEM sans ligne `END` (copie coupée) : masqué jusqu'à la fin du
  /// corps base64 plutôt que laissé en clair.
  static const double _pemTruncatedConfidence = 0.8;

  /// `utilisateur:motdepasse` d'une URL : forme moins discriminante.
  static const double _connectionConfidence = 0.7;

  /// Un secret ne commence ni ne finit au milieu d'un mot.
  static const String _before = r'(?<![A-Za-z0-9_])';
  static const String _after = r'(?![A-Za-z0-9_])';

  /// Clé Anthropic : `sk-ant-api03-` ou `sk-ant-admin01-` + au moins 20
  /// caractères (P2-425).
  ///
  /// Les clés émises font environ 95 caractères après le préfixe, mais la
  /// sonde sur #756 a montré qu'une clé de 46 caractères, copiée ou abrégée
  /// dans un message, échappait au minimum de 80 d'origine : un numéro de
  /// téléphone était alors détecté au milieu et le reste partait en clair.
  /// Le préfixe `sk-ant-api03-` est à lui seul très discriminant (aucun mot
  /// ni référence courante ne le contient) ; 20 caractères de l'alphabet de
  /// clé le distinguent d'un préfixe cité seul, d'un `…` ou d'un `xxxx` de
  /// documentation. Une clé tronquée à moins de 20 caractères reste lue en
  /// clair : elle n'est pas exploitable (voir `LIMITES.md`).
  ///
  /// Garde `_before` (rétablie à la reprise de P2-425, sonde sur #764) :
  /// `sk-ant-` ne commence pas au milieu d'un mot (`mask-ant-…`, `risk-ant-…`,
  /// `kiosk-ant-…` ne sont pas des clés ; le faux positif laissait un
  /// fragment du mot devant le jeton). Une lettre accentuée avant le préfixe
  /// (`clé` + clé) n'est pas dans la garde : la clé est masquée. Pas de garde
  /// `_after` : l'alphabet de la clé est glouton, les lettres collées après la
  /// clé sont absorbées (le masque couvre tout le mot, jamais moins).
  static final RegExp _anthropic =
      RegExp('${_before}sk-ant-(?:api|admin)[0-9]{2}-[A-Za-z0-9_\\-]{20,}');

  static final List<RegExp> _prefixed = [
    // GitHub : jetons classiques et à granularité fine.
    RegExp('${_before}gh[pousr]_[A-Za-z0-9]{36}$_after'),
    RegExp('${_before}github_pat_[A-Za-z0-9_]{82}$_after'),
    // AWS : identifiant d'accès (pas la clé secrète, sans préfixe).
    RegExp('$_before(?:AKIA|ASIA|ABIA|ACCA)[A-Z2-7]{16}$_after'),
    // Google.
    RegExp('${_before}AIza[A-Za-z0-9_\\-]{35}$_after'),
    // Stripe : clés de production uniquement.
    RegExp('$_before(?:sk|rk)_live_[A-Za-z0-9]{10,99}$_after'),
    // Slack.
    RegExp('${_before}xox[abprs]-[0-9]{8,}-[A-Za-z0-9\\-]{8,}$_after'),
    // P2-1079 : Stripe (organisation, secret de webhook).
    RegExp('${_before}sk_org_live_[A-Za-z0-9]{10,99}$_after'),
    RegExp('${_before}whsec_[A-Za-z0-9]{32,99}$_after'),
    // Slack : application, flux de travail, rotation, webhook.
    RegExp('$_before(?:xoxe\\.)?(?:xapp|xwfp)-[A-Za-z0-9\\-]{20,512}$_after'),
    RegExp('${_before}xoxe(?:\\.xox[bp])?-[0-9]-[A-Za-z0-9\\-]{20,512}$_after'),
    RegExp('https://hooks\\.slack\\.com/services/T[A-Z0-9]{6,20}'
        '/B[A-Z0-9]{6,20}/[A-Za-z0-9]{18,40}$_after'),
    // Twilio : clé d'API (le SID de compte, `AC…`, n'est pas un secret).
    RegExp('${_before}SK[0-9a-fA-F]{32}$_after'),
    // Square.
    RegExp('${_before}sq0atp-[A-Za-z0-9_\\-]{22}$_after'),
    RegExp('${_before}sq0csp-[A-Za-z0-9_\\-]{43}$_after'),
    RegExp('${_before}EAAA[A-Za-z0-9_\\-]{60}$_after'),
    // Google : secret client et jeton d'accès OAuth.
    RegExp('${_before}GOCSPX-[A-Za-z0-9_\\-]{28}$_after'),
    RegExp('${_before}ya29\\.[A-Za-z0-9_\\-]{30,2048}$_after'),
    // P2-1460 : GitLab (au besoin suivi de parties à points) et SendGrid.
    RegExp('${_before}glpat-[A-Za-z0-9_\\-]{20,512}'
        '(?:\\.[a-z0-9]{2,12}){0,2}$_after'),
    RegExp('${_before}SG\\.[A-Za-z0-9_\\-]{22}\\.[A-Za-z0-9_\\-]{43}$_after'),
    // Anthropic (voir [_anthropic]).
    _anthropic,
    // OpenAI : format récent (marqueur fixe), puis ancien format.
    RegExp('${_before}sk-(?:(?:proj|svcacct|admin)-)?'
        '[A-Za-z0-9_\\-]{20,512}T3BlbkFJ[A-Za-z0-9_\\-]{20,}$_after'),
    RegExp('${_before}sk-[A-Za-z0-9]{48}$_after'),
  ];

  /// Jeton à trois parties (P2-1460). Les deux premières commencent par `e`
  /// puis `w` à `z` : le base64 d'une accolade suivie d'un guillemet, d'un
  /// blanc ou d'un saut de ligne. La signature peut être vide (`alg: none`).
  ///
  /// La garde de tête exclut aussi `-` : une longue suite à tirets n'est ainsi
  /// parcourue qu'une fois (coût linéaire).
  static final RegExp _threeParts = RegExp(
    r'(?<![A-Za-z0-9_\-])(e[w-z][A-Za-z0-9_\-]{2,})\.'
    r'(e[w-z3][A-Za-z0-9_\-]+)\.[A-Za-z0-9_\-]*',
  );

  /// Vrai si [part], en base64 d'adresse web, se décode en objet JSON.
  static bool _isJsonObject(String part) {
    try {
      final bytes = base64Url.decode(base64Url.normalize(part));
      return jsonDecode(utf8.decode(bytes)) is Map;
    } on FormatException {
      return false;
    }
  }

  /// Bloc complet : le corps (≥ 64 caractères) peut contenir de vrais sauts
  /// de ligne ou des `\n` littéraux (JSON). Borné pour éviter tout
  /// retour arrière coûteux sur un texte volumineux.
  static final RegExp _pem = RegExp(
    r'-----BEGIN [A-Z ]*PRIVATE KEY-----[\s\S]{64,16384}?'
    r'-----END [A-Z ]*PRIVATE KEY-----',
  );

  /// Bloc sans `END` : entête + corps base64 (avec espaces, sauts de ligne
  /// et `\` des `\n` littéraux). Le plus long gagne dans `resolveOverlaps`.
  static final RegExp _pemTruncated = RegExp(
    r'-----BEGIN [A-Z ]*PRIVATE KEY-----[A-Za-z0-9+/=\s\\]{64,16384}',
  );

  /// `scheme://utilisateur:motdepasse@hôte` — le groupe 1 est masqué.
  /// Mot de passe obligatoire et non vide.
  static final RegExp _connection = RegExp(
    r'(?:postgres(?:ql)?|mysql|mariadb|mongodb(?:\+srv)?|rediss?|amqps?'
    r'|https?|ftp)://([^\s:/@]+:[^\s/@]+)@',
    caseSensitive: false,
  );

  /// Valeur derrière un libellé : indice de contexte, pas un format.
  static const double _labelConfidence = 0.75;

  /// Un blanc qui ne change pas de ligne (espaces insécables comprises).
  static const String _blank = r'[^\S\r\n]';

  /// Libellés fermés (décision 270). Pas de garde contre `_` devant :
  /// `DB_PASSWORD=` est la forme courante d'un fichier de configuration.
  static final RegExp _labelPattern = RegExp(
    '(?<![\\p{L}\\p{N}])(?:mot$_blank+de$_blank+passe|mdp|password|pwd'
    '|passphrase|code$_blank+pin|code$_blank+wi-?fi|cl[ée]$_blank+wi-?fi'
    '|digicode|code$_blank+d[\'’]acc[èe]s|cvv|pin'
    // P2-1079.
    '|cl[ée]$_blank+de$_blank+chiffrement'
    // P2-1264 : la clé d'un réseau (voir [_networkLabel]).
    '|cl[ée]$_blank+de$_blank+s[ée]curit[ée]'
    '(?:$_blank+(?:du$_blank+)?(?:r[ée]seau|wi-?fi))?'
    '|cl[ée]$_blank+(?:du$_blank+)?r[ée]seau(?:$_blank+wi-?fi)?'
    '|cl[ée]$_blank+du$_blank+wi-?fi|psk'
    // P2-1461 : `DB_PASS=`. Jamais « pass » seul (« pass sanitaire »).
    '|(?<=[\\p{L}\\p{N}]_)pass(?=["\']?$_blank*[=:]))(?![\\p{L}\\p{N}])',
    caseSensitive: false,
    unicode: true,
  );

  /// Libellés d'une clé de réseau (P2-1264). Une « clé de sécurité » est
  /// aussi un objet : quelle que soit la ponctuation, la valeur doit porter un
  /// chiffre ou un signe et compter [_networkMinLength] caractères.
  static final RegExp _networkLabel = RegExp(
    r'^(?:cl[ée].*(?:s[ée]curit[ée]|r[ée]seau|du\s+wi-?fi)|psk$)',
    unicode: true,
  );

  static const int _networkMinLength = 8;

  /// « wifi » seul (P2-1885) : lu derrière « : » ou « = » seulement, avec une
  /// valeur à chiffre ou à signe. Un débit, une plage, une norme, un protocole
  /// ou un état n'en est pas une.
  static final RegExp _wifiLabel = RegExp(
    r'(?<![\p{L}\p{N}])wi-?fi(?![\p{L}\p{N}])',
    caseSensitive: false,
    unicode: true,
  );

  static const int _wifiMinLength = 6;

  static final RegExp _emphase = RegExp(r'^[_*~`]+|[_*~`]+$');
  static final RegExp _wifiUsage = RegExp(
    r'^(?:\d{1,2}h\d{0,2}[/-]\d{1,2}(?:h\d{0,2})?|\d+(?:[.,]\d+)?\s?'
    r'(?:[GM]Hz|[GMK]b(?:ps|it/s)?|[GM]o)'
    r'|(?:19|20)\d\d[-/](?:19|20)\d\d|802\.11[a-z]{0,3}'
    r'|(?:WPA\d?|WEP)(?:[-_/][A-Z0-9]+)*|non[-_]\p{L}+)$',
    caseSensitive: false,
    unicode: true,
  );

  /// `:` ou `=`, précédé au besoin de quelques mots qui précisent le libellé
  /// (« Mot de passe de la session : … »). La liste est fermée : « Mot de
  /// passe oublié : cliquer ici » ne donne pas « cliquer ».
  static final RegExp _afterPunct = RegExp(
    '["\'*]{0,2}'
    '(?:$_blank*\\([^()\\r\\n]{1,30}\\)'
    '|$_blank+(?:wi-?fi|windows|session|compte|admin|administrateur'
    '|provisoire|temporaire|initial|actuel|nouveau|est$_blank+le$_blank+suivant'
    // P2-1079 : « de connexion », « est la suivante ».
    '|de$_blank+connexion|est$_blank+la$_blank+suivante|utilisée?'
    '|(?:du|des|de$_blank+la|au|à$_blank+la)$_blank+[\\p{L}\\p{N}_-]+'
    '|(?:de$_blank+l|à$_blank+l|d)[\'’][\\p{L}\\p{N}_-]+)){0,3}'
    '$_blank*(?:est$_blank*)?(?::|=>?)$_blank*',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _afterIs = RegExp(
    '$_blank+est$_blank+',
    caseSensitive: false,
  );

  static final RegExp _afterBlank = RegExp('$_blank+');

  /// « c'est », « temporaire », « provisoire » entre le libellé et la valeur
  /// (P2-1263) : sans eux, c'est ce mot qui était pris pour la valeur puis
  /// écarté faute de chiffre. La phrase continue souvent : lecture stricte.
  static final RegExp _afterTurn = RegExp(
    '(?:(?:$_blank+(?:temporaire|provisoire))?$_blank*,?$_blank*c[\'’]est'
    '(?![\\p{L}])|$_blank+(?:temporaire|provisoire)(?:$_blank+est)?)$_blank+',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _quoted = RegExp(
    '«$_blank*([^»\\r\\n]{1,128}?)$_blank*»|"([^"\\r\\n]{1,128})"'
    "|'([^'\\r\\n]{1,128})'|“([^”\\r\\n]{1,128})”",
  );

  /// Valeur citée qui porte son propre guillemet échappé (P2-1503) :
  /// `"Ab\"<1;x"`. Sans elle, la valeur s'arrêtait à ce guillemet et sa fin
  /// partait en clair. Les deux branches ne se recouvrent pas : pas de retour
  /// arrière, coût borné par la longueur.
  static final RegExp _escaped = RegExp(
    '(["\'\x60])((?:\\\\[^\\r\\n]|(?!\\1)[^\\\\\\r\\n]){1,512})\\1',
  );

  /// Étendue de la valeur citée ouverte en [start], sans ses guillemets, ou
  /// `null` si rien n'y est cité.
  static ({int start, int end})? _quotedValue(String raw, int start) {
    final escaped = _escapedValue(raw, start);
    if (escaped != null) return escaped;
    final m = _quoted.matchAsPrefix(raw, start);
    if (m == null) return null;
    final inner = m.group(1) ?? m.group(2) ?? m.group(3) ?? m.group(4)!;
    final at = start + m.group(0)!.indexOf(inner);
    return (start: at, end: at + inner.length);
  }

  /// Comme [_quotedValue], seulement pour une valeur qui échappe son propre
  /// guillemet : tout le reste se lit comme avant.
  static ({int start, int end})? _escapedValue(String raw, int start) {
    final m = _escaped.matchAsPrefix(raw, start);
    if (m == null || !m.group(2)!.contains('\\${m.group(1)}')) return null;
    return (start: start + 1, end: m.end - 1);
  }

  static final RegExp _token = RegExp(r'\S{1,128}');

  /// Fin d'une valeur dans `pwd=…;Server=…` ou `?password=…&page=2`.
  static final RegExp _nextParameter = RegExp(r'[;&][A-Za-z_][\w ]{0,30}=');

  /// Groupes qui prolongent un code à chiffres (« 45 21 77 »).
  static final RegExp _digitGroup =
      RegExp('$_blank\\d{1,4}(?![\\p{L}\\p{N}]|[/.:-]\\d)', unicode: true);

  /// Chiffres dictés (« six neuf six zéro ») : un code lu à voix haute se
  /// masque en entier, pas son seul premier mot.
  static const String _numberWord =
      r'(?:z[ée]ro|une?|deux|trois|quatre|cinq|six|sept|huit|neuf|dix|onze'
      r'|douze|treize|quatorze|quinze|seize|vingts?|trente|quarante'
      r'|cinquante|soixante|cents?)(?:-(?:et-)?[a-zé]+)*(?![\p{L}\p{N}-])';

  static final RegExp _spelledNumber =
      RegExp(_numberWord, caseSensitive: false, unicode: true);

  static final RegExp _spelledGroup =
      RegExp('$_blank+$_numberWord', caseSensitive: false, unicode: true);

  /// « Marie Durand », « DURAND, Marie », « Mme Durand » : la forme d'un nom
  /// de personne. Lu comme secret, le premier mot privait le détecteur de noms
  /// du nom entier, et un dossier ne retenait plus le patronyme : il repartait
  /// en clair dans les pièces suivantes (complément de P2-1006). La valeur est
  /// laissée au détecteur de noms.
  static final RegExp _personName = RegExp(
    '(?:(?:M\\.|Mr|Mme|Mlle|Monsieur|Madame|Dr)(?![\\p{L}\\p{N}])'
    '|\\p{Lu}[\\p{L}\'’-]*(?:$_blank*,)?$_blank+'
    '(?:(?:et|ET|[Dd]e|[Dd]u|[Dd]es|[Ll]e|[Ll]a|[Vv]an|[Vv]on|[Bb]en|[Ee]l'
    '|DE|DU|LE|LA|VAN|VON|BEN|EL)$_blank+|[Dd][\'’])*'
    '\\p{Lu}[\\p{L}\'’-]*(?![\\p{L}\\p{N}]))',
    unicode: true,
  );

  /// « marie durand » : deux mots en minuscules qui ferment le segment ont la
  /// forme d'un nom tapé sans majuscules, que le détecteur de noms sait lire.
  static final RegExp _lowerName = RegExp(
    '\\p{Ll}[\\p{Ll}\'’-]*$_blank+\\p{Ll}[\\p{Ll}\'’-]*'
    '(?=$_blank*(?:\$|[.,;:!?)»"\r\n]))',
    unicode: true,
  );

  static final RegExp _unit = RegExp(
    '$_blank+(?:caract[èe]res?|chiffres?|lettres?|essais?|tentatives?|fois'
    '|jours?|mois|ans?|heures?|minutes?|secondes?|m[èe]tres?)(?![\\p{L}])',
    caseSensitive: false,
    unicode: true,
  );

  /// Ce qui suit « : » sans être une valeur : mots outils et états d'un mot de
  /// passe. Liste fermée, car un mot de passe peut être un mot ordinaire.
  static const Set<String> _notAValue = {
    'à', 'a', 'de', 'du', 'des', 'le', 'la', 'les', 'un', 'une', 'en', 'au', //
    'aux', 'ne', 'non', 'oui', 'pas', 'plus', 'voir', 'cf', 'vide', 'néant',
    'aucun', 'aucune', 'inconnu', 'inconnue', 'oublié', 'oubliée', 'expiré',
    'expirée', 'changé', 'changée', 'modifié', 'modifiée', 'réinitialisé',
    'réinitialisée', 'réinitialisation', 'envoyé', 'envoyée', 'transmis',
    'transmise', 'communiqué', 'communiquée', 'demander', 'demandez',
    'changer', 'changez', 'renouveler', 'saisir', 'saisissez', 'définir',
    'choisir', 'choisissez', 'créer', 'contacter', 'confidentiel',
    'confidentielle', 'masqué', 'identique', 'inchangé', 'obligatoire',
    'requis', 'personnel', 'merci', 'il', 'elle', 'on', 'vous', 'ils', 'nous',
    'je', 'ce', 'cette', 'celui', 'se', 'son', 'sa', 'votre', 'notre', 'leur',
    'ton', 'mon', 'doit', 'minimum', 'null', 'none', 'true', 'false',
    'undefined', 'string', 'nil', 'todo', 'tbd', 'nc', 'ras',
  };

  static final RegExp _trailing = RegExp(r'[.,;:]');
  static final RegExp _sentenceEnd = RegExp(r'[!?…]+$');
  static final RegExp _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);
  static final RegExp _digit = RegExp(r'\d');
  static final RegExp _onlyDigits = RegExp(r'^\d+$');
  static final RegExp _sign = RegExp(r'[!@#$%^&*+=_~|<>{}\[\]\\£€§µ¤?]');

  /// Valeur masquée ailleurs, variable, ou jeton déjà posé.
  static final RegExp _placeholder = RegExp(
    r'^(?:[*•●xX.·…_\-]+|<[^>]*>|\$\{[^}]*\}|\$\([^)]*\)|\$[A-Z_][A-Z0-9_]*'
    r'|\[[A-Z_]+\d*\])$',
  );

  /// Élision (« l’équipe »), date, heure, rang, numéro, adresse web.
  static final RegExp _ordinary = RegExp(
    r'^(?:(?:[ldncsjmt]|qu)[’\x27]\p{L}+'
    r'|(?:0?[1-9]|[12]\d|3[01])/(?:0?[1-9]|1[0-2])(?:/(?:19|20)?\d\d)?'
    r'|(?:0?[1-9]|[12]\d|3[01])[.\-](?:0?[1-9]|1[0-2])[.\-](?:19|20)\d\d'
    r'|\d{1,2}h\d{0,2}|\d+(?:er|re|e|ème)|n°\d*|\d+\s?%|https?://.*)$',
    caseSensitive: false,
    unicode: true,
  );

  /// Valeurs écrites derrière un libellé de mot de passe ou de code.
  ///
  /// Avec « : » ou « = », tout ce qui n'est pas un mot de [_notAValue] est
  /// lu comme la valeur. Avec « est » ou un simple blanc, la phrase continue
  /// le plus souvent : la valeur doit alors porter un chiffre ou un signe.
  static void _detectLabelled(
    String raw,
    void Function(int start, int end, double confidence) add, [
    RegExp? libelles,
  ]) {
    final wifi = libelles == _wifiLabel;
    for (final label in (libelles ?? _labelPattern).allMatches(raw)) {
      final word = label.group(0)!.toLowerCase();
      // « PIN » seul seulement en capitales : « pin » est un arbre.
      if (word == 'pin' &&
          (label.group(0) != 'PIN' ||
              raw.startsWith(
                  'LE ', label.start - 3 < 0 ? 0 : label.start - 3))) {
        continue;
      }
      // `psk` se lit dans une configuration : `psk=` et rien d'autre
      // (« WPA2-PSK : AES-CCMP » nomme un protocole).
      if (word == 'psk' && _assigns.matchAsPrefix(raw, label.end) == null) {
        continue;
      }
      final network = _networkLabel.hasMatch(word);
      // P2-1461 : « render_pass: shadow » n'est pas un mot de passe. Hors
      // `=`, la valeur d'un `_pass` doit porter un chiffre ou un signe.
      var strict =
          word == 'pass' && _assigns.matchAsPrefix(raw, label.end) == null;
      var separator = _afterPunct.matchAsPrefix(raw, label.end);
      if (separator == null) {
        if (wifi) continue;
        strict = true;
        separator = _afterTurn.matchAsPrefix(raw, label.end) ??
            _afterIs.matchAsPrefix(raw, label.end) ??
            _afterBlank.matchAsPrefix(raw, label.end);
      }
      if (separator == null) continue;

      var start = separator.end;
      int end;
      final quoted = _quotedValue(raw, start);
      if (quoted != null) {
        start = quoted.start;
        end = quoted.end;
      } else {
        final token = _token.matchAsPrefix(raw, start);
        if (token == null) continue;
        end = _trimEnd(raw, start, token.end);
      }
      if (end <= start) continue;
      var value = raw.substring(start, end);
      final first = quoted == null ? value : value.split(' ').first;

      if (_placeholder.hasMatch(value) ||
          !_letterOrDigit.hasMatch(value) && !_sign.hasMatch(value) ||
          _ordinary.hasMatch(first) ||
          _notAValue
              .contains(first.toLowerCase().replaceFirst(_sentenceEnd, ''))) {
        continue;
      }
      // `PWD` est aussi le répertoire courant d'un terminal.
      if (word == 'pwd' && (value.startsWith('/') || value.startsWith('~'))) {
        continue;
      }
      final digits = _onlyDigits.hasMatch(value);
      if (quoted == null) {
        if (digits) {
          var group = _digitGroup.matchAsPrefix(raw, end);
          while (group != null && _unit.matchAsPrefix(raw, group.end) == null) {
            end = group.end;
            group = _digitGroup.matchAsPrefix(raw, end);
          }
        }
      }
      if (quoted == null && _spelledNumber.matchAsPrefix(raw, start) != null) {
        var group = _spelledGroup.matchAsPrefix(raw, end);
        while (group != null) {
          end = group.end;
          group = _spelledGroup.matchAsPrefix(raw, end);
        }
      }
      // « 45 21 » compte quatre chiffres : la longueur se lit après les groupes.
      value = raw.substring(start, end);
      if (value.length < 3) continue;
      if ((digits || _digit.hasMatch(first)) &&
          _unit.matchAsPrefix(raw, start + first.length) != null) {
        continue;
      }
      // Sans chiffre ni signe, ce qui a la forme d'un nom en est peut-être un.
      final shape = value.replaceFirst(_sentenceEnd, '');
      if (!_digit.hasMatch(shape) &&
          !_sign.hasMatch(shape) &&
          (_personName.matchAsPrefix(raw, start) != null ||
              _lowerName.matchAsPrefix(raw, start) != null)) {
        continue;
      }
      if (network && value.length < _networkMinLength) continue;
      if (wifi) {
        // L'italique et le gras ne sont pas des signes (#1671) :
        // « __obligatoire__ » reste un mot.
        final body =
            value.replaceFirst(_sentenceEnd, '').replaceAll(_emphase, '');
        if (body.length < _wifiMinLength ||
            _wifiUsage.hasMatch(body) ||
            !_digit.hasMatch(body) && !_sign.hasMatch(body)) {
          continue;
        }
      }
      if (strict || network) {
        final body = value.replaceFirst(_sentenceEnd, '');
        if (!_digit.hasMatch(body) && !_sign.hasMatch(body)) continue;
        // « mot de passe (8 » n'ouvre pas une valeur.
        if (value.startsWith('(')) continue;
        if (value.length < (digits && word != 'pin' ? 3 : 4)) continue;
      } else if (quoted == null && word == 'passphrase') {
        // Une phrase secrète contient des blancs : jusqu'à la ponctuation.
        // Borné : le reste du texte n'est pas recopié à chaque libellé.
        final rest = raw.substring(end, min(end + 200, raw.length));
        var length = _passphraseEnd.firstMatch(rest)?.start ?? rest.length;
        // Ni au-delà du libellé suivant : deux valeurs ne se recouvrent pas.
        final next = _labelPattern.firstMatch(rest);
        if (next != null && next.start < length) length = next.start;
        end = _trimEnd(raw, start, end + length);
      }
      add(start, end, _labelConfidence);
    }
  }

  static final RegExp _assigns = RegExp('$_blank*=');

  /// Étendues des valeurs écrites derrière « wifi : » (P2-1885). À part de
  /// [detect] : la façade ne les ajoute qu'aux passages qu'aucune autre
  /// lecture ne couvre, pour qu'un courriel, un téléphone ou un nom écrit là
  /// garde son type et reste appris par le dossier.
  static List<({int start, int end})> valeursWifi(String raw) {
    final out = <({int start, int end})>[];
    _detectLabelled(
      raw,
      (start, end, _) => out.add((start: start, end: end)),
      _wifiLabel,
    );
    return out;
  }

  /// `<add key="Mdp" value="X" />` (P2-1264) : le nom de la clé **finit** par
  /// `mdp`, `password` ou `pwd` (« PasswordPolicy » n'en est pas une) et
  /// `value` porte le mot de passe.
  static final RegExp _attribute = RegExp(
    '(?<![\\p{L}\\p{N}])(?:key|name)$_blank*=$_blank*(["\'])'
    '[\\w.:-]{0,60}(?:mdp|password|pwd)\\1'
    '\\s{1,20}value$_blank*=$_blank*(?:"(?<double>[^"\\r\\n]{8,128})"'
    "|'(?<single>[^'\\r\\n]{8,128})')",
    caseSensitive: false,
    unicode: true,
  );

  static void _detectAttributes(
    String raw,
    void Function(int start, int end, double confidence) add,
  ) {
    for (final m in _attribute.allMatches(raw)) {
      final value = m.namedGroup('double') ?? m.namedGroup('single')!;
      if (_placeholder.hasMatch(value) ||
          _ordinary.hasMatch(value) ||
          _notAValue.contains(value.toLowerCase())) {
        continue;
      }
      // La valeur ferme la correspondance, avant son guillemet.
      add(m.end - 1 - value.length, m.end - 1, _labelConfidence);
    }
  }

  /// « Identifiants de la borne : accueil / X » (P2-1263) : le mot de passe
  /// est la seconde moitié. Six mots au plus entre le libellé et « : », un
  /// compte sans blanc, puis « / ».
  static final RegExp _account = RegExp(
    '(?<![\\p{L}\\p{N}])identifiants?'
    '(?:$_blank*[/&]?$_blank*[\\p{L}\'’-]{1,20}){0,6}?'
    '$_blank*[:=]$_blank*(?<compte>[^\\s/:]{1,64})$_blank*/$_blank*',
    caseSensitive: false,
    unicode: true,
  );

  static void _detectAccounts(
    String raw,
    void Function(int start, int end, double confidence) add,
  ) {
    for (final label in _account.allMatches(raw)) {
      // Un compte a une lettre : « 80012345 / 4512873 » sont deux numéros.
      final account = label.namedGroup('compte')!;
      if (!_letter.hasMatch(account) ||
          _notAValue.contains(account.toLowerCase())) {
        continue;
      }
      var start = label.end;
      int end;
      final quoted = _quotedValue(raw, start);
      if (quoted != null) {
        start = quoted.start;
        end = quoted.end;
      } else {
        final token = _token.matchAsPrefix(raw, start);
        if (token == null) continue;
        end = _trimEnd(raw, start, token.end);
      }
      if (end - start < 4) continue;
      final value = raw.substring(start, end);
      final body = value.replaceFirst(_sentenceEnd, '');
      // Comme derrière « c'est » : un chiffre ou un signe, ni date ni heure.
      if (!_digit.hasMatch(body) && !_sign.hasMatch(body) ||
          _ordinary.hasMatch(value) ||
          _placeholder.hasMatch(value)) {
        continue;
      }
      add(start, end, _labelConfidence);
    }
  }

  /// Libellés d'un code de carte bancaire ou d'un code PIN (P2-1049,
  /// décision 281). « code de sécurité » seul n'en est pas un (porte,
  /// protocole) : il doit nommer la carte. L'anglais « security code » est
  /// lu (P2-1071) et admet, comme un PIN, jusqu'à huit chiffres.
  static final RegExp _cardLabel = RegExp(
    '(?<![\\p{L}\\p{N}])(?:(?<pin>pin(?:$_blank+|[_-])?code'
    '|security(?:$_blank+|[_-])?code'
    '|(?:code$_blank+|account[_-]?)?pin)'
    '|cvv2?|cvc2?|cryptogramme(?:$_blank+visuel)?|credit[_-]?card[_-]?security'
    '[_-]?code|code$_blank+de$_blank+s[ée]curit[ée]$_blank+(?:de$_blank+)?'
    '(?:la|ma|sa|votre|cette)$_blank+carte(?:$_blank+bancaire)?)'
    '(?![\\p{L}\\p{N}])',
    caseSensitive: false,
    unicode: true,
  );

  /// Trois ou quatre chiffres (huit au plus pour un PIN), rien de collé : ni
  /// une date, ni une heure, ni un montant.
  static final RegExp _cardDigits = RegExp(
    '\\d{3,8}(?![\\p{L}\\p{N}]|[/.:,-]\\d|$_blank?[%€])',
    unicode: true,
  );

  /// Une seule ouverture de guillemet entre le séparateur et les chiffres.
  static final RegExp _openingQuote = RegExp('(?:["\'“]|«$_blank*)?');

  static final RegExp _afterTag = RegExp('>$_blank*');

  /// « Code PIN de Mme X : » (P2-1071) : « de », « du » ou « pour », une
  /// civilité au besoin, quatre mots au plus, puis « : » ou « = » exigé. Sans
  /// ce signe, la phrase continue et rien n'est lu. Seuls les chiffres sont
  /// masqués : le nom reste au détecteur de noms. Un mot fini par un point
  /// n'est admis que pour une initiale, pour ne pas traverser une phrase.
  static final RegExp _ofSomeone = RegExp(
    '(?:$_blank+(?:de|du|pour)$_blank+|$_blank+d[\'’])'
    '(?:(?:M\\.|Mme|Mlle|Mr|Dr|Monsieur|Madame)(?!\\p{L})$_blank*)?'
    '(?:\\p{L}\\.|\\p{L}[\\p{L}\'’-]*)'
    '(?:$_blank+(?:\\p{L}\\.|\\p{L}[\\p{L}\'’-]*)){0,3}'
    '$_blank*(?::|=>?)$_blank*',
    caseSensitive: false,
    unicode: true,
  );

  static void _detectCardCodes(
    String raw,
    void Function(int start, int end, double confidence) add,
  ) {
    for (final label in _cardLabel.allMatches(raw)) {
      // « pin » seul est un arbre : en capitales seulement, comme plus haut.
      if (label.group(0)!.toLowerCase() == 'pin' &&
          (label.group(0) != 'PIN' ||
              raw.startsWith(
                  'LE ', label.start - 3 < 0 ? 0 : label.start - 3))) {
        continue;
      }
      // « > » ferme la balise d'un champ : « <cvv>993</cvv> ».
      final separator = _afterPunct.matchAsPrefix(raw, label.end) ??
          _ofSomeone.matchAsPrefix(raw, label.end) ??
          _afterTag.matchAsPrefix(raw, label.end) ??
          _afterIs.matchAsPrefix(raw, label.end) ??
          _afterBlank.matchAsPrefix(raw, label.end);
      if (separator == null) continue;
      final start = _openingQuote.matchAsPrefix(raw, separator.end)!.end;
      final digits = _cardDigits.matchAsPrefix(raw, start);
      if (digits == null) continue;
      final length = digits.end - start;
      if (length > (label.namedGroup('pin') == null ? 4 : 8)) continue;
      if (_unit.matchAsPrefix(raw, digits.end) != null) continue;
      add(start, digits.end, _labelConfidence);
    }
  }

  /// Codes d'accès d'un lieu (P2-1262) : ils ouvrent des portes. « code » doit
  /// nommer le lieu (porte, portail, entrée, alarme, coffre, interphone) :
  /// « code » seul reste lisible (diagnostic, postal, produit).
  static final RegExp _placeCode = RegExp(
    '(?<![\\p{L}\\p{N}])codes?$_blank+'
    '(?:(?:de$_blank+la|de$_blank+l[\'’]|du|d[\'’]|des)$_blank*)?'
    '(?:porte|portail|entr[ée]e|alarme|coffre(?:-fort)?|interphone'
    '|bo[iî]te$_blank+[àa]$_blank+cl(?:[ée]|ef)s?)(?![\\p{L}\\p{N}])'
    // « de la pharmacie », « d'entrée », « principale ».
    '(?:$_blank+(?:(?:de$_blank+la|de$_blank+l[\'’]|du|d[\'’]|des|de)'
    '$_blank*\\p{L}{2,20}|principale?|arri[èe]re|c[ôo]t[ée]$_blank+\\p{L}{2,20})'
    '){0,2}'
    // « Code alarme nuit : » : un mot ou deux, seulement devant « : ».
    '(?:(?:$_blank+\\p{L}{2,20}){1,2}(?=$_blank*[:=]))?'
    // « Code porte 214 : 4512 » : le premier nombre est le numéro de la porte.
    '(?:$_blank+(?:n[°º]$_blank*)?\\d{1,4}(?=$_blank*:))?'
    '$_blank*(?:,$_blank*(?=c[\'’]est))?'
    '(?:(?:est|c[\'’]est|:|=)$_blank*){0,2}(?:le$_blank+)?',
    caseSensitive: false,
    unicode: true,
  );

  /// La boîte à clés nommée sans « code » : quelques mots, puis ce qui
  /// désigne le code (« : », « avec le »). « La boîte à clés de la chambre
  /// 214 » n'en a pas.
  static final RegExp _keyBox = RegExp(
    '(?<![\\p{L}\\p{N}])bo[iî]te$_blank+[àa]$_blank+cl(?:[ée]|ef)s?'
    '(?![\\p{L}\\p{N}])'
    '(?:(?:$_blank+[\\p{L}\'’()]{1,20}){0,5}?'
    '$_blank*(?::|=|(?<![\\p{L}])(?:avec|est|c[\'’]est|code)(?![\\p{L}]))'
    '$_blank*(?:le$_blank+)?|$_blank+)',
    caseSensitive: false,
    unicode: true,
  );

  /// Trois à huit chiffres, au plus une lettre devant ou derrière, les signes
  /// d'un clavier. Ni une date, ni une heure, ni un montant. Aussi une lettre
  /// de clavier (A à D) entre deux groupes, « 48B12 » (P2-1885).
  static final RegExp _placeDigits = RegExp(
    '[#*]?(?:\\d{1,4}[A-Da-d]\\d{1,4}|[A-Za-z]\\d{3,8}|\\d{3,8}[A-Za-z]?|\\d{2}(?:$_blank\\d{2}){1,3})'
    '[#*]?(?![\\p{L}\\p{N}]|[/.:,-]\\d|$_blank?[%€])',
    unicode: true,
  );

  static void _detectPlaceCodes(
    String raw,
    void Function(int start, int end, double confidence) add,
  ) {
    for (final pattern in [_placeCode, _keyBox]) {
      for (final label in pattern.allMatches(raw)) {
        final start = _openingQuote.matchAsPrefix(raw, label.end)!.end;
        final code = _placeDigits.matchAsPrefix(raw, start);
        if (code == null) continue;
        if (_unit.matchAsPrefix(raw, code.end) != null) continue;
        add(start, code.end, _labelConfidence);
      }
    }
  }

  static final RegExp _passphraseEnd = RegExp(r'[.;,](?=\s|$)|[\r\n|]');

  /// Retire la ponctuation de la phrase et les fermants qui ne ferment rien
  /// dans la valeur. « ! » et « ? » restent : ils finissent souvent un mot de
  /// passe.
  static int _trimEnd(String raw, int start, int end) {
    final next = _nextParameter.firstMatch(raw.substring(start, end));
    if (next != null && next.start > 0) end = start + next.start;
    const pairs = {')': '(', ']': '[', '}': '{', '>': '<'};
    while (end > start) {
      final last = raw[end - 1];
      final opener = pairs[last];
      final closes = opener != null
          ? !raw.substring(start, end - 1).contains(opener)
          : '»"”\'’'.contains(last) || last.trim().isEmpty;
      if (!closes && !_trailing.hasMatch(last)) break;
      end--;
    }
    return end;
  }

  /// Libellés de clés et de jetons (P2-1014, décision 271), y compris dans un
  /// nom de variable ou de champ : `access_token`, `clientSecret`,
  /// `AWS_SECRET_ACCESS_KEY`.
  static final RegExp _keyLabel = RegExp(
    '(?<![\\p{L}\\p{N}])(?:(?:access|refresh|auth|client|id|session|api)[_-]?)?'
    '(?:api(?:[_-]|$_blank)?key|cl[ée]$_blank+(?:d[\'’])?api|token|jeton|secret'
    '|bearer)(?:[_-]?(?:access[_-]?)?key(?:[_-]?base)?)?(?![\\p{L}\\p{N}])',
    caseSensitive: false,
    unicode: true,
  );

  /// Entre un libellé de clé et sa valeur : quelques précisions fermées, puis
  /// « : », « = », « => », « > » (balise), « est » ou un simple blanc. La
  /// valeur est assez longue et mêlée pour se passer de ponctuation.
  static final RegExp _keySeparator = RegExp(
    '["\'\\]\x60*]{0,3}'
    // P2-1079 : le guillemet fermant d'un libellé cité (« « API Key » »).
    '(?:$_blank*»)?'
    '(?:$_blank+(?:secr[eè]te?|priv[ée]e?|session|compte|provisoire|temporaire'
    '|actuel|nouveau|access|refresh|bearer|utilisée?|désigne'
    '|(?:du|des|de$_blank+la|au|à$_blank+la|de)$_blank+[\\p{L}\\p{N}_-]+'
    '|(?:de$_blank+l|à$_blank+l|d)[\'’][\\p{L}\\p{N}_-]+)){0,3}'
    '(?:$_blank*(?:est$_blank*)?(?::=|=>|[:=>])|$_blank+est(?=$_blank)'
    '|(?=$_blank))'
    '$_blank*(?:bearer$_blank+)?(?:["\'\x60“]|«$_blank*)?',
    caseSensitive: false,
    unicode: true,
  );

  /// Valeur d'une clé : tout jusqu'au blanc ou à un fermant. Bornée pour que
  /// le coût reste proportionnel au texte.
  static final RegExp _keyValue = RegExp(r'[^\s"<»”\x60]{1,4096}');

  static const int _keyMinLength = 16;
  static final RegExp _letter = RegExp(r'\p{L}', unicode: true);
  static final RegExp _webAddress = RegExp(r'^https?://', caseSensitive: false);

  /// Volontairement **plus étroit** que le détecteur de courriels : au moindre
  /// doute (« Abc!123@hote.fr »), la valeur reste un secret.
  static final RegExp _emailAlone = RegExp(
    r'^[A-Za-z0-9_%+-][A-Za-z0-9._%+-]{0,63}@'
    r'(?:[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.){1,8}[A-Za-z]{2,24}$',
  );

  /// Le type d'une [value] lue derrière un libellé de clé (P2-1032) : celui de
  /// la donnée personnelle qu'elle est **en entier**, qui revient alors à la
  /// restauration, sinon `secret`. Seul le type change, jamais l'étendue : une
  /// valeur masquée le reste, même faite de mots. Les noms ne sont pas reconnus
  /// ici, leur détecteur n'est pas dans ce paquet.
  static EntityType _keyType(String value) {
    if (_emailAlone.hasMatch(value)) return EntityType.email;
    bool covers(List<DetectedEntity> found, EntityType type) => found
        .any((e) => e.type == type && e.start == 0 && e.end == value.length);
    if (covers(const IbanDetector().detect(value), EntityType.iban)) {
      return EntityType.iban;
    }
    if (covers(const NirDetector().detect(value), EntityType.nir)) {
      return EntityType.nir;
    }
    return EntityType.secret;
  }

  /// Clés et jetons sans préfixe connu : au moins [_keyMinLength] caractères,
  /// une lettre **et** un chiffre, et seulement derrière un libellé. Sans
  /// libellé, un UUID ou une empreinte de commit a le même aspect : rien n'est
  /// lu.
  static void _detectKeys(
    String raw,
    void Function(int start, int end, double confidence, [EntityType type]) add,
  ) {
    // Jusqu'où une valeur a déjà été jugée : un libellé qui y retombe n'a rien
    // de plus à y trouver, et le texte n'est pas relu à chaque libellé.
    var judged = 0;
    for (final label in _keyLabel.allMatches(raw)) {
      final separator = _keySeparator.matchAsPrefix(raw, label.end);
      if (separator == null) continue;
      final start = separator.end;
      if (start < judged) continue;
      final token = _keyValue.matchAsPrefix(raw, start);
      if (token == null) continue;
      // P2-1503 : arrêtée à son propre guillemet échappé, la clé continue.
      final escaped = start > 0 ? _escapedValue(raw, start - 1) : null;
      final end = escaped?.end ?? _trimEnd(raw, start, token.end);
      final value = raw.substring(start, end);
      if (value.length < _keyMinLength ||
          !_digit.hasMatch(value) ||
          !_letter.hasMatch(value)) {
        judged = end;
        continue;
      }
      if (_placeholder.hasMatch(value) || _webAddress.hasMatch(value)) {
        continue;
      }
      judged = end;
      add(start, end, _labelConfidence, _keyType(value));
    }
  }

  /// `Authorization: Basic <base64>` (P2-1461), aussi `Proxy-Authorization`.
  /// Le groupe 1 n'est masqué que s'il se décode en `utilisateur:motdepasse`.
  static final RegExp _basic = RegExp(
    'authorization["\']?$_blank{0,8}[:=]$_blank{0,8}["\']?basic'
    '$_blank{1,8}([A-Za-z0-9+/_-]{4,4096}={0,2})',
    caseSensitive: false,
  );

  /// Vrai si [value], en base64, donne du texte UTF-8 sans caractère de
  /// contrôle et avec « : » (RFC 7617). Un mot ordinaire derrière « Basic »
  /// n'y répond pas.
  static bool _isCredentials(String value) {
    try {
      final decoded = utf8.decode(base64.decode(base64.normalize(value)));
      return decoded.contains(':') && !decoded.codeUnits.any((c) => c < 0x20);
    } on FormatException {
      return false;
    }
  }

  static List<DetectedEntity> _detectSync(String raw) {
    final results = <DetectedEntity>[];

    void add(int start, int end, double confidence,
            [EntityType type = EntityType.secret]) =>
        results.add(
          DetectedEntity(
            type: type,
            start: start,
            end: end,
            value: raw.substring(start, end),
            confidence: confidence,
          ),
        );

    for (final pattern in _prefixed) {
      for (final m in pattern.allMatches(raw)) {
        add(m.start, m.end, _prefixConfidence);
      }
    }
    for (final m in _threeParts.allMatches(raw)) {
      if (_isJsonObject(m.group(1)!) && _isJsonObject(m.group(2)!)) {
        add(m.start, m.end, _prefixConfidence);
      }
    }
    for (final m in _pem.allMatches(raw)) {
      add(m.start, m.end, _pemConfidence);
    }
    for (final m in _pemTruncated.allMatches(raw)) {
      add(m.start, m.end, _pemTruncatedConfidence);
    }
    for (final m in _connection.allMatches(raw)) {
      // Le groupe 1 suit immédiatement « :// ».
      final userinfo = m.group(1)!;
      final start = m.start + m.group(0)!.indexOf('://') + 3;
      add(start, start + userinfo.length, _connectionConfidence);
    }

    for (final m in _basic.allMatches(raw)) {
      final value = m.group(1)!;
      if (_isCredentials(value)) {
        add(m.end - value.length, m.end, _labelConfidence);
      }
    }
    _detectLabelled(raw, add);
    _detectAccounts(raw, add);
    _detectAttributes(raw, add);
    _detectCardCodes(raw, add);
    _detectPlaceCodes(raw, add);
    _detectKeys(raw, add);

    // Le PEM tronqué recouvre un PEM complet : garder le plus long, comme
    // le fait le moteur, pour qu'un même détecteur ne renvoie pas deux
    // entités qui se chevauchent.
    return resolveOverlaps(results);
  }
}
