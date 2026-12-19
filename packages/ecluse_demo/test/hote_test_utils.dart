import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' as demo;
import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:shelf/shelf.dart';

/// [demo.buildHandler] dont les requêtes reçoivent l'en-tête `Host:
/// localhost` quand le test n'en donne pas.
///
/// Depuis P2-433, le serveur de la démo refuse une requête sans `Host`
/// (`dart:io` en pose toujours un pour un navigateur). Les tests qui ne
/// portent pas sur cet en-tête l'importent à la place de celui du paquet
/// (`hide buildHandler`) ; les tests de l'en-tête lui-même
/// (`durcissements_serveurs_test.dart`, `securite_test.dart`) donnent
/// l'en-tête explicitement, que ce helper ne remplace jamais.
Handler buildHandler({
  required demo.RedactService redactService,
  required Directory webDirectory,
  demo.LlmCatalogue? llms,
  demo.LlmSettingsStore? settings,
  Set<IngestFormat> formats = formatsParDefaut,
}) {
  final handler = demo.buildHandler(
    redactService: redactService,
    webDirectory: webDirectory,
    llms: llms,
    settings: settings,
    formats: formats,
  );
  return (Request request) => handler(request.headers.containsKey('host')
      ? request
      : request.change(headers: {'host': 'localhost'}));
}
