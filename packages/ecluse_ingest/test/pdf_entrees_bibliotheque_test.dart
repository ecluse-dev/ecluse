import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';

/// P2-605 (décision 128), réserve M1e de la sonde de #993 : aucune autre
/// entrée de `pdf_graphics` que `PdfTextExtractor` ne peut exécuter une page
/// avant le jugement de la marche.
///
/// La garde M1 de P2-603 (`pdf_extraction_apres_jugement_test.dart`) ne
/// cherche que le nom `PdfTextExtractor` et ne compte que les appels à
/// `_extract`. Le mutant M1e de la sonde exécutait la page par
/// `PdfInterpreter(...).drawPage(page)` avant `_checkDecodedSize` : la
/// bibliothèque faisait le même travail, sans passer par ce nom, et les
/// quatre tests de la garde restaient verts. Sur une page légère, rien
/// d'autre ne le voyait (seuls des seuils de 5 s et le filet de 60 s
/// tombaient, sur les pages lourdes).
///
/// Garde sans horloge, par liste blanche : tout nom public exporté par
/// `pdf_graphics` (classes, énumérations, types, fonctions de premier
/// niveau, lus dans les sources de la version fixée du paquet) qui
/// apparaît dans `lib/` doit être un nom relu ici, qui n'exécute pas de
/// contenu de page. `PdfInterpreter`, un `PdfDevice`, `PdfDocumentAi`, la
/// détection de scans ou un enregistreur ajoutés à `lib/` font échouer le
/// test ; il faut alors les relire et les justifier ici. Les imports de
/// `package:pdf_graphics/src/…` et les imports préfixés (`as g`) sont
/// refusés (ils passeraient sous la liste).
///
/// Limite : une exécution déclenchée par une méthode d'un objet déjà
/// permis (par exemple `PdfFontInfo`) n'est pas vue par cette garde ; aucune
/// n'exécute une page à ce jour (relu dans `pdf_graphics` 16.2.0).
const _permis = <String, String>{
  'ContentStreamParser':
      'lexique de flux (réexport de pdf_cos) : découpe, n\'exécute rien',
  'PdfFontInfo': 'chargement d\'une police (avances, contours), sans page',
  'PdfPath': 'contour de glyphe rendu par PdfFontInfo',
  'PdfMoveTo': 'segment de PdfPath',
  'PdfLineTo': 'segment de PdfPath',
  'PdfCubicTo': 'segment de PdfPath',
  'PdfClosePath': 'segment de PdfPath',
  // Seule exécution de page permise, dans `_extract` seulement : vérifié
  // par `pdf_extraction_apres_jugement_test.dart`.
  'PdfTextExtractor': 'extraction de texte, dans _extract seulement',
  // P2-1260 : résultat de l'extracteur, lu pour placer les tabulations.
  'PdfPageText': 'texte et fragments déjà extraits : données, n\'exécute rien',
  'PdfExtractedRun': 'fragment positionné : données, n\'exécute rien',
};

void main() {
  late Set<String> exportes;
  late Map<String, List<String>> utilises;

  setUpAll(() async {
    exportes = await _nomsExportes();
    utilises = _usages(exportes);
  });

  test('la liste des noms exportés est lue (garde non vide)', () {
    // Sans ces noms, la garde ne garderait rien.
    expect(exportes,
        containsAll(['PdfInterpreter', 'PdfTextExtractor', 'PdfDevice']));
    expect(exportes.length, greaterThan(100));
  });

  test('lib/ n\'emploie que des noms de pdf_graphics relus', () {
    final hors = {
      for (final e in utilises.entries)
        if (!_permis.containsKey(e.key)) e.key: e.value,
    };
    expect(hors.keys, isEmpty,
        reason: hors.entries
            .map((e) => '${e.key} : ${e.value.take(3).join(', ')}')
            .join('\n'));
  });

  test('pdf_graphics importé sans préfixe ni src/ dans lib/', () {
    // Un préfixe (`as g`) ferait lire `g.PdfInterpreter` comme un membre,
    // que la garde ne compte pas ; `src/` passerait sous la liste.
    final prefixe = RegExp(r'''package:pdf_graphics/[^'"]*['"]\s+as\s''');
    final imports = <String>[];
    for (final (chemin, n, ligne) in _lignes()) {
      if (ligne.contains('package:pdf_graphics/src/') ||
          prefixe.hasMatch(ligne)) {
        imports.add('$chemin:$n');
      }
    }
    expect(imports, isEmpty, reason: imports.join('\n'));
  });
}

/// Lignes de code de `lib/` (commentaires `//` exclus) : (chemin, numéro,
/// ligne).
Iterable<(String, int, String)> _lignes() sync* {
  for (final f in Directory('lib').listSync(recursive: true)) {
    if (f is! File || !f.path.endsWith('.dart')) continue;
    final lignes = f.readAsLinesSync();
    for (var i = 0; i < lignes.length; i++) {
      final l = lignes[i].trimLeft();
      if (l.startsWith('//')) continue;
      yield (f.path, i + 1, lignes[i]);
    }
  }
}

/// Nom exporté → emplacements dans `lib/` où il apparaît comme mot.
Map<String, List<String>> _usages(Set<String> noms) {
  final mot = RegExp(r'[A-Za-z_$][A-Za-z0-9_$]*');
  final usages = <String, List<String>>{};
  for (final (chemin, n, ligne) in _lignes()) {
    for (final m in mot.allMatches(ligne)) {
      final nom = m.group(0)!;
      // `.nom` est un membre, pas un nom de premier niveau du paquet.
      if (m.start > 0 && ligne[m.start - 1] == '.') continue;
      if (noms.contains(nom)) (usages[nom] ??= []).add('$chemin:$n');
    }
  }
  return usages;
}

/// Noms publics de premier niveau exportés par `package:pdf_graphics`,
/// lus dans ses sources (version fixée par le verrou du dépôt).
Future<Set<String>> _nomsExportes() async {
  final uri = await Isolate.resolvePackageUri(
      Uri.parse('package:pdf_graphics/pdf_graphics.dart'));
  if (uri == null) throw StateError('pdf_graphics introuvable');
  final racine = File.fromUri(uri).parent.path;
  final principal = File.fromUri(uri).readAsStringSync();
  final export = RegExp(r"export '([^']+)'(?:\s+(show|hide)\s+([^;]+))?;");
  final declaration = RegExp(
      r'^(?:(?:abstract|final|sealed|base|interface|mixin)\s+)*'
      r'(?:class|enum|mixin|typedef|extension\s+type|extension)\s+'
      r'([A-Za-z]\w*)',
      multiLine: true);
  // Fonction de premier niveau : nom en minuscule initiale, paramètres de
  // type éventuels, puis `(` (un type de retour générique comme `List<…>`
  // n'est pas un nom).
  final fonction = RegExp(
      r'^(?:[A-Za-z_][\w<>?, \[\]]*\s+)?([a-z]\w*)\s*(?:<[^>()]*>)?\s*\(',
      multiLine: true);
  final variable = RegExp(
      r'^(?:const|final|var|late)\s+(?:[\w<>?, ]+\s+)?([A-Za-z]\w*)\s*=',
      multiLine: true);
  const motsCles = {'if', 'for', 'while', 'switch', 'return', 'import'};
  final noms = <String>{};
  for (final m in export.allMatches(principal)) {
    final cible = m.group(1)!;
    final liste = m.group(3)?.split(',').map((s) => s.trim()).toSet();
    final Set<String> declares;
    if (cible.startsWith('package:')) {
      // Réexport d'un autre paquet : seuls les noms de `show` comptent.
      declares = m.group(2) == 'show' ? liste! : <String>{};
    } else {
      final source = File('$racine/$cible').readAsStringSync();
      declares = {
        for (final r in [declaration, fonction, variable])
          for (final d in r.allMatches(source)) d.group(1)!,
      }..removeWhere((d) => d.startsWith('_') || motsCles.contains(d));
      if (m.group(2) == 'show') declares.retainAll(liste!);
      if (m.group(2) == 'hide') declares.removeAll(liste!);
    }
    noms.addAll(declares);
  }
  return noms;
}
