import 'dart:io';
import 'dart:math' show Random;

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

/// Lance la démo Écluse. LLM cibles : définis dans l'écran « Paramètres »
/// de la page, enregistrés dans `ecluse_llms.local.json` (ou
/// `ECLUSE_LLM_SETTINGS`) ; sans ce fichier, pré-remplis depuis les
/// variables d'environnement (voir README). La molette de la page propose
/// ceux qui sont cochés et utilisables. Variables d'environnement :
/// - `ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, `GEMINI_API_KEY`, `…_API_KEY` :
///   clés des fournisseurs, lues dans l'environnement seulement. Au moins un
///   modèle doit être utilisable, sauf en mode répétition.
/// - `ECLUSE_DEMO_REPETITION` (optionnelle) : `1` (ou l'option
///   `--repetition`) pour répéter la démo sans IA, avec une réponse simulée
///   localement et aucun appel réseau ; `jeton-altere` ajoute le scénario
///   d'un jeton rendu sans crochets. Jamais activée automatiquement.
/// - `ECLUSE_LLM_MODEL` (optionnelle) : modèle Claude du pré-remplissage,
///   défaut `claude-sonnet-5`.
/// - `PORT` (optionnelle) : port d'écoute local, défaut `8080`.
/// - `ECLUSE_REFERENCE` (optionnelle) : dossier des données publiques.
Future<void> main(List<String> args) async {
  final env = Platform.environment;
  final LlmClient client;
  LlmCatalogue? molette;
  LlmSettingsStore? parametres;

  if (repetitionDemandee(env, args)) {
    // Répétition : une seule position sur la molette, nommée comme telle,
    // et pas d'écran Paramètres. Aucun client réseau n'est construit.
    final choix = choisirLlm(env, args,
        creerAnthropic: (_, __) => throw StateError('jamais appelé'));
    final llm = choix as LlmChoisi;
    for (final ligne in llm.messages) {
      stdout.writeln(ligne);
    }
    client = llm.client;
    molette = LlmCatalogue([
      LlmChoice(
        id: 'repetition',
        label: 'Répétition',
        model: 'réponse simulée, pas une IA',
        local: true,
        simule: true,
        client: client,
      ),
    ]);
  } else {
    final store = LlmSettingsStore(
      file: File(env['ECLUSE_LLM_SETTINGS'] ??
          '${Directory.current.path}/ecluse_llms.local.json'),
      env: env,
    )..load();
    final avertissement = store.loadWarning;
    if (avertissement != null) stdout.writeln('Écluse démo : $avertissement');
    for (final a in store.catalogue.warnings) {
      stdout.writeln('Écluse démo : $a');
    }
    final defaut = store.catalogue.defaultChoice;
    if (defaut == null) {
      stderr.writeln(messageAucunLlm);
      exitCode = 1;
      return;
    }
    stdout.writeln('Écluse démo : LLM réels sur la molette : '
        '${store.catalogue.choices.map((c) => '${c.label} (${c.model})').join(', ')}'
        ' ; clés lues dans l\'environnement.');
    client = defaut.client;
    parametres = store;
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

  final audit = SessionAudit(simulee: client is ClientSimule);
  // Numérotation décalée par dossier (P2-652) : un jeton d'un autre dossier
  // est signalé au lieu d'être restauré avec la valeur d'une autre personne.
  final redactService = RedactService(client,
      reference: reference, audit: audit, numerotationDecalee: Random.secure());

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
    llms: molette,
    settings: parametres,
    // Choix propre à la démo : Word, Excel, LibreOffice et les présentations
    // sont en option dans Écluse (P2-777, D3 ; tableurs : P2-809, D4 ;
    // présentations : P2-1188). Une autre application ne les lit pas sans les
    // demander.
    formats: {
      ...formatsParDefaut,
      ...formatsBureautiques,
      ...formatsTableurs,
      ...formatsPresentations,
    },
  );
  stdout.writeln('Écluse démo : formats lus : texte, PDF ; en option, activés '
      'ici : Word (.docx), Excel (.xlsx), LibreOffice (.odt, .ods), '
      'présentations (.pptx, .odp)');

  final server =
      await shelf_io.serve(handler, InternetAddress.loopbackIPv4, port);
  stdout.writeln(
    'Écluse démo disponible sur http://${server.address.host}:${server.port}',
  );
}
