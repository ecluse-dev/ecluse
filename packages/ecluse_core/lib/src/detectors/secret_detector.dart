import 'dart:math' show min;

import '../detection/detector.dart';
import '../detection/detector_tier.dart';
import '../detection/normalized_text.dart';
import '../entity.dart';
import '../resolver.dart';
import 'iban_detector.dart';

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
    // Anthropic (voir [_anthropic]).
    _anthropic,
    // OpenAI : format récent (marqueur fixe), puis ancien format.
    RegExp('${_before}sk-(?:(?:proj|svcacct|admin)-)?'
        '[A-Za-z0-9_\\-]{20,512}T3BlbkFJ[A-Za-z0-9_\\-]{20,}$_after'),
    RegExp('${_before}sk-[A-Za-z0-9]{48}$_after'),
  ];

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
    '|digicode|code$_blank+d[\'’]acc[èe]s|cvv|pin)(?![\\p{L}\\p{N}])',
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

  static final RegExp _quoted = RegExp(
    '«$_blank*([^»\\r\\n]{1,128}?)$_blank*»|"([^"\\r\\n]{1,128})"'
    "|'([^'\\r\\n]{1,128})'|“([^”\\r\\n]{1,128})”",
  );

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
    void Function(int start, int end, double confidence) add,
  ) {
    for (final label in _labelPattern.allMatches(raw)) {
      final word = label.group(0)!.toLowerCase();
      // « PIN » seul seulement en capitales : « pin » est un arbre.
      if (word == 'pin' &&
          (label.group(0) != 'PIN' ||
              raw.startsWith(
                  'LE ', label.start - 3 < 0 ? 0 : label.start - 3))) {
        continue;
      }
      var strict = false;
      var separator = _afterPunct.matchAsPrefix(raw, label.end);
      if (separator == null) {
        strict = true;
        separator = _afterIs.matchAsPrefix(raw, label.end) ??
            _afterBlank.matchAsPrefix(raw, label.end);
      }
      if (separator == null) continue;

      var start = separator.end;
      int end;
      final quoted = _quoted.matchAsPrefix(raw, start);
      if (quoted != null) {
        final inner = quoted.group(1) ??
            quoted.group(2) ??
            quoted.group(3) ??
            quoted.group(4)!;
        start += quoted.group(0)!.indexOf(inner);
        end = start + inner.length;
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
      if (strict) {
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
    '(?:$_blank+(?:secr[eè]te?|priv[ée]e?|session|compte|provisoire|temporaire'
    '|actuel|nouveau|access|refresh|bearer'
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

  /// Une partie de l'adresse électronique ou de l'IBAN qui suit un libellé de
  /// clé. Volontairement **plus étroits** que les détecteurs qui les
  /// reprendront : un doute laisse la valeur au secret.
  static final RegExp _emailAlone = RegExp(
    r'^[A-Za-z0-9_%+-][A-Za-z0-9._%+-]{0,63}@'
    r'(?:[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.){1,8}[A-Za-z]{2,24}$',
  );

  static final RegExp _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  /// Ce qui sépare les mots d'une référence. « = » n'y est pas : le bourrage
  /// d'une valeur en base64 ne doit pas la faire passer pour des mots.
  static final RegExp _segmentSeparator = RegExp(r"[-_.,;:/+(){}%\[\]|\\'’]+");

  static const int _segmentMaxLength = 24;

  /// Un segment ordinaire : un mot (minuscules, capitales, majuscule
  /// initiale ou casse chameau), un nombre, un sigle suivi d'un nombre
  /// (« B2 », « SHA256 »), un mot suivi d'au plus quatre chiffres
  /// (« septembre2026 »), un nombre suivi de quelques lettres (« 3B »,
  /// « 12ans ») ou une heure (« 14h30 », « 23T19 »).
  static final RegExp _ordinarySegment = RegExp(
    r'^(?:(?:\p{Ll}+|\p{Lu}*)(?:\p{Lu}\p{Ll}+)*\p{Lu}*\d{0,4}'
    r'|\p{Lu}{1,4}\d+|\d+\p{L}{0,4}|\d{1,2}[hT]\d{0,2})$',
    unicode: true,
  );

  /// Un mot : au moins trois lettres seules, ou quatre en tête de segment.
  static final RegExp _word = RegExp(r'^(?:\p{L}{3}$|\p{L}{4})', unicode: true);

  /// Une heure n'est pas un mélange de lettres et de chiffres.
  static final RegExp _time = RegExp(r'^\d{1,2}[hT]\d{0,2}$');

  /// Vrai si [value] est faite de plusieurs mots et nombres séparés
  /// (« REF-2026-000123-ABC », « Durand,Marie,12/03/1957 ») : une clé tirée au
  /// hasard ne se découpe pas en mots. Un segment long n'en est pas un, et une
  /// clé en blocs (« 4f2a-b81c-9d0e ») en mêle trop : deux segments au plus
  /// portent à la fois lettres et chiffres, un seul s'il n'y a aucun mot.
  static bool _isWordsAndNumbers(String value) {
    if (_uuid.hasMatch(value)) return false;
    final lengths = <int>{};
    var segments = 0;
    var mixed = 0;
    var hasWord = false;
    for (final segment in value.split(_segmentSeparator)) {
      if (segment.isEmpty) continue;
      if (segment.length > _segmentMaxLength ||
          !_ordinarySegment.hasMatch(segment)) {
        return false;
      }
      segments++;
      lengths.add(segment.length);
      if (_word.hasMatch(segment)) hasWord = true;
      if (_digit.hasMatch(segment) &&
          _letter.hasMatch(segment) &&
          !_time.hasMatch(segment)) {
        mixed++;
      }
    }
    // Des blocs de même longueur sont la forme d'une clé de licence.
    if (segments > 2 && lengths.length == 1 && lengths.single >= 4) {
      return false;
    }
    return segments > 1 && mixed <= (hasWord ? 2 : 1);
  }

  /// Vrai si [value] est, en entier, une donnée qu'un autre détecteur sait
  /// restaurer (P2-1032) : lue comme un secret, elle ne revenait plus. NIR
  /// corse, téléphone ou identifiant ponctués relèvent déjà de
  /// [_isWordsAndNumbers].
  static bool _isPersonalData(String value) {
    if (_emailAlone.hasMatch(value)) return true;
    final iban = const IbanDetector().detect(value);
    return iban.length == 1 &&
        iban.first.start == 0 &&
        iban.first.end == value.length;
  }

  /// Coupe une clé devant « ,Mme,Marie,Durand » : ce qui suit la première
  /// virgule n'en fait pas partie s'il n'est fait que de mots et de nombres.
  static int _cutBeforeList(String value) {
    final comma = value.indexOf(_listSeparator);
    if (comma < _keyMinLength) return value.length;
    for (final segment in value.substring(comma).split(_segmentSeparator)) {
      if (segment.length > _segmentMaxLength ||
          segment.isNotEmpty && !_ordinarySegment.hasMatch(segment)) {
        return value.length;
      }
    }
    return comma;
  }

  static final RegExp _listSeparator = RegExp('[,;]');

  /// Clés et jetons sans préfixe connu : au moins [_keyMinLength] caractères,
  /// une lettre **et** un chiffre, et seulement derrière un libellé. Sans
  /// libellé, un UUID ou une empreinte de commit a le même aspect : rien n'est
  /// lu. Une donnée personnelle entière, ou une référence faite de mots et de
  /// nombres séparés, n'est pas lue non plus (P2-1032).
  static void _detectKeys(
    String raw,
    void Function(int start, int end, double confidence) add,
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
      var end = _trimEnd(raw, start, token.end);
      end = start + _cutBeforeList(raw.substring(start, end));
      final value = raw.substring(start, end);
      if (value.length < _keyMinLength ||
          !_digit.hasMatch(value) ||
          !_letter.hasMatch(value)) {
        judged = end;
        continue;
      }
      if (_placeholder.hasMatch(value) ||
          _webAddress.hasMatch(value) ||
          _isPersonalData(value) ||
          _isWordsAndNumbers(value)) {
        continue;
      }
      judged = end;
      add(start, end, _labelConfidence);
    }
  }

  static List<DetectedEntity> _detectSync(String raw) {
    final results = <DetectedEntity>[];

    void add(int start, int end, double confidence) => results.add(
          DetectedEntity(
            type: EntityType.secret,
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

    _detectLabelled(raw, add);
    _detectKeys(raw, add);

    // Le PEM tronqué recouvre un PEM complet : garder le plus long, comme
    // le fait le moteur, pour qu'un même détecteur ne renvoie pas deux
    // entités qui se chevauchent.
    return resolveOverlaps(results);
  }
}
