import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_reference/ecluse_reference.dart';

/// Rejoue le fil rouge de la démo (texte → aperçu → envoi → restauration →
/// rapport DPO → export AIPD) sans réseau, avec un texte fictif et un LLM
/// simulé. Code de sortie 1 si une valeur détectée est retrouvée dans un
/// export, ou si la restauration est incomplète (refus explicite, règle 4).
///
/// Charge la référence publique comme `bin/serve.dart` (P2-650) ; si le
/// dossier est introuvable, le fil rouge tourne quand même et le dit en tête
/// de sortie (règle 4).
Future<void> main() async {
  final dossier = dossierReference(
    Platform.environment,
    script: Platform.script,
    repertoireCourant: Directory.current.path,
  );
  EcluseReference? reference;
  if (Directory(dossier).existsSync()) {
    reference = EcluseReference(fileAssets(assetsDir: dossier));
    await reference.preload();
    await reference.rareDiseases.load();
    await reference.firstNameFrequencies.load();
  }
  final res = await jouerFilRouge(reference: reference);
  stdout.write(rendreFilRouge(res));
  if (res.valeursDansLesExports != 0 ||
      !res.restaurationComplete ||
      !res.rapportAutonome) {
    exitCode = 1;
  }
}
