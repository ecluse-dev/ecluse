import 'dart:convert';
import 'dart:io';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';

/// Forme d'un jeton produit par `Ecluse.redact` : `[NOM_1]`, `[EMAIL_2]`…
final RegExp _jeton = RegExp(r'\[[A-Z_]+_\d+(?:\.\d+)?\]');

/// Jeton qui protège un passage de forme jeton du texte d'origine (P2-400,
/// reprise 1) : il remplace un passage plus court ou plus long, donc il décale
/// les positions comme une entité.
final RegExp _jetonDeLitteral = RegExp(r'\[LITTERAL_\d+\]');

/// Associe chaque entité au jeton qui la remplace dans [masque].
///
/// Le texte masqué est le texte d'origine où chaque entité (triées, sans
/// chevauchement) est remplacée par un jeton : le jeton de l'entité i commence
/// à (position d'origine - décalage cumulé) dans le texte masqué, ce qui évite
/// de les retrouver par recherche (un jeton littéral du texte d'origine ne
/// peut pas être pris pour un jeton produit). Avec [texte] et [table], les
/// passages de forme jeton remplacés par `[LITTERAL_n]` entrent dans le
/// décalage : la valeur du jeton dans [table] dit ce qu'il a remplacé. Une
/// entité dont le jeton n'est pas retrouvé est omise : l'appelant compare les
/// longueurs.
List<Map<String, dynamic>> mentionsAvecJeton(
  String masque,
  List<DetectedEntity> entites, {
  String? texte,
  TableDeCorrespondance? table,
}) {
  final sortie = <Map<String, dynamic>>[];
  var curseur = 0;
  var position = 0;
  final avecLitteraux = texte != null &&
      table != null &&
      table.jetons.any((j) => j.startsWith('[LITTERAL_'));
  for (final e in entites) {
    if (avecLitteraux) {
      // Parcours simultané de l'intervalle d'origine et du masqué.
      var o = curseur;
      while (o < e.start) {
        final l = _jetonDeLitteral.matchAsPrefix(masque, position);
        final valeur = l == null ? null : table[l.group(0)!];
        if (valeur != null &&
            o + valeur.length <= e.start &&
            texte.startsWith(valeur, o)) {
          o += valeur.length;
          position = l!.end;
        } else {
          o++;
          position++;
        }
      }
    } else {
      position += e.start - curseur;
    }
    final m = _jeton.matchAsPrefix(masque, position);
    if (m != null) {
      position = m.end;
      sortie.add({
        'type': e.type.name,
        'start': e.start,
        'end': e.end,
        'jeton': m.group(0),
      });
    }
    curseur = e.end;
  }
  return sortie;
}

/// Mesure l'état actuel sur un corpus de dossiers
/// (`bench/generate_corpus_dossiers.py`) : chaque document est masqué
/// **séparément** par `Ecluse.redact`, puis restauré avec la table de ce
/// même appel. Aucun état n'est partagé entre les documents, c'est ce que
/// l'on veut mesurer.
///
/// Écrit une ligne par document, au format attendu par
/// `bench/score_dossiers.py` :
/// `{"id", "mentions": [{"type","start","end","jeton"}], "restaure": bool}`.
/// `restaure` vaut vrai quand le texte masqué puis restauré est identique à
/// l'original, octet pour octet.
///
/// Avec `--dossier` (P2-06), les documents d'un même dossier sont masqués avec
/// un même [Dossier] (clé `dossier` du corpus) et restaurés par ce dossier ;
/// sans, un appel par document, état d'avant. Avec `--regle=n2` (P2-13, implique
/// `--dossier`), les dossiers utilisent la fusion par inclusion entre documents
/// (`RegleNoms.inclusion`) au lieu de N1 (défaut).
///
/// Avec `--prenoms-insee` (P2-149), l'option `prenomsInsee` est active au
/// seuil par défaut.
///
/// Avec `--patronymes=<fichier.json>` (P2-243, implique `--dossier`), chaque
/// dossier reçoit une liste de patronymes de l'application
/// (`Dossier(patronymesConnus: …)`), lue dans le fichier produit par
/// `bench/export_patronymes_dossiers.py` : `commun` pour tous, plus `ajoute` et
/// moins `retire` par identifiant de dossier. Sans l'option, aucune liste.
///
/// Usage :
///   dart run bin/run_dossiers_bench.dart [--dossier|--regle=n2] [--prenoms-insee] [--patronymes=`<liste.json>`] `<corpus.jsonl>` `<sortie.jsonl>`
Future<void> main(List<String> arguments) async {
  final regleN2 = arguments.contains('--regle=n2');
  final fichierListe = [
    for (final a in arguments)
      if (a.startsWith('--patronymes=')) a.substring('--patronymes='.length)
  ];
  final avecDossier =
      arguments.contains('--dossier') || regleN2 || fichierListe.isNotEmpty;
  final listes = fichierListe.isEmpty
      ? null
      : jsonDecode(File(fichierListe.first).readAsStringSync())
          as Map<String, dynamic>;
  PatronymesConnus? listePour(Object? dossier) {
    if (listes == null) return null;
    final commun = {for (final n in listes['commun'] as List) n as String};
    final propre = (listes['par_dossier'] as Map<String, dynamic>)['$dossier']
        as Map<String, dynamic>?;
    if (propre != null) {
      commun.removeAll([for (final n in propre['retire'] as List) n as String]);
      commun.addAll([for (final n in propre['ajoute'] as List) n as String]);
    }
    return PatronymesConnus(commun);
  }

  PrenomsInsee? prenoms;
  if (arguments.contains('--prenoms-insee')) {
    final effectifs =
        EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'))
            .firstNameFrequencies;
    await effectifs.load();
    prenoms = PrenomsInsee(effectifs);
  }
  final args = [
    for (final a in arguments)
      if (a != '--dossier' &&
          a != '--regle=n2' &&
          a != '--prenoms-insee' &&
          !a.startsWith('--patronymes='))
        a
  ];
  if (args.length != 2) {
    stderr.writeln(
        'Usage : dart run bin/run_dossiers_bench.dart [--dossier|--regle=n2] '
        '[--patronymes=<liste.json>] <corpus.jsonl> <sortie.jsonl>');
    exitCode = 64;
    return;
  }
  final dossiers = <Object?, Dossier>{};
  final sink = File(args[1]).openWrite();
  var documents = 0;
  var mentions = 0;
  var nonRestaures = 0;
  var sansJeton = 0;

  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final doc = jsonDecode(ligne) as Map<String, dynamic>;
    final texte = doc['text'] as String;

    final dossier = avecDossier
        ? dossiers.putIfAbsent(
            doc['dossier'],
            () => Dossier(
                regle:
                    regleN2 ? RegleNoms.inclusion : RegleNoms.identiteComplete,
                patronymesConnus: listePour(doc['dossier'])))
        : null;
    final resultat =
        await Ecluse.redact(texte, dossier: dossier, prenomsInsee: prenoms);
    final restaure = dossier != null
        ? dossier.restore(resultat.maskedText)
        : Ecluse.restore(resultat.maskedText, resultat.mapping);
    final identique = restaure == texte;
    if (!identique) nonRestaures++;

    final sortie = mentionsAvecJeton(resultat.maskedText, resultat.entities,
        texte: texte, table: resultat.mapping);
    if (sortie.length != resultat.entities.length) {
      sansJeton += resultat.entities.length - sortie.length;
      stderr.writeln('ALERTE : jeton introuvable (document ${doc['id']})');
    }
    sink.writeln(jsonEncode(
        {'id': doc['id'], 'mentions': sortie, 'restaure': identique}));
    documents++;
    mentions += sortie.length;
  }

  await sink.flush();
  await sink.close();
  stdout.writeln(
      'Ecluse redact (${avecDossier ? 'avec dossier' : 'un appel par document'}) : $documents '
      'documents, $mentions mentions -> ${args[1]}');
  if (nonRestaures > 0) {
    stdout.writeln('  restaurations non identiques : $nonRestaures');
  }
  if (sansJeton > 0) {
    stderr.writeln('ATTENTION : $sansJeton entité(s) sans jeton retrouvé ; '
        'mesure à ne pas interpréter.');
    exitCode = 1;
  }
}
