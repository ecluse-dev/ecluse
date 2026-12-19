// Mesure P2-758 (isolement) : durée de chaque détecteur par défaut sur un
// document, quand une étape de `tool/mesure_latence.dart` dépasse 5 s. Ne
// corrige rien.
//
// Chemin mesuré : `Ecluse.defaultDetectors`, chaque détecteur appelé seul sur
// `NormalizedText.identity(texte)`. Ce n'est PAS `Ecluse.redact` : la vue de
// détection, les détecteurs de référence (prénoms INSEE, maladies rares), la
// résolution des chevauchements et la pose des jetons n'y sont pas, donc la
// somme ne vaut pas la durée de `masquage_texte`. Sert à désigner le
// détecteur qui domine, pas à chiffrer l'étape.
//
// Deuxième partie : `Ecluse.redact` du même texte, avec ou sans chacune des
// trois options que la démo passe (`prenomsInsee`, `maladiesRares`,
// `riskReference`), pour dire laquelle porte la durée que les détecteurs seuls
// n'expliquent pas. Chemin mesuré : `Ecluse.redact`, un `Dossier` neuf par
// passe, comme `RedactService.process` pour le texte (sans la consigne).
//
// Sortie : TSV `détecteur ou variante, médiane_ms, pire_ms, entités`, jamais
// un texte.
//
// Usage (depuis packages/ecluse_demo ; document : bench/generate_documents_latence.py) :
//   dart run tool/mesure_latence_detecteurs.dart DOCUMENT.txt [PASSES]
import 'dart:io';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';

Future<void> main(List<String> args) async {
  if (args.isEmpty || args.length > 2) {
    stderr.writeln('usage : mesure_latence_detecteurs DOCUMENT.txt [PASSES]');
    exitCode = 64;
    return;
  }
  final passes = args.length > 1 ? int.parse(args[1]) : 5;
  final texte = File(args[0]).readAsStringSync();
  stdout.writeln('detecteur\tmediane_ms\tpire_ms\tentites');
  for (final d in Ecluse.defaultDetectors) {
    final us = <int>[];
    var n = 0;
    for (var k = 0; k < passes; k++) {
      final c = Stopwatch()..start();
      final r = await d.detect(NormalizedText.identity(texte));
      c.stop();
      us.add(c.elapsedMicroseconds);
      n = r.length;
    }
    us.sort();
    stdout
        .writeln('${d.name}\t${(us[us.length ~/ 2] / 1000).toStringAsFixed(1)}'
            '\t${(us.last / 1000).toStringAsFixed(1)}\t$n');
  }
  final ref =
      EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
  await ref.preload();
  await ref.rareDiseases.load();
  await ref.firstNameFrequencies.load();
  final prenoms = PrenomsInsee(ref.firstNameFrequencies);
  final variantes = <String, Future<RedactResult> Function(Dossier)>{
    'redact_sans_option': (d) => Ecluse.redact(texte, dossier: d),
    'redact_prenoms_insee': (d) =>
        Ecluse.redact(texte, dossier: d, prenomsInsee: prenoms),
    'redact_maladies_rares': (d) =>
        Ecluse.redact(texte, dossier: d, maladiesRares: ref.rareDiseases),
    'redact_risque': (d) =>
        Ecluse.redact(texte, dossier: d, riskReference: ref),
    'redact_tout_comme_la_demo': (d) => Ecluse.redact(texte,
        dossier: d,
        riskReference: ref,
        maladiesRares: ref.rareDiseases,
        prenomsInsee: prenoms),
  };
  for (final e in variantes.entries) {
    final us = <int>[];
    var n = 0;
    for (var k = 0; k < passes; k++) {
      final d = Dossier(regle: RegleNoms.inclusion);
      final c = Stopwatch()..start();
      final r = await e.value(d);
      c.stop();
      d.fermer();
      us.add(c.elapsedMicroseconds);
      n = r.entities.length;
    }
    us.sort();
    stdout.writeln('${e.key}\t${(us[us.length ~/ 2] / 1000).toStringAsFixed(1)}'
        '\t${(us.last / 1000).toStringAsFixed(1)}\t$n');
  }
}
