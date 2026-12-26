// Génère `packages/ecluse_redact/lib/src/heuristics/patronymes_frequents.dart`
// à partir de l'asset `patronymes_effectifs.tsv.gz` (P2-1177).
//
// Pourquoi : en minuscules ou en capitales, le mot derrière un numéro de
// chambre n'est un nom que s'il est un patronyme de l'Insee, et `ecluse_redact`
// ne lit aucun asset sans l'application (décision P2-151). Même procédé que la
// table des prénoms (P2-615, décision 133).
//
// Pur Dart, aucune dépendance, aucun réseau. Un test échoue si le fichier
// généré et l'asset divergent : relancer ce script après tout changement.
//
// Usage, depuis la racine du dépôt :
//     dart run tools/generer_patronymes_frequents.dart
//
// Avec `--verifier`, n'écrit rien et sort en erreur si le fichier versionné
// n'est pas celui que l'asset produirait.

import 'dart:convert';
import 'dart:io';

/// Naissances (1891-2000) à partir desquelles un patronyme est dans la table.
const int seuil = 100;

/// À partir de là, un nom qui est aussi une commune reste lu comme un nom.
const int seuilFrequent = 5000;

const String asset =
    'packages/ecluse_reference/assets/patronymes_effectifs.tsv.gz';
const String sortie =
    'packages/ecluse_redact/lib/src/heuristics/patronymes_frequents.dart';

String genere() {
  var source = '';
  final frequents = <String>[];
  final autres = <String>[];
  final forme = RegExp(r'^[A-Z0-9 ]+$');
  for (final ligne
      in utf8.decode(gzip.decode(File(asset).readAsBytesSync())).split('\n')) {
    if (ligne.isEmpty) continue;
    if (ligne.startsWith('#')) {
      if (ligne.startsWith('# Source')) source = ligne.substring(1).trim();
      continue;
    }
    final champs = ligne.split('\t');
    final effectif = champs.length == 2 ? int.tryParse(champs[1]) : null;
    if (effectif == null || !forme.hasMatch(champs[0])) {
      // Refus explicite (règle 4 de CLAUDE.md) ; la ligne n'est pas recopiée.
      stderr.writeln('$asset : ligne illisible, génération refusée.');
      exit(2);
    }
    if (effectif < seuil) continue;
    (effectif >= seuilFrequent ? frequents : autres).add(champs[0]);
  }
  if (source.isEmpty || frequents.isEmpty) {
    stderr.writeln('$asset : contenu inattendu, génération refusée.');
    exit(2);
  }
  String table(String nom, List<String> valeurs) =>
      "const String $nom = '''\n${valeurs.join('\n')}''';\n";
  return '// FICHIER GENERE par tools/generer_patronymes_frequents.dart : ne pas\n'
      '// le modifier a la main.\n'
      '//\n'
      '// $source\n'
      '//\n'
      '// Interne au paquet : non exporte par `ecluse_redact.dart`.\n'
      '\n'
      '/// Patronymes de $seuilFrequent naissances et plus.\n'
      '${table('patronymesTresFrequents', frequents)}'
      '\n'
      '/// Patronymes de $seuil à ${seuilFrequent - 1} naissances.\n'
      '${table('patronymesCourants', autres)}';
}

void main(List<String> args) {
  final attendu = genere();
  if (args.contains('--verifier')) {
    final fichier = File(sortie);
    if (!fichier.existsSync() || fichier.readAsStringSync() != attendu) {
      stderr.writeln('$sortie : différent de ce que produit l\'asset.');
      exit(1);
    }
    return;
  }
  File(sortie).writeAsStringSync(attendu);
}
