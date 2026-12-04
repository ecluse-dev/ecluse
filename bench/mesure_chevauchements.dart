// Mesure P2-357 : chevauchements qui écrasent.
//
// Pourquoi : P2-351 et P2-352 ont été trouvées par hasard. Une entité candidate
// écartée par `resolveOverlaps` (la plus longue gagne) laissait des caractères
// que plus aucune entité retenue ne couvrait : une donnée voisine restait en
// clair. Cet outil compte ces caractères, par paire de types et par corpus.
//
// Chemin mesuré : `Ecluse.redact` pour ce qui est retenu (la liste finale
// `RedactResult.entities`, après toutes les étapes du produit) ; les candidats
// d'avant résolution sont relus en exécutant chacun des
// `Ecluse.defaultDetectors` sur le texte d'origine, puis en appliquant
// `resolveOverlaps` comme le fait `EcluseEngine`. Aucune ligne de `lib/` n'est
// modifiée : `defaultDetectors` et `resolveOverlaps` sont publics.
//
// Limites écrites : les candidats viennent du texte d'origine, pas de la « vue
// de détection » privée du moteur (normalisation de l'OCR, de la dictée) ni des
// détecteurs ajoutés en cours de route (identifiant à clé invalide, NIR à clé
// fausse, nombres dictés, patronymes de dossier). Un candidat n'existant que
// sur la vue n'est donc pas compté ; la mesure est un plancher pour ces corpus.
//
// Usage (depuis la racine du dépôt, après `melos bootstrap`) :
//   dart run --packages=.dart_tool/package_config.json \
//     bench/mesure_chevauchements.dart [--exemples] CORPUS.jsonl...
//   dart run --packages=.dart_tool/package_config.json \
//     bench/mesure_chevauchements.dart --phrases PHRASES.txt
//
// Sortie : par corpus puis par paire (type retenu > type écarté), le nombre de
// candidats écartés, le nombre de ceux qui laissent des caractères non couverts
// et le nombre de ces caractères (toutes les paires vues, zéro compris). `--exemples` ajoute, par case non nulle, le
// premier document (identifiant et étendues, jamais le texte). `--phrases`
// exécute des phrases synthétiques et imprime le détail avec le texte.
// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';

/// Un candidat avant résolution, avec son détecteur d'origine.
class _Cand {
  _Cand(this.e, this.detecteur);
  final DetectedEntity e;
  final String detecteur;
}

class _Case {
  int ecartes = 0;
  int avecReste = 0;
  int caracteres = 0;
  String? exemple;
}

class _Analyse {
  _Analyse(this.pairs, this.details);
  // clé « retenu > écarté » -> compteurs
  final Map<String, _Case> pairs;
  // une ligne par candidat écarté avec reste : (retenu, écarté, reste, étendues)
  final List<(String, String, int, String, String)> details;
}

Future<List<_Cand>> _candidats(String texte) async {
  final nt = NormalizedText.identity(texte);
  final tous = <_Cand>[];
  for (final d in Ecluse.defaultDetectors) {
    for (final e in await d.detect(nt)) {
      tous.add(
        _Cand(
          DetectedEntity(
            type: e.type,
            start: e.start,
            end: e.end,
            value: e.value,
            confidence: e.confidence,
            tier: d.tier,
            provenance: e.provenance,
          ),
          d.name,
        ),
      );
    }
  }
  return tous;
}

String _t(EntityType t) => t.name;

Future<_Analyse> _analyser(
  String texte,
  Map<String, _Case> cumul,
  String idDoc,
  bool exemples,
) async {
  final cands = await _candidats(texte);
  final retenusMoteur = resolveOverlaps([for (final c in cands) c.e]);
  final finales = (await Ecluse.redact(texte)).entities;
  final couvert = List<bool>.filled(texte.length + 1, false);
  for (final f in finales) {
    for (var i = f.start; i < f.end && i < couvert.length; i++) {
      couvert[i] = true;
    }
  }
  final details = <(String, String, int, String, String)>[];
  final idsRetenus = {for (final r in retenusMoteur) r};
  for (final c in cands) {
    if (idsRetenus.contains(c.e)) continue; // retenu : pas écarté
    // Candidat écarté : qui l'a battu (le retenu qui le recouvre le plus).
    DetectedEntity? vainqueur;
    var meilleur = 0;
    for (final r in retenusMoteur) {
      final a = r.start > c.e.start ? r.start : c.e.start;
      final b = r.end < c.e.end ? r.end : c.e.end;
      if (b - a > meilleur) {
        meilleur = b - a;
        vainqueur = r;
      }
    }
    var reste = 0;
    int? debut;
    final plages = <String>[];
    for (var i = c.e.start; i <= c.e.end; i++) {
      final nu = i < c.e.end && i < couvert.length && !couvert[i];
      if (nu) {
        reste++;
        debut ??= i;
      } else if (debut != null) {
        plages.add('$debut-$i');
        debut = null;
      }
    }
    final cle =
        '${vainqueur == null ? "aucun" : _t(vainqueur.type)}'
        ' > ${_t(c.e.type)}';
    final k = cumul.putIfAbsent(cle, _Case.new);
    k.ecartes++;
    if (reste > 0) {
      k.avecReste++;
      k.caracteres += reste;
      if (exemples && k.exemple == null) {
        k.exemple = '$idDoc ${plages.join(",")} (${c.detecteur})';
      }
      details.add((
        vainqueur == null ? 'aucun' : _t(vainqueur.type),
        _t(c.e.type),
        reste,
        plages.join(','),
        c.detecteur,
      ));
    }
  }
  return _Analyse(cumul, details);
}

Future<void> main(List<String> argv) async {
  final exemples = argv.contains('--exemples');
  final iPhr = argv.indexOf('--phrases');
  if (iPhr >= 0) {
    final lignes = File(
      argv[iPhr + 1],
    ).readAsLinesSync().where((l) => l.trim().isNotEmpty && !l.startsWith('#'));
    for (final l in lignes) {
      final texte = l.replaceAll(r'\n', '\n');
      final cumul = <String, _Case>{};
      final r = await _analyser(texte, cumul, 'phrase', false);
      final masque = (await Ecluse.redact(texte)).maskedText;
      stdout.writeln('TEXTE   : ${texte.replaceAll("\n", "⏎")}');
      stdout.writeln('MASQUÉ  : ${masque.replaceAll("\n", "⏎")}');
      if (r.details.isEmpty) {
        stdout.writeln('RESTE   : aucun caractère écarté non couvert');
      }
      for (final (v, e, n, p, d) in r.details) {
        final plages = p
            .split(',')
            .map((x) => x.split('-').map(int.parse).toList())
            .map((x) => texte.substring(x[0], x[1]))
            .join(' | ');
        stdout.writeln(
          'RESTE   : $v > $e ($d), $n car. non couverts : '
          '« $plages »',
        );
      }
      stdout.writeln();
    }
    return;
  }
  final chemins = [
    for (final a in argv)
      if (!a.startsWith('--')) a,
  ];
  var totalCar = 0;
  var totalCas = 0;
  for (final chemin in chemins) {
    final cumul = <String, _Case>{};
    var docs = 0;
    var docsAvecReste = 0;
    var refuses = 0;
    for (final ligne in File(chemin).readAsLinesSync()) {
      if (ligne.trim().isEmpty) continue;
      final doc = jsonDecode(ligne) as Map<String, dynamic>;
      final texte = doc['text'] as String?;
      if (texte == null) continue;
      docs++;
      final avant = cumul.values.fold<int>(0, (s, c) => s + c.avecReste);
      try {
        await _analyser(texte, cumul, '${doc['id'] ?? docs}', exemples);
      } on TableauAmbiguException {
        // Refus explicite du produit (règle 4) : rien n'est envoyé, rien à
        // mesurer. Compté, jamais ignoré en silence.
        refuses++;
        continue;
      }
      if (cumul.values.fold<int>(0, (s, c) => s + c.avecReste) > avant) {
        docsAvecReste++;
      }
    }
    final ecartes = cumul.values.fold<int>(0, (s, c) => s + c.ecartes);
    final car = cumul.values.fold<int>(0, (s, c) => s + c.caracteres);
    totalCar += car;
    totalCas += cumul.values.fold<int>(0, (s, c) => s + c.avecReste);
    stdout.writeln(
      '## ${chemin.split("/").last} : $docs documents ($refuses refusés), '
      '$ecartes candidats écartés, $docsAvecReste documents avec reste, '
      '$car caractères non couverts',
    );
    final cles = cumul.keys.toList()..sort();
    for (final k in cles) {
      final c = cumul[k]!;
      stdout.writeln(
        '  $k : écartés ${c.ecartes}, avec reste ${c.avecReste}, '
        '${c.caracteres} car.'
        '${c.exemple != null ? "  [ex. ${c.exemple}]" : ""}',
      );
    }
  }
  stdout.writeln(
    'TOTAL : $totalCas candidats écartés laissant du texte non '
    'couvert, $totalCar caractères',
  );
}
