import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

/// Lance la démo Écluse. Variables d'environnement :
/// - `ANTHROPIC_API_KEY` : clé API Anthropic (requise, sauf en mode
///   répétition). Lue dans l'environnement seulement.
/// - `ECLUSE_DEMO_REPETITION` (optionnelle) : `1` (ou l'option
///   `--repetition`) pour répéter la démo sans IA, avec une réponse simulée
///   localement et aucun appel réseau ; `jeton-altere` ajoute le scénario
///   d'un jeton rendu sans crochets. Jamais activée automatiquement.
/// - `ECLUSE_LLM_MODEL` (optionnelle) : modèle Claude, défaut
///   `claude-sonnet-5`.
/// - `PORT` (optionnelle) : port d'écoute local, défaut `8080`.
/// - `ECLUSE_REFERENCE` (optionnelle) : dossier des données publiques.
Future<void> main(List<String> args) async {
  final choix = choisirLlm(
    Platform.environment,
    args,
    creerAnthropic: (cle, modele) =>
        AnthropicClient(apiKey: cle, model: modele),
  );
  if (choix is LlmRefuse) {
    stderr.writeln(choix.message);
    exitCode = 1;
    return;
  }
  final llm = choix as LlmChoisi;
  for (final ligne in llm.messages) {
    stdout.writeln(ligne);
  }

  final port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;

  // Référence publique pour le rapport de risque (P2-141) : résolue depuis
  // l'emplacement du script (P2-418), `ECLUSE_REFERENCE` pour la changer.
  final dossierRef = dossierReference(
    Platform.environment,
    script: Platform.script,
    repertoireCourant: Directory.current.path,
  );
  EcluseReference? reference;
  if (Directory(dossierRef).existsSync()) {
    reference = EcluseReference(fileAssets(assetsDir: dossierRef));
    await reference.preload();
    await reference.rareDiseases.load();
    await reference.firstNameFrequencies.load();
  }

  final audit = SessionAudit(simulee: llm.client is ClientSimule);
  final redactService =
      RedactService(llm.client, reference: reference, audit: audit);

  // État de chaque brique, pour la liste de vérification avant rendez-vous.
  final etat = redactService.etat;
  String ok(bool b) => b ? 'oui' : 'NON';
  stdout
    ..writeln('Écluse démo : référence chargée : ${ok(etat.referenceChargee)}'
        '${etat.referenceChargee ? '' : ' (introuvable : $dossierRef)'}')
    ..writeln('Écluse démo : prénoms INSEE : ${ok(etat.prenomsInsee)}')
    ..writeln('Écluse démo : catalogue de maladies rares : '
        '${ok(etat.maladiesRares)}')
    ..writeln('Écluse démo : rapport de risque : ${ok(etat.risque)}')
    ..writeln('Écluse démo : mode LLM : '
        '${etat.simule ? 'RÉPÉTITION (simulé)' : 'réel'}');
  if (!etat.referenceChargee) {
    stdout.writeln('Écluse démo : ATTENTION, référence absente : prénoms '
        'INSEE, maladies rares et rapport de risque désactivés. Ne pas '
        'montrer la démo dans cet état.');
  }

  final webDirectory =
      Directory('${File.fromUri(Platform.script).parent.parent.path}/web');
  final handler = buildHandler(
    redactService: redactService,
    webDirectory: webDirectory.existsSync()
        ? webDirectory
        : Directory('${Directory.current.path}/web'),
  );

  final server =
      await shelf_io.serve(handler, InternetAddress.loopbackIPv4, port);
  stdout.writeln(
    'Écluse démo disponible sur http://${server.address.host}:${server.port}',
  );
}
