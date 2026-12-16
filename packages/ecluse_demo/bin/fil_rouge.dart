import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';

/// Rejoue le fil rouge de la démo (texte → aperçu → envoi → restauration →
/// rapport DPO → export AIPD) sans réseau, avec un texte fictif et un LLM
/// simulé. Code de sortie 1 si une valeur détectée est retrouvée dans un
/// export, ou si la restauration est incomplète (refus explicite, règle 4).
Future<void> main() async {
  final res = await jouerFilRouge();
  stdout.write(rendreFilRouge(res));
  if (res.valeursDansLesExports != 0 ||
      !res.restaurationComplete ||
      !res.rapportAutonome) {
    exitCode = 1;
  }
}
