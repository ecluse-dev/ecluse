import 'dart:io';

import 'package:ecluse_audit/ecluse_audit.dart';

import 'scenario_structure_fictive.dart';

/// Régénère l'exemple versionné de l'export AIPD (P2-640) :
/// `dart run example/genere_exemple_aipd.dart` depuis `packages/ecluse_audit`.
/// `test/exemple_aipd_test.dart` échoue si les fichiers divergent du rendu.
void main() {
  final x = exportStructureFictive();
  File('example/aipd_structure_fictive.md')
      .writeAsStringSync(AipdRendu.markdownImprimable(x));
  File('example/aipd_structure_fictive.html')
      .writeAsStringSync(AipdRendu.html(x));
  stdout.writeln('exemple régénéré');
}
