import 'dart:io';

import 'client_simule.dart';
import 'llm_client.dart';

/// Choix du LLM au démarrage (P2-418, décision 70 Q3) : le mode répétition
/// n'est **jamais** une bascule automatique. Il faut le demander
/// (`ECLUSE_DEMO_REPETITION=1` ou `--repetition`) ; sans clé et sans cette
/// demande, la démo refuse de démarrer. Un prospect ne doit pas croire voir
/// une vraie IA.
sealed class ChoixLlm {
  const ChoixLlm();
}

/// Un LLM est choisi ; [messages] sont les lignes à afficher au démarrage.
final class LlmChoisi extends ChoixLlm {
  const LlmChoisi(this.client, this.messages);

  final LlmClient client;
  final List<String> messages;
}

/// Démarrage refusé : [message] dit quoi faire (nomme l'option).
final class LlmRefuse extends ChoixLlm {
  const LlmRefuse(this.message);

  final String message;
}

/// Résout le LLM à partir de l'environnement [env] et des arguments [args].
///
/// [creerAnthropic] n'est appelé que si le mode répétition n'est pas
/// demandé : avec l'option, aucun client réseau n'est construit, même si une
/// clé est présente (l'option l'emporte, et le message le dit).
ChoixLlm choisirLlm(
  Map<String, String> env,
  List<String> args, {
  required LlmClient Function(String cle, String modele) creerAnthropic,
}) {
  final demande = env['ECLUSE_DEMO_REPETITION'] ?? '';
  final repetition = repetitionDemandee(env, args);
  final cle = env['ANTHROPIC_API_KEY'] ?? '';
  if (repetition) {
    final altere = demande == 'jeton-altere';
    return LlmChoisi(ClientSimule(jetonAltere: altere), [
      'Écluse démo : MODE RÉPÉTITION, réponse simulée localement, aucun '
          'appel réseau, ce n\'est pas une IA.',
      if (altere)
        'Écluse démo : scénario « jeton altéré » : un jeton est rendu sans '
            'crochets pour montrer la ligne « jeton non restauré ».',
      if (cle.isNotEmpty)
        'Écluse démo : une clé d\'API est présente mais NON utilisée '
            '(mode répétition demandé).',
    ]);
  }
  if (cle.isEmpty) {
    return const LlmRefuse(
      "ANTHROPIC_API_KEY n'est pas définie. Positionnez-la avant de lancer "
      'la démo, par exemple :\n'
      r'  $env:ANTHROPIC_API_KEY = "sk-ant-..."'
      '\npuis relancez `dart run bin/serve.dart`.\n'
      'Pour répéter la démo SANS IA (réponse simulée, hors ligne), '
      'demandez-le explicitement : ECLUSE_DEMO_REPETITION=1 '
      '(ou l\'option --repetition).',
    );
  }
  final modele = env['ECLUSE_LLM_MODEL'] ?? 'claude-sonnet-5';
  return LlmChoisi(creerAnthropic(cle, modele), [
    'Écluse démo : LLM réel (modèle $modele), clé lue dans l\'environnement.',
  ]);
}

/// `true` quand le mode répétition est **demandé** (option ou variable) :
/// jamais déduit de l'absence de clé (décision 70 Q3).
bool repetitionDemandee(Map<String, String> env, List<String> args) {
  final demande = env['ECLUSE_DEMO_REPETITION'] ?? '';
  return args.contains('--repetition') ||
      demande == '1' ||
      demande == 'jeton-altere';
}

/// Refus de démarrer en mode réel quand la molette serait vide : aucun
/// modèle défini dans les paramètres n'est utilisable (clé absente).
/// Comme pour [choisirLlm], le mode répétition n'est jamais une bascule
/// automatique : le message dit comment le demander.
const String messageAucunLlm =
    'Aucun LLM cible utilisable. Définissez au moins une clé avant de lancer '
    'la démo, par exemple :\n'
    r'  $env:ANTHROPIC_API_KEY = "sk-ant-..."'
    '\nou un modèle local servi par Ollama :\n'
    r'  $env:ECLUSE_OLLAMA_MODEL = "<modèle installé>"'
    '\npuis relancez `dart run bin/serve.dart`. Les autres modèles se '
    'définissent ensuite dans « Paramètres ».\n'
    'Pour répéter la démo SANS IA (réponse simulée, hors ligne), '
    'demandez-le explicitement : ECLUSE_DEMO_REPETITION=1 '
    '(ou l\'option --repetition).';

/// Dossier des données publiques : `ECLUSE_REFERENCE` s'il est défini, sinon
/// `ecluse_reference/assets` à côté du paquet de la démo, **résolu depuis
/// l'emplacement du script** et non depuis le répertoire courant : lancée
/// d'ailleurs que de `packages/ecluse_demo`, la démo ne doit pas tourner en
/// mode dégradé sans le dire (règle 4 : refus explicite plutôt qu'échec
/// silencieux).
///
/// Renvoie le premier candidat existant, sinon le premier candidat (pour que
/// le message d'absence cite un chemin).
String dossierReference(
  Map<String, String> env, {
  required Uri script,
  required String repertoireCourant,
}) {
  final explicite = env['ECLUSE_REFERENCE'];
  if (explicite != null && explicite.isNotEmpty) return explicite;
  final candidats = <String>[
    if (script.scheme == 'file')
      '${File.fromUri(script).parent.parent.path}'
          '/../ecluse_reference/assets',
    '$repertoireCourant/../ecluse_reference/assets',
    '$repertoireCourant/packages/ecluse_reference/assets',
  ];
  for (final c in candidats) {
    if (Directory(c).existsSync()) return c;
  }
  return candidats.first;
}
