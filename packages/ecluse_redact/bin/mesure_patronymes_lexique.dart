import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';

/// Fuite de patronymes homographes du lexique de formes verbales (P2-349,
/// mesure ; rien n'est changé dans `lib/`).
///
/// Pour chaque patronyme du fichier de l'INSEE qui s'écrit comme une forme du
/// lexique (homographe), une phrase synthétique « rdv avec PRENOM PATRONYME. »
/// tout en minuscules, puis « Rendez-vous avec Prenom Patronyme. » en casse
/// ordinaire, passe par `Ecluse.redact` sans puis avec le lexique. Un patronyme
/// est **en clair** si au moins un de ses caractères n'est sous aucune entité.
/// Un échantillon témoin de patronymes non homographes (graine fixe, même
/// taille) donne le niveau de fond. Les comptes sont aussi pondérés par les
/// naissances du fichier de l'INSEE. Sortie : des comptes, jamais un texte ;
/// les patronymes du fichier public de l'INSEE ne sont pas imprimés.
///
/// Chemin mesuré : `Ecluse.redact` (ce que reçoit le LLM).
///
/// Usage, depuis `packages/ecluse_redact` :
///   dart run bin/mesure_patronymes_lexique.dart LEXIQUE.txt.gz PATRONYMES.tsv.gz
Future<void> main(List<String> argv) async {
  if (argv.length < 2) {
    stderr.writeln('usage : mesure_patronymes_lexique LEXIQUE PATRONYMES');
    exitCode = 64;
    return;
  }
  List<String> lignes(String chemin) {
    final b = File(chemin).readAsBytesSync();
    return const LineSplitter()
        .convert(utf8.decode(chemin.endsWith('.gz') ? gzip.decode(b) : b));
  }

  final formes = {
    for (final l in lignes(argv[0]))
      if (l.trim().isNotEmpty && !l.startsWith('#')) l.trim()
  };
  final patronymes = <String, int>{};
  for (final l in lignes(argv[1])) {
    if (l.startsWith('#') || l.trim().isEmpty) continue;
    final p = l.split('\t');
    if (p.length < 2) continue;
    final n = int.tryParse(p[1]);
    if (n != null) patronymes[p[0].toLowerCase()] = n;
  }
  final naissances = patronymes.values.fold<int>(0, (a, b) => a + b);
  final homographes = [
    for (final e in patronymes.entries)
      if (formes.contains(e.key)) e.key
  ]..sort();
  final autres = [
    for (final e in patronymes.entries)
      if (!formes.contains(e.key)) e.key
  ]..sort();
  final hasard = Random(42)..nextInt(1);
  autres.shuffle(hasard);
  final temoins = autres.take(homographes.length).toList();
  final nHom = homographes.fold<int>(0, (a, p) => a + patronymes[p]!);
  print('patronymes INSEE : ${patronymes.length}, naissances $naissances');
  print(
      'homographes d\'une forme du lexique : ${homographes.length} patronymes, '
      '$nHom naissances '
      '(${(100 * nHom / naissances).toStringAsFixed(2)} %)');

  String cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  Future<bool> enClair(String texte, int debut, int fin, bool avec) async {
    final r = avec
        ? await Ecluse.redact(texte, formesVerbales: formes)
        : await Ecluse.redact(texte);
    final couverts = <int>{};
    for (final e in r.entities) {
      for (var i = e.start; i < e.end; i++) {
        couverts.add(i);
      }
    }
    for (var i = debut; i < fin; i++) {
      if (!couverts.contains(i)) return true;
    }
    return false;
  }

  const prenoms = ['marc', 'sophie', 'jean', 'claire'];
  for (final (nom, liste) in [
    ('homographes', homographes),
    ('témoin non homographe', temoins),
  ]) {
    for (final casse in ['minuscules', 'ordinaire']) {
      for (final avec in [false, true]) {
        var clair = 0;
        var clairPoids = 0;
        var poids = 0;
        for (var i = 0; i < liste.length; i++) {
          final p = liste[i];
          final pre = prenoms[i % prenoms.length];
          final texte = casse == 'minuscules'
              ? 'rdv avec $pre $p.'
              : 'Rendez-vous avec ${cap(pre)} ${cap(p)}.';
          final debut = texte.indexOf(casse == 'minuscules' ? p : cap(p),
              texte.indexOf(pre) + pre.length);
          final fin = debut + p.length;
          poids += patronymes[p]!;
          if (await enClair(texte, debut, fin, avec)) {
            clair++;
            clairPoids += patronymes[p]!;
          }
        }
        print('$nom, casse $casse, ${avec ? "avec" : "sans"} lexique : '
            '$clair / ${liste.length} patronymes en clair '
            '(${(100 * clair / liste.length).toStringAsFixed(1)} %), '
            '$clairPoids / $poids naissances '
            '(${(100 * clairPoids / poids).toStringAsFixed(1)} %)');
      }
    }
  }
}
