import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'llm_catalogue.dart';
import 'llm_client.dart';

/// Familles d'API que la démo sait appeler. `openai` couvre tout service
/// au format « chat completions » (OpenAI et les fournisseurs compatibles).
enum LlmProvider { anthropic, openai, gemini, ollama }

/// Variable d'environnement lue par défaut pour la clé de chaque famille.
/// Ollama tourne en local et n'en demande pas.
const Map<LlmProvider, String?> defaultKeyEnv = {
  LlmProvider.anthropic: 'ANTHROPIC_API_KEY',
  LlmProvider.openai: 'OPENAI_API_KEY',
  LlmProvider.gemini: 'GEMINI_API_KEY',
  LlmProvider.ollama: null,
};

/// Hôte vers lequel chaque clé connue a le droit de partir. Une clé ne
/// suit **jamais** une adresse saisie dans la page : sans ce lien, un
/// réglage `{openai, http://autre-hote/v1, ANTHROPIC_API_KEY}` enverrait la
/// clé Anthropic et le texte masqué à cet hôte (audit run-1, piste 1).
const Map<String, String> knownKeyHosts = {
  'ANTHROPIC_API_KEY': 'api.anthropic.com',
  'OPENAI_API_KEY': 'api.openai.com',
  'GEMINI_API_KEY': 'generativelanguage.googleapis.com',
};

/// Hôte autorisé pour la clé [keyEnv] : celui de [knownKeyHosts], sinon
/// celui déclaré **côté serveur** dans `<PRÉFIXE>_API_HOST` (par exemple
/// `MISTRAL_API_HOST` pour `MISTRAL_API_KEY`). `null` : la clé ne part
/// nulle part.
String? allowedHostFor(String keyEnv, Map<String, String> env) {
  final known = knownKeyHosts[keyEnv];
  if (known != null) return known;
  if (!keyEnv.endsWith('_API_KEY')) return null;
  final prefix = keyEnv.substring(0, keyEnv.length - '_API_KEY'.length);
  final declared = env['${prefix}_API_HOST']?.trim().toLowerCase();
  return declared == null || declared.isEmpty ? null : declared;
}

/// Adresse par défaut des familles dont l'adresse se règle.
const Map<LlmProvider, String> defaultBaseUrl = {
  LlmProvider.openai: 'https://api.openai.com/v1',
  LlmProvider.ollama: 'http://localhost:11434/v1',
};

final RegExp _idPattern = RegExp(r'^[a-z0-9][a-z0-9_-]{0,39}$');

/// Seuls des noms en `…_API_KEY` sont acceptés : l'écran Paramètres ne doit
/// pas pouvoir faire envoyer n'importe quelle variable d'environnement
/// (chemin, jeton système…) à une adresse choisie dans la page.
final RegExp _keyEnvPattern = RegExp(r'^[A-Z][A-Z0-9_]{0,60}_API_KEY$');

/// Un modèle défini dans les paramètres d'Écluse.
///
/// Ne contient jamais de clé : seulement, au besoin, le **nom** de la
/// variable d'environnement qui la porte ([apiKeyEnv]). Le fichier de
/// paramètres peut donc être lu sans rien révéler.
final class LlmDefinition {
  const LlmDefinition({
    required this.id,
    required this.label,
    required this.provider,
    required this.model,
    this.baseUrl,
    this.apiKeyEnv,
    this.onDial = true,
  });

  final String id;
  final String label;
  final LlmProvider provider;
  final String model;

  /// Racine de l'API pour `openai` et `ollama` ; `null` = adresse par défaut.
  final String? baseUrl;

  /// Variable qui porte la clé ; `null` = celle de la famille.
  final String? apiKeyEnv;

  /// Présent sur la molette de la page.
  final bool onDial;

  String? get keyEnv => apiKeyEnv ?? defaultKeyEnv[provider];

  Uri? get endpoint {
    final raw = baseUrl ?? defaultBaseUrl[provider];
    return raw == null ? null : Uri.parse(raw);
  }

  /// Adresse effectivement appelée, y compris pour les familles à adresse
  /// fixe (Anthropic, Gemini).
  Uri get target => switch (provider) {
        LlmProvider.anthropic => Uri.https('api.anthropic.com'),
        LlmProvider.gemini => Uri.https('generativelanguage.googleapis.com'),
        _ => endpoint!,
      };

  /// `true` quand l'adresse appelée est une boucle locale. Sert à la
  /// politique des clés (un service local est appelé sans clé), pas à dire
  /// que le texte reste sur la machine : voir [local].
  bool get loopback {
    final uri = endpoint;
    return uri != null && isLoopback(uri);
  }

  /// `true` quand le texte masqué ne quitte pas la machine : boucle locale
  /// **et** modèle qui n'est pas relayé dans le nuage. Un modèle « cloud »
  /// d'Ollama (`…:cloud`, `…-cloud`) passe par `localhost` mais part chez
  /// Ollama (P2-436) : il n'est jamais `local`, quelle que soit l'adresse.
  bool get local => loopback && !isRelayedCloudModel(model);

  Map<String, Object?> toJson() => {
        'id': id,
        'label': label,
        'provider': provider.name,
        'model': model,
        if (baseUrl != null) 'baseUrl': baseUrl,
        if (apiKeyEnv != null) 'apiKeyEnv': apiKeyEnv,
        'onDial': onDial,
      };

  /// Lit une définition venue de la page ou du fichier. Toute valeur
  /// illisible lève une [FormatException] au motif lisible, affiché tel
  /// quel dans l'écran Paramètres.
  factory LlmDefinition.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Modèle illisible.');
    }
    String text(String field, {int max = 120}) {
      final value = json[field];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Champ « $field » manquant.');
      }
      final trimmed = value.trim();
      if (trimmed.length > max) {
        throw FormatException('Champ « $field » trop long.');
      }
      return trimmed;
    }

    String? optional(String field) {
      final value = json[field];
      if (value == null) return null;
      if (value is! String) {
        throw FormatException('Champ « $field » illisible.');
      }
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    final id = text('id', max: 40);
    if (!_idPattern.hasMatch(id)) {
      throw FormatException('Identifiant « $id » invalide : minuscules, '
          'chiffres, « - » et « _ » seulement.');
    }
    final providerName = text('provider', max: 20);
    final provider =
        LlmProvider.values.where((p) => p.name == providerName).firstOrNull;
    if (provider == null) {
      throw FormatException('Fournisseur inconnu pour « $id ».');
    }

    final baseUrl = optional('baseUrl');
    if (baseUrl != null) {
      if (!defaultBaseUrl.containsKey(provider)) {
        throw FormatException('« $id » : adresse non réglable pour ce '
            'fournisseur.');
      }
      final uri = Uri.tryParse(baseUrl);
      if (uri == null ||
          !(uri.isScheme('http') || uri.isScheme('https')) ||
          uri.host.isEmpty) {
        throw FormatException('« $id » : adresse invalide (http ou https).');
      }
      if (uri.userInfo.isNotEmpty) {
        // Un identifiant dans l'URL finirait dans les journaux et les
        // messages d'erreur.
        throw FormatException('« $id » : adresse avec identifiant refusée.');
      }
      if (isLinkLocalHost(uri.host)) {
        throw FormatException('« $id » : adresse link-local ou de '
            'métadonnées refusée (169.254.0.0/16, fe80::/10).');
      }
    }

    final apiKeyEnv = optional('apiKeyEnv');
    if (apiKeyEnv != null && !_keyEnvPattern.hasMatch(apiKeyEnv)) {
      throw FormatException('« $id » : nom de variable de clé invalide '
          '(majuscules, se terminant par _API_KEY).');
    }

    final onDial = json['onDial'] ?? true;
    if (onDial is! bool) {
      throw FormatException('« $id » : champ « onDial » illisible.');
    }

    return LlmDefinition(
      id: id,
      label: text('label', max: 60),
      provider: provider,
      model: text('model'),
      baseUrl: baseUrl,
      apiKeyEnv: apiKeyEnv,
      onDial: onDial,
    );
  }
}

/// Paramètres des LLM cibles : tous les modèles définis, ceux de la
/// molette, et la présélection.
final class LlmSettings {
  LlmSettings(List<LlmDefinition> models, {this.defaultId})
      : models = List.unmodifiable(models);

  /// Au-delà, la molette devient illisible.
  static const int maxOnDial = 8;

  /// Garde-fou contre un fichier ou une requête démesurés.
  static const int maxModels = 40;

  final List<LlmDefinition> models;
  final String? defaultId;

  Map<String, Object?> toJson() => {
        'default': defaultId,
        'models': [for (final m in models) m.toJson()],
      };

  /// Lit et valide des paramètres complets. Lève une [FormatException] au
  /// motif lisible si quoi que ce soit cloche : rien n'est enregistré à
  /// moitié.
  factory LlmSettings.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Paramètres illisibles.');
    }
    final raw = json['models'];
    if (raw is! List) {
      throw const FormatException('Liste des modèles absente.');
    }
    if (raw.length > maxModels) {
      throw const FormatException(
          'Trop de modèles définis ($maxModels au plus).');
    }
    final models = [for (final m in raw) LlmDefinition.fromJson(m)];

    final ids = <String>{};
    for (final m in models) {
      if (!ids.add(m.id)) {
        throw FormatException('Identifiant « ${m.id} » en double.');
      }
    }
    if (models.where((m) => m.onDial).length > maxOnDial) {
      throw const FormatException(
          'Trop de modèles sur la molette ($maxOnDial au plus).');
    }

    final wanted = json['default'];
    if (wanted != null && wanted is! String) {
      throw const FormatException('Présélection illisible.');
    }
    if (wanted is String && !models.any((m) => m.id == wanted && m.onDial)) {
      throw const FormatException(
          'La présélection doit être un modèle de la molette.');
    }
    return LlmSettings(models, defaultId: wanted as String?);
  }

  /// Paramètres de départ quand aucun fichier n'existe encore : les
  /// fournisseurs déjà configurés par variables d'environnement (même
  /// convention que la version précédente de la démo).
  ///
  /// Chaque définition passe par [LlmDefinition.fromJson], comme celles de
  /// la page et du fichier (P2-431) : une adresse en `ftp:`, avec
  /// identifiant ou link-local est écartée, et le motif est ajouté à
  /// [warnings] avec le nom de la variable, jamais sa valeur.
  factory LlmSettings.fromEnvironment(Map<String, String> env,
      {List<String>? warnings}) {
    String? get(String name) {
      final value = env[name]?.trim();
      return value == null || value.isEmpty ? null : value;
    }

    final models = <LlmDefinition>[];
    void add(Map<String, Object?> json, List<String> variables) {
      try {
        models.add(LlmDefinition.fromJson(json));
      } on FormatException catch (e) {
        warnings?.add('Réglage ignoré (${variables.join(', ')}) : '
            '${e.message}');
      }
    }

    if (get('ANTHROPIC_API_KEY') != null) {
      add({
        'id': 'anthropic',
        'label': 'Claude',
        'provider': LlmProvider.anthropic.name,
        'model': get('ECLUSE_ANTHROPIC_MODEL') ??
            get('ECLUSE_LLM_MODEL') ??
            'claude-sonnet-5',
      }, const [
        'ECLUSE_ANTHROPIC_MODEL',
        'ECLUSE_LLM_MODEL'
      ]);
    }
    final openAiModel = get('ECLUSE_OPENAI_MODEL');
    if (openAiModel != null) {
      add({
        'id': 'openai',
        'label': get('ECLUSE_OPENAI_LABEL') ?? 'Compatible OpenAI',
        'provider': LlmProvider.openai.name,
        'model': openAiModel,
        'baseUrl': get('ECLUSE_OPENAI_BASE_URL'),
      }, const [
        'ECLUSE_OPENAI_MODEL',
        'ECLUSE_OPENAI_LABEL',
        'ECLUSE_OPENAI_BASE_URL'
      ]);
    }
    final geminiModel = get('ECLUSE_GEMINI_MODEL');
    if (geminiModel != null) {
      add({
        'id': 'gemini',
        'label': 'Gemini',
        'provider': LlmProvider.gemini.name,
        'model': geminiModel,
      }, const [
        'ECLUSE_GEMINI_MODEL'
      ]);
    }
    final ollamaModel = get('ECLUSE_OLLAMA_MODEL');
    if (ollamaModel != null) {
      add({
        'id': 'ollama',
        'label': 'Ollama',
        'provider': LlmProvider.ollama.name,
        'model': ollamaModel,
        'baseUrl': get('ECLUSE_OLLAMA_URL'),
      }, const [
        'ECLUSE_OLLAMA_MODEL',
        'ECLUSE_OLLAMA_URL'
      ]);
    }
    final wanted = get('ECLUSE_LLM_DEFAULT');
    return LlmSettings(
      models,
      defaultId: models.any((m) => m.id == wanted) ? wanted : null,
    );
  }

  /// `true` quand la clé de [m] a le droit de partir vers l'adresse de
  /// [m] : même hôte que celui lié à la clé, et HTTPS hors boucle locale.
  static bool keyBound(LlmDefinition m, Map<String, String> env) {
    final name = m.keyEnv;
    if (name == null) return false;
    final allowed = allowedHostFor(name, env);
    final uri = m.target;
    return allowed != null &&
        uri.host.toLowerCase() == allowed &&
        (uri.isScheme('https') || isLoopback(uri));
  }

  /// État de la clé d'un modèle, jamais sa valeur :
  /// - `presente` : clé liée à cette adresse et définie ;
  /// - `absente` : clé liée à cette adresse mais non définie ;
  /// - `inutile` : service à l'adresse locale, appelé sans clé ;
  /// - `non_autorisee` : la clé n'est pas liée à cette adresse. Sa
  ///   présence n'est alors pas consultée, pour que l'écran Paramètres ne
  ///   permette pas de sonder les variables du poste.
  static String keyStatus(LlmDefinition m, Map<String, String> env) {
    final name = m.keyEnv;
    if (name == null) return 'inutile';
    // Adresse locale : le service local s'authentifie lui-même (y compris
    // pour un modèle qu'il relaie dans le nuage), aucune clé ne part.
    if (!keyBound(m, env)) return m.loopback ? 'inutile' : 'non_autorisee';
    final value = env[name]?.trim() ?? '';
    if (value.isNotEmpty) return 'presente';
    return m.loopback ? 'inutile' : 'absente';
  }

  /// Motif de refus, ou `null`, pour un modèle dont la clé n'est pas liée
  /// à son adresse. Sert au refus d'enregistrement de l'écran Paramètres.
  static String? keyBindingError(LlmDefinition m, Map<String, String> env) {
    if (keyStatus(m, env) != 'non_autorisee') return null;
    final name = m.keyEnv!;
    final allowed = allowedHostFor(name, env);
    final uri = m.target;
    if (allowed == null) {
      final prefix = name.substring(0, name.length - '_API_KEY'.length);
      return '« ${m.label} » : aucune adresse autorisée pour $name. '
          'Déclarez son hôte côté serveur dans ${prefix}_API_HOST.';
    }
    if (uri.host.toLowerCase() != allowed) {
      return '« ${m.label} » : la clé $name ne part que vers $allowed, '
          'pas vers ${uri.host}.';
    }
    return '« ${m.label} » : une clé ne part qu\'en HTTPS hors de cette '
        'machine.';
  }

  /// Tous les motifs de refus de liaison clé/adresse.
  List<String> keyBindingErrors(Map<String, String> env) => [
        for (final m in models)
          if (keyBindingError(m, env) case final e?) e,
      ];

  /// Catalogue de la molette : modèles cochés et utilisables (clé présente
  /// ou modèle local). Un modèle coché sans sa clé est écarté avec un
  /// avertissement plutôt que d'échouer au premier envoi.
  LlmCatalogue toCatalogue(Map<String, String> env, {http.Client? httpClient}) {
    final choices = <LlmChoice>[];
    final warnings = <String>[];
    for (final m in models.where((m) => m.onDial)) {
      final status = keyStatus(m, env);
      if (status == 'absente') {
        warnings.add('« ${m.label} » retiré de la molette : variable '
            '${m.keyEnv} absente.');
        continue;
      }
      if (status == 'non_autorisee') {
        // Fichier modifié à la main, ou liaison retirée de
        // l'environnement depuis l'enregistrement.
        warnings.add('${keyBindingError(m, env)} Retiré de la molette.');
        continue;
      }
      // La clé n'est lue que si elle est liée à cette adresse.
      final key = status == 'presente' ? env[m.keyEnv]!.trim() : null;
      final LlmClient client = switch (m.provider) {
        LlmProvider.anthropic =>
          AnthropicClient(apiKey: key!, model: m.model, httpClient: httpClient),
        LlmProvider.gemini =>
          GeminiClient(apiKey: key!, model: m.model, httpClient: httpClient),
        LlmProvider.openai || LlmProvider.ollama => OpenAiCompatibleClient(
            baseUrl: m.endpoint!,
            model: m.model,
            apiKey: key == null || key.isEmpty ? null : key,
            httpClient: httpClient,
          ),
      };
      choices.add(LlmChoice(
        id: m.id,
        label: m.label,
        model: m.model,
        local: m.local,
        client: client,
      ));
    }
    return LlmCatalogue(choices, defaultId: defaultId, warnings: warnings);
  }
}

/// Paramètres en vigueur, lus et enregistrés dans un fichier local.
///
/// Le fichier ne contient aucune clé, mais il décrit l'outillage personnel
/// de l'utilisateur : il reste hors du dépôt (`.gitignore`).
final class LlmSettingsStore {
  LlmSettingsStore({
    required this.file,
    required this.env,
    this.httpClient,
  });

  final File file;
  final Map<String, String> env;
  final http.Client? httpClient;

  late LlmSettings _settings;
  late LlmCatalogue _catalogue;

  LlmSettings get settings => _settings;
  LlmCatalogue get catalogue => _catalogue;

  /// Charge le fichier s'il existe, sinon part des variables
  /// d'environnement. Un fichier illisible n'est pas écrasé : la démo part
  /// des variables d'environnement et le signale dans [loadWarning].
  String? loadWarning;

  void load() {
    loadWarning = null;
    final warnings = <String>[];
    if (file.existsSync()) {
      // Seul le nom du fichier est cité : ni son chemin complet, ni un
      // extrait de son contenu (le texte d'une exception de lecture ou de
      // décodage peut reprendre l'un ou l'autre).
      final nom = file.uri.pathSegments
          .lastWhere((s) => s.isNotEmpty, orElse: () => 'paramètres');
      Object? json;
      var lu = false;
      try {
        json = jsonDecode(file.readAsStringSync());
        lu = true;
      } catch (_) {
        warnings.add('Paramètres LLM illisibles ($nom) : fichier non lu '
            '(JSON UTF-8 attendu).');
      }
      if (lu) {
        try {
          _apply(LlmSettings.fromJson(json));
          return;
        } on FormatException catch (e) {
          // Motifs écrits par [LlmSettings.fromJson], sans valeur de clé.
          warnings.add('Paramètres LLM illisibles ($nom) : ${e.message}');
        }
      }
      warnings.add('Valeurs des variables d\'environnement utilisées.');
    }
    _apply(LlmSettings.fromEnvironment(env, warnings: warnings));
    loadWarning = warnings.isEmpty ? null : warnings.join(' ');
  }

  /// Enregistre de nouveaux paramètres (déjà validés) puis reconstruit la
  /// molette. Écriture dans un fichier temporaire puis renommage : un arrêt
  /// en pleine écriture ne laisse pas un fichier à moitié écrit.
  ///
  /// Le fichier temporaire est créé dans un dossier au nom aléatoire, créé
  /// de façon exclusive (`createTempSync`), à côté du fichier : un autre
  /// processus ne peut ni prévoir son nom, ni y placer d'avance un lien qui
  /// détournerait l'écriture (P2-433). Le renommage reste sur le même
  /// système de fichiers, donc atomique.
  void save(LlmSettings settings) {
    final dossier = file.parent.createTempSync('.ecluse_llms_');
    try {
      final tmp = File('${dossier.path}${Platform.pathSeparator}parametres');
      tmp.writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert(settings.toJson()));
      tmp.renameSync(file.path);
    } finally {
      dossier.deleteSync(recursive: true);
    }
    _apply(settings);
  }

  void _apply(LlmSettings settings) {
    _settings = settings;
    _catalogue = settings.toCatalogue(env, httpClient: httpClient);
  }

  /// Vue de l'écran Paramètres : définitions, état des clés (jamais leur
  /// valeur) et limites.
  Map<String, Object?> toJson() => {
        'default': _settings.defaultId,
        'maxOnDial': LlmSettings.maxOnDial,
        'providers': [for (final p in LlmProvider.values) p.name],
        'models': [
          for (final m in _settings.models)
            {
              ...m.toJson(),
              'keyEnv': m.keyEnv,
              'keyStatus': LlmSettings.keyStatus(m, env),
              'local': m.local,
            },
        ],
        'warnings': _catalogue.warnings,
      };
}

/// IA que la page peut proposer à la question « Quelle IA répond ? »
/// (`GET /api/ia`, P2-1655) : au plus une par genre, dans l'ordre réponse
/// simulée, IA sur ce poste, IA en ligne.
///
/// Seul ce que `/api/process` accepte est annoncé : les choix de [molette],
/// donc avec clé ou à une adresse locale. Aucun service n'est interrogé :
/// `disponible` veut dire « configurée », pas « joignable à cet instant ».
/// À plusieurs IA d'un même genre, la présélection l'emporte, sinon la
/// première.
///
/// Sans molette ([molette] à `null`), seul l'état [simule] du client unique
/// est connu : d'un client réel, rien ne dit s'il est sur ce poste.
///
/// Ni clé, ni adresse, ni nom de modèle : `llm` est l'identifiant à renvoyer
/// dans `/api/process`, déjà donné par `/api/llms`.
List<Map<String, Object>> iaDisponibles(
  LlmCatalogue? molette, {
  required bool simule,
}) {
  Map<String, Object> entree(String genre, String libelle, String? llm) => {
        'genre': genre,
        'libelle': libelle,
        'disponible': true,
        if (llm != null) 'llm': llm,
      };
  const reponseSimulee = 'Réponse simulée';
  if (molette == null) {
    return [if (simule) entree('simulee', reponseSimulee, null)];
  }
  LlmChoice? premier(bool Function(LlmChoice) duGenre) {
    final choix = molette.choices.where(duGenre);
    return choix.where((c) => c.id == molette.defaultId).firstOrNull ??
        choix.firstOrNull;
  }

  return [
    if (premier((c) => c.simule) case final c?)
      entree('simulee', reponseSimulee, c.id),
    if (premier((c) => !c.simule && c.local) case final c?)
      entree('poste', 'Une IA sur ce poste', c.id),
    if (premier((c) => !c.simule && !c.local) case final c?)
      entree('en-ligne', 'Une IA en ligne : ${c.label}', c.id),
  ];
}

/// `true` quand [host] désigne une adresse link-local (169.254.0.0/16,
/// fe80::/10), où se trouvent les services de métadonnées des machines
/// virtuelles (P2-431, défense en profondeur).
///
/// Les écritures détournées sont reconnues : IPv4 abrégée (`169.254.43518`),
/// décimale (`2852039166`), hexadécimale ou octale, avec un point final, et
/// IPv6 qui embarque une IPv4 (`::ffff:a9fe:a9fe`, `::169.254.169.254`,
/// `64:ff9b::…`). Un nom d'hôte qui *résout* vers ces plages n'est pas vu
/// ici : la résolution DNS n'a lieu qu'à l'appel.
bool isLinkLocalHost(String host) {
  var h = host.toLowerCase();
  if (h.startsWith('[') && h.endsWith(']')) h = h.substring(1, h.length - 1);
  while (h.endsWith('.')) {
    h = h.substring(0, h.length - 1);
  }
  if (h.isEmpty) return false;
  if (h.contains(':')) {
    final zone = h.indexOf('%');
    if (zone >= 0) h = h.substring(0, zone);
    final List<int> b;
    try {
      b = Uri.parseIPv6Address(h);
    } on FormatException {
      return false;
    }
    // fe80::/10
    if (b[0] == 0xfe && (b[1] & 0xc0) == 0x80) return true;
    final prefix = b.sublist(0, 12);
    bool zeros(List<int> l) => l.every((x) => x == 0);
    final embedsV4 =
        // ::a.b.c.d (compatible IPv4, obsolète mais encore accepté)
        zeros(prefix) ||
            // ::ffff:a.b.c.d (IPv4 projetée)
            (zeros(prefix.sublist(0, 10)) &&
                prefix[10] == 0xff &&
                prefix[11] == 0xff) ||
            // 64:ff9b::a.b.c.d (NAT64)
            (prefix[0] == 0x00 &&
                prefix[1] == 0x64 &&
                prefix[2] == 0xff &&
                prefix[3] == 0x9b &&
                zeros(prefix.sublist(4)));
    return embedsV4 && b[12] == 169 && b[13] == 254;
  }
  final v4 = _parseIpv4Loose(h);
  return v4 != null && (v4 >> 16) == 0xa9fe;
}

/// Lit une IPv4 comme `inet_aton` (ce que fait la résolution de noms du
/// système) : 1 à 4 parties décimales, octales (`0…`) ou hexadécimales
/// (`0x…`), la dernière remplissant les octets restants. `null` si [h]
/// n'est pas une adresse IPv4 sous l'une de ces formes.
int? _parseIpv4Loose(String h) {
  final parts = h.split('.');
  if (parts.length > 4) return null;
  final values = <int>[];
  for (final p in parts) {
    final int? v;
    if (p.startsWith('0x')) {
      v = p.length > 2 && RegExp(r'^[0-9a-f]+$').hasMatch(p.substring(2))
          ? int.tryParse(p.substring(2), radix: 16)
          : null;
    } else if (p.length > 1 && p.startsWith('0')) {
      v = RegExp(r'^[0-7]+$').hasMatch(p) ? int.tryParse(p, radix: 8) : null;
    } else {
      v = RegExp(r'^[0-9]+$').hasMatch(p) ? int.tryParse(p) : null;
    }
    if (v == null) return null;
    values.add(v);
  }
  var result = 0;
  for (var i = 0; i < values.length - 1; i++) {
    if (values[i] > 0xff) return null;
    result = (result << 8) | values[i];
  }
  final lastBits = 8 * (4 - (values.length - 1));
  final last = values.last;
  if (last >= (1 << lastBits)) return null;
  return (result << lastBits) | last;
}
