/// Mesure du masquage étendu (P2-1023, P2-1024, P2-1025) sur un corpus JSONL, par le chemin
/// `Ecluse.redact` (chaîne complète, sans dossier).
///
/// ```bash
/// python3 bench/generate_corpus_temoins_dates_heures.py --out /tmp/t.jsonl
/// dart run bench/mesure_masquage_etendu.dart /tmp/t.jsonl [--cas]
/// ```
///
/// Communes et pays (P2-1024) :
/// `python3 bench/generate_corpus_temoins_communes_pays.py`.
/// Organisations (P2-1025) :
/// `python3 bench/generate_corpus_temoins_organisations.py`.
///
/// Pour chaque ligne, masque sans puis avec les familles du corpus (ou celles
/// de `--familles=dates,heures,communes,pays,organisations`). Publie :
/// entités perdues et restaurations fausses (attendu : 0) ; volume ajouté par
/// famille ; et, si le corpus est annoté (`famille`, `valeurs`), le rappel
/// (valeur entièrement couverte) et les faux positifs (phrase témoin où
/// l'option masque une valeur de sa famille). `--cas` écrit les écarts : à
/// réserver à un corpus synthétique.
library;

import 'dart:convert';
import 'dart:io';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';

const _types = [
  EntityType.date,
  EntityType.heure,
  EntityType.lieu,
  EntityType.organisation,
];

Future<void> main(List<String> args) async {
  final cas = args.contains('--cas');
  final choix = args
      .where((a) => a.startsWith('--familles='))
      .expand((a) => a.substring('--familles='.length).split(','))
      .map(FamilleEtendue.values.byName)
      .toSet();
  var lignes = 0, perdues = 0, fausses = 0;
  final ajouts = <EntityType, int>{};
  final total = <String, int>{}, bons = <String, int>{};
  final liaisons = <String, int>{};
  final ecarts = <String>[];
  for (final ligne in File(args.first).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final doc = jsonDecode(ligne) as Map<String, dynamic>;
    final texte = doc['text'] as String;
    lignes++;
    final famille = doc['famille'] as String?;
    final genre = famille?.split('_').last;
    final etendu = choix.isNotEmpty
        ? choix
        : genre == 'organisation'
        ? const {FamilleEtendue.organisations}
        : genre == 'commune' || genre == 'pays'
        ? const {FamilleEtendue.communes, FamilleEtendue.pays}
        : const {FamilleEtendue.dates, FamilleEtendue.heures};
    final sans = await Ecluse.redact(texte);
    final avec = await Ecluse.redact(texte, etendu: etendu);
    perdues += sans.entities.where((e) => !avec.entities.contains(e)).length;
    if (Ecluse.restore(avec.maskedText, avec.mapping) != texte) fausses++;
    for (final e in avec.entities) {
      if (_types.contains(e.type) && !sans.entities.contains(e)) {
        ajouts[e.type] = (ajouts[e.type] ?? 0) + 1;
      }
    }
    if (famille == null) continue;
    final type = switch (genre) {
      'organisation' => EntityType.organisation,
      'date' => EntityType.date,
      'heure' => EntityType.heure,
      _ => EntityType.lieu,
    };
    if (famille.startsWith('temoin')) {
      total[famille] = (total[famille] ?? 0) + 1;
      final pris = avec.entities.where((e) => e.type == type).toList();
      if (pris.isEmpty) {
        bons[famille] = (bons[famille] ?? 0) + 1;
      } else {
        ecarts.add('$famille\t$texte\t${pris.map((e) => e.value).toList()}');
      }
      continue;
    }
    var depuis = 0;
    for (final valeur in (doc['valeurs'] as List).cast<String>()) {
      var debut = texte.indexOf(valeur, depuis);
      if (debut < 0) debut = texte.indexOf(valeur);
      final fin = debut + valeur.length;
      depuis = fin;
      // Couverte : chaque caractère non blanc est dans une entité.
      var couverte = true;
      var chiffres = true;
      for (var i = debut; i < fin; i++) {
        if (texte[i].trim().isEmpty) continue;
        if (!avec.entities.any((e) => e.start <= i && i < e.end)) {
          couverte = false;
          if (RegExp(r'[0-9]').hasMatch(texte[i])) chiffres = false;
        }
      }
      // Seconde lecture : tous les chiffres sont masqués, seul un mot de
      // liaison d'une plage (« 9h-12h », « 8 h à 12 h ») peut rester.
      if (!couverte && chiffres && RegExp(r'[0-9]').hasMatch(valeur)) {
        liaisons[famille] = (liaisons[famille] ?? 0) + 1;
      }
      total[famille] = (total[famille] ?? 0) + 1;
      if (genre == 'commune' || genre == 'pays' || genre == 'organisation') {
        final f = '$famille/${doc['forme']}';
        total[f] = (total[f] ?? 0) + 1;
        if (couverte) bons[f] = (bons[f] ?? 0) + 1;
      }
      if (couverte) {
        bons[famille] = (bons[famille] ?? 0) + 1;
      } else {
        ecarts.add('$famille\t${doc['forme']}\t$valeur\t$texte');
      }
    }
  }
  stdout.writeln(
    '$lignes lignes ; entités perdues option allumée : $perdues ; '
    'restaurations fausses : $fausses',
  );
  stdout.writeln(
    'entités ajoutées : ${[for (final t in _types) '${t.name} ${ajouts[t] ?? 0}'].join(', ')}',
  );
  for (final f in total.keys) {
    final n = total[f]!, ok = bons[f] ?? 0;
    stdout.writeln(
      f.startsWith('temoin')
          ? '$f : faux positifs ${n - ok} / $n '
                '(${(100 * (n - ok) / n).toStringAsFixed(1)} %)'
          : '$f : rappel $ok / $n (${(100 * ok / n).toStringAsFixed(1)} %) ; '
                'chiffres tous masqués : ${ok + (liaisons[f] ?? 0)} / $n '
                '(${(100 * (ok + (liaisons[f] ?? 0)) / n).toStringAsFixed(1)} %)',
    );
  }
  if (cas) ecarts.forEach(stdout.writeln);
}
