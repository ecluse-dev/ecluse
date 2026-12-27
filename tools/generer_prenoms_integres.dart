// Génère `packages/ecluse_reference/lib/src/prenoms_effectifs_integres.dart`
// à partir de l'asset `first_names_effectifs.tsv.gz` (P2-615, décision 133).
//
// Pourquoi : la bibliothèque `ecluse_redact` ne peut pas lire un asset sans
// l'application (décision P2-151, aucun accès disque caché). Pour que
// `Ecluse.redact` masque « Prénom INSEE + Nom » sans argument (décision 132),
// la table des prénoms d'effectif >= 20 est compilée dans le code Dart.
//
// Pur Dart, aucune dépendance, aucun réseau : lit l'asset du dépôt (produit
// par `tools/build_prenoms_effectifs.py`), écrit un fichier déterministe.
// Un test (`prenoms_integres_test.dart`) échoue si le fichier généré et
// l'asset divergent : relancer ce script après tout changement de l'asset.
//
// Usage, depuis la racine du dépôt :
//     dart run tools/generer_prenoms_integres.dart
//
// Avec `--verifier`, n'écrit rien et sort en erreur si le fichier versionné
// n'est pas celui que l'asset produirait.

import 'dart:convert';
import 'dart:io';

const int seuil = 20;

/// P2-1466 : effectif minimal des prénoms rares, compilés sans leur effectif
/// (ils ne servent qu'à reconnaître une signature, jamais au score).
const int seuilRare = 5;
const String asset =
    'packages/ecluse_reference/assets/first_names_effectifs.tsv.gz';
const String sortie =
    'packages/ecluse_reference/lib/src/prenoms_effectifs_integres.dart';

String genere() {
  final lignes = utf8
      .decode(gzip.decode(File(asset).readAsBytesSync()))
      .split('\n');
  var source = '';
  final corps = StringBuffer();
  final rares = StringBuffer();
  var n = 0;
  var nRares = 0;
  for (final ligne in lignes) {
    if (ligne.isEmpty) continue;
    if (ligne.startsWith('#')) {
      if (ligne.startsWith('# Source')) source = ligne.substring(1).trim();
      continue;
    }
    final champs = ligne.split('\t');
    final effectif = champs.length == 2 ? int.tryParse(champs[1]) : null;
    if (effectif == null) {
      // Refus explicite (règle 4 de CLAUDE.md) ; la ligne n'est pas recopiée.
      stderr.writeln('$asset : ligne illisible, génération refusée.');
      exit(2);
    }
    if (effectif < seuilRare) continue;
    if (champs[0].contains("'") ||
        champs[0].contains('\\') ||
        champs[0].contains(r'$')) {
      stderr.writeln('$asset : caractère interdit dans un prénom, refus.');
      exit(2);
    }
    if (effectif < seuil) {
      rares.write('${champs[0]}\n');
      nRares++;
    } else {
      corps.write("${champs[0]}\t$effectif\n");
      n++;
    }
  }
  if (source.isEmpty) {
    stderr.writeln('$asset : ligne « # Source » absente, génération refusée.');
    exit(2);
  }
  return '// GÉNÉRÉ par `dart run tools/generer_prenoms_integres.dart` : ne pas\n'
      '// modifier à la main (P2-615, décision 133). Les effectifs des prénoms de\n'
      "// l'INSEE d'effectif cumulé >= $seuil, tirés de\n"
      '// `assets/first_names_effectifs.tsv.gz`. $n prénoms.\n'
      '// $source\n'
      '//\n'
      '// Format : « PRENOM<tabulation>effectif », une ligne par prénom, trié,\n'
      '// prénoms normalisés par `normName`. Lu paresseusement par\n'
      '// `FirstNameFrequencies.integre()`.\n'
      '\n'
      '/// Effectif minimal des prénoms de [prenomsEffectifsIntegres].\n'
      'const int prenomsEffectifsIntegresSeuil = $seuil;\n'
      '\n'
      '/// Nombre de prénoms de [prenomsEffectifsIntegres].\n'
      'const int prenomsEffectifsIntegresNombre = $n;\n'
      '\n'
      "/// Table brute, une ligne `PRENOM\\teffectif` par prénom.\n"
      "const String prenomsEffectifsIntegres = r'''\n$corps''';\n"
      '\n'
      '/// P2-1466 : $nRares prénoms d\'effectif cumulé de $seuilRare à '
      '${seuil - 1}, un par ligne,\n'
      '/// sans effectif.\n'
      "const String prenomsRaresIntegres = r'''\n$rares''';\n";
}

void main(List<String> args) {
  final contenu = genere();
  if (args.contains('--verifier')) {
    final actuel = File(sortie).existsSync()
        ? File(sortie).readAsStringSync()
        : '';
    if (actuel != contenu) {
      stderr.writeln(
        '$sortie ne correspond pas à $asset : relancer le script.',
      );
      exit(1);
    }
    stdout.writeln('$sortie à jour.');
    return;
  }
  File(sortie).writeAsStringSync(contenu);
  stdout.writeln('$sortie écrit.');
}
