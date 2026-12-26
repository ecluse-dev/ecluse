import 'dart:io';

import 'package:ecluse_demo/src/verifie_dossier.dart';

/// Vérifie un dossier de preuve extrait (P2-1230) :
/// `dart run ecluse_demo:verifie_dossier <dossier>`.
void main(List<String> args) {
  exitCode = commandeVerifieDossier(args, sortie: stdout);
}
