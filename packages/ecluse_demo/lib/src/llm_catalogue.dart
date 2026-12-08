import 'llm_client.dart';

/// Un LLM cible proposé dans le sélecteur de la démo.
///
/// Seuls [id], [label], [model] et [local] sont envoyés au navigateur
/// (voir [toJson]) : le client, donc la clé API, reste dans le processus
/// serveur. C'est le choix retenu pour la démo : les clés se règlent côté
/// serveur (variables d'environnement), jamais dans la page.
final class LlmChoice {
  const LlmChoice({
    required this.id,
    required this.label,
    required this.model,
    required this.local,
    required this.client,
    this.simule = false,
  });

  /// Identifiant stable envoyé par la page dans `/api/process` (`llm`).
  final String id;

  /// Libellé affiché dans le sélecteur.
  final String label;

  /// Nom du modèle, affiché pour que l'interlocuteur sache à quoi il parle.
  final String model;

  /// `true` quand l'adresse du fournisseur est une boucle locale **et** que
  /// le nom du modèle ne désigne pas un modèle relayé dans le nuage (voir
  /// [isRelayedCloudModel]) : le texte masqué ne quitte pas la machine.
  /// Déduit de l'adresse et du nom, jamais déclaré. Un serveur local qui
  /// relaierait ailleurs sous un autre nom n'est pas détectable d'ici
  /// (`LIMITES.md` § 6).
  final bool local;

  final LlmClient client;

  /// Réponse simulée du mode répétition : la page doit dire que ce n'est
  /// pas une IA (décision 70 Q3).
  final bool simule;

  Map<String, Object> toJson() => {
        'id': id,
        'label': label,
        'model': model,
        'local': local,
        if (simule) 'simule': true,
      };
}

/// LLM cibles de la molette, dans l'ordre d'affichage. Construit à partir
/// des paramètres d'Écluse (`LlmSettings.toCatalogue`).
///
/// Écluse est neutre entre les fournisseurs (README racine) : la démo
/// propose tous ceux qui sont configurés, gratuits ou payants, distants ou
/// locaux, et laisse l'utilisateur choisir dans la page.
final class LlmCatalogue {
  LlmCatalogue(List<LlmChoice> choices,
      {String? defaultId, this.warnings = const []})
      : choices = List.unmodifiable(choices),
        defaultId = _resolveDefault(choices, defaultId);

  final List<LlmChoice> choices;

  /// Choix présélectionné dans la page ; `null` si le catalogue est vide.
  final String? defaultId;

  /// Problèmes de configuration à afficher au lancement (clé sans modèle,
  /// défaut inconnu…). Ne contient jamais de clé.
  final List<String> warnings;

  bool get isEmpty => choices.isEmpty;

  LlmChoice? byId(String id) {
    for (final choice in choices) {
      if (choice.id == id) return choice;
    }
    return null;
  }

  LlmChoice? get defaultChoice {
    final id = defaultId;
    return id == null ? null : byId(id);
  }

  Map<String, Object?> toJson() => {
        'default': defaultId,
        'choices': [for (final c in choices) c.toJson()],
      };

  static String? _resolveDefault(List<LlmChoice> choices, String? wanted) {
    if (choices.isEmpty) return null;
    if (wanted != null && choices.any((c) => c.id == wanted)) return wanted;
    return choices.first.id;
  }
}

/// Boucle locale stricte : seuls ces hôtes valent « rien ne sort de la
/// machine ». Un nom d'hôte du réseau local ne compte pas : le texte
/// masqué quitterait bien le poste.
bool isLoopback(Uri uri) {
  final host = uri.host.toLowerCase();
  return host == 'localhost' ||
      host == '127.0.0.1' ||
      host == '::1' ||
      host == '[::1]';
}

/// `true` quand le nom du modèle désigne un modèle « cloud » d'Ollama
/// (`gpt-oss:120b-cloud`, `glm-4.6:cloud`…).
///
/// Ollama sert ces modèles par la même adresse locale que les modèles
/// installés (`http://localhost:11434/v1`), mais l'inférence se fait sur ses
/// serveurs : le texte masqué quitte la machine. L'adresse seule ne suffit
/// donc pas à dire « local » (P2-436). La règle est volontairement large :
/// tout segment du nom égal à `cloud` (séparateurs `:`, `-`, `_`, `.`, `/`)
/// suffit, car un modèle local affiché « distant » ne coûte qu'une
/// précaution de trop, alors que l'inverse ferait croire que rien ne sort.
/// Un mot qui contient seulement `cloud` (`cloudy-llama`) ne compte pas.
bool isRelayedCloudModel(String model) =>
    model.trim().toLowerCase().split(RegExp(r'[:\-_./]')).contains('cloud');
