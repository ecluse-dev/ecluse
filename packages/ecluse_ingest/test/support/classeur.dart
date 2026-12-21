import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

import '../zip_test_utils.dart';

/// Classeurs `.xlsx` fabriqués en mémoire pour les tests (P2-810). Contenus
/// inventés, aucun fichier réel.
const _tableur = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
const _paquet = 'http://schemas.openxmlformats.org/package/2006/relationships';
const _bureau =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';

/// Échappe un texte pour un contenu ou un attribut XML.
String xmlDe(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

/// Une feuille : [lignes] est le contenu de `<sheetData>`, [avant] et [apres]
/// ce qui l'entoure.
final class FeuilleTest {
  const FeuilleTest(this.lignes,
      {this.nom = 'F1', this.etat, this.avant = '', this.apres = ''});

  final String lignes;
  final String nom;
  final String? etat;
  final String avant;
  final String apres;

  String get xml => '<worksheet xmlns="$_tableur" xmlns:r="$_bureau">$avant'
      '<sheetData>$lignes</sheetData>$apres</worksheet>';
}

/// Parties d'un classeur, à modifier avant `buildStoredZip`. [formats] : le
/// style n + 1 porte le format n ; le style 0 est « General ».
Map<String, String> partiesClasseur(
  List<FeuilleTest> feuilles, {
  List<String> formats = const [],
  List<String> chaines = const [],
  String proprietes = '',
  String apresFeuilles = '',
}) =>
    {
      '[Content_Types].xml': '<Types/>',
      '_rels/.rels': '<Relationships xmlns="$_paquet"><Relationship Id="rId1" '
          'Type="$_bureau/officeDocument" Target="xl/workbook.xml"/>'
          '</Relationships>',
      'xl/workbook.xml': '<workbook xmlns="$_tableur" xmlns:r="$_bureau">'
          '<workbookPr$proprietes/><sheets>${[
        for (final (i, f) in feuilles.indexed)
          '<sheet name="${xmlDe(f.nom)}" sheetId="${i + 1}" r:id="rId$i"'
              '${f.etat == null ? '' : ' state="${f.etat}"'}/>',
      ].join()}</sheets>$apresFeuilles</workbook>',
      'xl/_rels/workbook.xml.rels': '<Relationships xmlns="$_paquet">${[
        for (final (i, _) in feuilles.indexed)
          '<Relationship Id="rId$i" Type="$_bureau/worksheet" '
              'Target="worksheets/sheet${i + 1}.xml"/>',
      ].join()}<Relationship Id="s" Type="$_bureau/styles" '
          'Target="styles.xml"/><Relationship Id="c" '
          'Type="$_bureau/sharedStrings" Target="/xl/sharedStrings.xml"/>'
          '</Relationships>',
      'xl/styles.xml': '<styleSheet xmlns="$_tableur"><numFmts>${[
        for (final (i, f) in formats.indexed)
          '<numFmt numFmtId="${164 + i}" formatCode="${xmlDe(f)}"/>',
      ].join()}</numFmts><cellXfs><xf numFmtId="0"/>${[
        for (final (i, _) in formats.indexed) '<xf numFmtId="${164 + i}"/>',
      ].join()}</cellXfs></styleSheet>',
      // Une chaîne commençant par « < » est du XML déjà écrit.
      'xl/sharedStrings.xml': '<sst xmlns="$_tableur">${[
        for (final c in chaines)
          c.startsWith('<') ? '<si>$c</si>' : '<si><t>${xmlDe(c)}</t></si>',
      ].join()}</sst>',
      for (final (i, f) in feuilles.indexed)
        'xl/worksheets/sheet${i + 1}.xml': f.xml,
    };

/// Classeur d'une seule feuille dont `<sheetData>` vaut [lignes].
List<int> classeur(
  String lignes, {
  List<String> formats = const [],
  List<String> chaines = const [],
  String avant = '',
  String apres = '',
  String proprietes = '',
}) =>
    buildStoredZip(partiesClasseur(
        [FeuilleTest(lignes, avant: avant, apres: apres)],
        formats: formats, chaines: chaines, proprietes: proprietes));

/// Cellule de texte écrite dans la feuille.
String texte(String ref, String valeur) =>
    '<c r="$ref" t="inlineStr"><is><t>${xmlDe(valeur)}</t></is></c>';

/// Cellule numérique ; [style] 0 est « General ».
String nombre(String ref, String valeur, [int style = 0]) =>
    '<c r="$ref" s="$style"><v>$valeur</v></c>';

/// Ligne [r] faite de [cellules].
String ligne(int r, List<String> cellules, [String attributs = '']) =>
    '<row r="$r"$attributs>${cellules.join()}</row>';

/// P2-829 : vérifie que l'avertissement des noms de feuilles compte bien les
/// en-têtes `Feuille n` du texte, en dernier, puis le retire : les tests d'un
/// autre sujet gardent ainsi leurs attentes, et chaque lecture le vérifie.
IngestedText sansAvertNomsDeFeuilles(IngestedText t) {
  final n = RegExp(r'^Feuille \d+$', multiLine: true).allMatches(t.text).length;
  final avert = [
    for (final a in t.warnings)
      if (a.startsWith('noms_de_feuilles_non_transmis')) a,
  ];
  expect(avert, n == 0 ? isEmpty : ['noms_de_feuilles_non_transmis:$n']);
  if (n > 0) expect(t.warnings.last, avert.single);
  return IngestedText(text: t.text, format: t.format, warnings: [
    for (final a in t.warnings)
      if (!avert.contains(a)) a
  ]);
}
