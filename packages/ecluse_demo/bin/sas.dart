import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

/// Lance le sas Écluse local utilisé par le mod Claude Code `ecluse-sas`.
///
/// N'appelle aucun LLM et ne demande aucune clé : il masque et restaure
/// seulement. Écoute uniquement sur 127.0.0.1.
///
/// Option `--dates-deduites` : masque aussi les dates de naissance déduites
/// d'un âge (« Mme X, 14/03/1958, 68 ans »). Désactivée par défaut
/// (décision 94) ; l'état est affiché au démarrage.
///
/// Variable d'environnement : `ECLUSE_SAS_PORT` (défaut `8787`).
Future<void> main(List<String> args) async {
  final bool datesDeduites;
  try {
    datesDeduites = optionDatesDeduites(args);
  } on FormatException catch (e) {
    stderr.writeln('Écluse sas : ${e.message}');
    exitCode = 64;
    return;
  }
  final port =
      int.tryParse(Platform.environment['ECLUSE_SAS_PORT'] ?? '') ?? 8787;
  final server = await shelf_io.serve(
    buildSasHandler(store: SasStore(datesDeduites: datesDeduites)),
    InternetAddress.loopbackIPv4,
    port,
  );
  stdout.writeln(
    'Écluse sas disponible sur http://${server.address.host}:${server.port}',
  );
  stdout.writeln('Écluse sas : dates de naissance déduites d\'un âge : '
      '${datesDeduites ? 'masquées' : 'NON masquées '
          '(option --dates-deduites)'}');
}
