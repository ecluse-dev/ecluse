// Génère les deux classeurs d'exemple de la démo (P2-831, décision 229) :
// `exemples/classeur_exemple.xlsx` et `exemples/classeur_exemple.ods`.
//
// Usage, depuis `packages/ecluse_demo` :
//   dart run tool/generer_classeur_exemple.dart
//
// Pourquoi un script : un fichier binaire versionné sans sa source ne se relit
// pas. Ici, les octets sont une fonction pure du contenu ci-dessous : aucune
// horloge, aucun aléa, ni propriété d'auteur (le ZIP écrit toujours la date
// du 1er janvier 1980). Le test `classeur_exemple_test.dart` relance la
// génération et exige les mêmes octets que les fichiers versionnés.
//
// Données inventées seulement : noms et prénoms fictifs, NIR dont la clé est
// calculée ici (jamais copiée d'une source), téléphone de la plage fictive
// 06 39 98 xx xx. Le classeur montre quatre choses : une feuille masquée
// signalée, un zéro de tête rattrapé, une date de naissance et un NIR masqués.
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/src/zip_stocke.dart';

/// Dossier des fichiers versionnés, relatif à `packages/ecluse_demo`.
const dossierExemples = 'exemples';

/// Lignes du tableau lu : en-têtes puis deux personnes inventées.
const _entetes = ['Nom', 'Prénom', 'Date de naissance', 'NIR', 'Téléphone'];

/// Clé d'un NIR de 13 chiffres : 97 − (n mod 97).
String _nir(String treize) {
  final cle = 97 - (BigInt.parse(treize) % BigInt.from(97)).toInt();
  return '$treize${cle.toString().padLeft(2, '0')}';
}

/// Personnes inventées : nom, prénom, jour de naissance (n° de série du
/// tableur ; 18334 = 12/03/1950, 22 000 = 18/11/1960), NIR, téléphone sans le
/// zéro de tête (le tableur l'a perdu, c'est le cas montré).
final _personnes = [
  ('Marnaval', 'Ysolde', 18334, _nir('2500325056123'), '639980412'),
  ('Quetrouvin', 'Aurèle', 22000, _nir('1601125056045'), '639981507'),
];

/// Contenu d'une feuille masquée : une note qui ne doit jamais sortir.
const _noteMasquee = 'Note privée : famille Torvalenque, ne pas diffuser';

String _echappe(String s) =>
    s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');

// --- .xlsx ------------------------------------------------------------------

const _x = 'http://schemas.openxmlformats.org';
const _r = '$_x/officeDocument/2006/relationships';
const _m = '$_x/spreadsheetml/2006/main';

String _texteXlsx(String ref, String v) =>
    '<c r="$ref" t="inlineStr"><is><t>${_echappe(v)}</t></is></c>';

/// Octets du `.xlsx` d'exemple.
List<int> classeurXlsx() {
  const colonnes = 'ABCDE';
  final lignes = StringBuffer('<row r="1">');
  for (var i = 0; i < _entetes.length; i++) {
    lignes.write(_texteXlsx('${colonnes[i]}1', _entetes[i]));
  }
  lignes.write('</row>');
  for (var i = 0; i < _personnes.length; i++) {
    final (nom, prenom, jour, nir, tel) = _personnes[i];
    final n = i + 2;
    lignes
      ..write('<row r="$n">')
      ..write(_texteXlsx('A$n', nom))
      ..write(_texteXlsx('B$n', prenom))
      ..write('<c r="C$n" s="1"><v>$jour</v></c>')
      ..write(_texteXlsx('D$n', nir))
      ..write('<c r="E$n"><v>$tel</v></c>')
      ..write('</row>');
  }
  return ecritZipStocke({
    '[Content_Types].xml': _octets('<Types/>'),
    '_rels/.rels':
        _octets('<Relationships xmlns="$_x/package/2006/relationships">'
            '<Relationship Id="a" Type="$_r/officeDocument" '
            'Target="xl/workbook.xml"/></Relationships>'),
    'xl/workbook.xml': _octets('<workbook xmlns="$_m" xmlns:r="$_r"><sheets>'
        '<sheet name="Suivi" sheetId="1" r:id="r1"/>'
        '<sheet name="Notes" sheetId="2" r:id="r2" state="hidden"/>'
        '</sheets></workbook>'),
    'xl/_rels/workbook.xml.rels':
        _octets('<Relationships xmlns="$_x/package/2006/relationships">'
            '<Relationship Id="r1" Type="$_r/worksheet" '
            'Target="worksheets/sheet1.xml"/>'
            '<Relationship Id="r2" Type="$_r/worksheet" '
            'Target="worksheets/sheet2.xml"/>'
            '<Relationship Id="s" Type="$_r/styles" Target="styles.xml"/>'
            '</Relationships>'),
    // Style 1 : date jj/mm/aaaa.
    'xl/styles.xml': _octets('<styleSheet xmlns="$_m"><numFmts>'
        '<numFmt numFmtId="164" formatCode="dd/mm/yyyy"/></numFmts>'
        '<cellXfs><xf numFmtId="0"/><xf numFmtId="164"/></cellXfs>'
        '</styleSheet>'),
    'xl/worksheets/sheet1.xml': _octets('<worksheet xmlns="$_m"><sheetData>'
        '$lignes</sheetData></worksheet>'),
    'xl/worksheets/sheet2.xml': _octets('<worksheet xmlns="$_m"><sheetData>'
        '<row r="1">${_texteXlsx('A1', _noteMasquee)}</row>'
        '</sheetData></worksheet>'),
  });
}

// --- .ods -------------------------------------------------------------------

const _odf = 'urn:oasis:names:tc:opendocument:xmlns';

String _texteOds(String v) => '<table:table-cell office:value-type="string">'
    '<text:p>${_echappe(v)}</text:p></table:table-cell>';

/// Octets du `.ods` d'exemple : mêmes lignes, même feuille masquée.
List<int> classeurOds() {
  final lignes = StringBuffer('<table:table-row>');
  for (final e in _entetes) {
    lignes.write(_texteOds(e));
  }
  lignes.write('</table:table-row>');
  for (final (nom, prenom, jour, nir, tel) in _personnes) {
    // 25569 = jour 0 du calendrier Unix dans les n° de série.
    final date = DateTime.utc(1970).add(Duration(days: jour - 25569));
    final iso = date.toIso8601String().substring(0, 10);
    // Comme un tableur : le paragraphe porte l'affichage de la case.
    final affiche = '${iso.substring(8)}/${iso.substring(5, 7)}/'
        '${iso.substring(0, 4)}';
    lignes
      ..write('<table:table-row>')
      ..write(_texteOds(nom))
      ..write(_texteOds(prenom))
      ..write('<table:table-cell office:value-type="date" '
          'office:date-value="$iso"><text:p>$affiche</text:p>'
          '</table:table-cell>')
      ..write(_texteOds(nir))
      ..write('<table:table-cell office:value-type="float" '
          'office:value="$tel"><text:p>$tel</text:p></table:table-cell>')
      ..write('</table:table-row>');
  }
  return ecritZipStocke({
    'mimetype': _octets('application/vnd.oasis.opendocument.spreadsheet'),
    'META-INF/manifest.xml': _octets('<manifest:manifest xmlns:manifest="m"/>'),
    'content.xml': _octets('<office:document-content '
        'xmlns:office="$_odf:office:1.0" xmlns:table="$_odf:table:1.0" '
        'xmlns:text="$_odf:text:1.0" xmlns:style="$_odf:style:1.0">'
        '<office:automatic-styles>'
        '<style:style style:name="ta2" style:family="table">'
        '<style:table-properties table:display="false"/></style:style>'
        '</office:automatic-styles>'
        '<office:body><office:spreadsheet>'
        '<table:table table:name="Suivi">$lignes</table:table>'
        '<table:table table:name="Notes" table:style-name="ta2">'
        '<table:table-row>${_texteOds(_noteMasquee)}</table:table-row>'
        '</table:table></office:spreadsheet></office:body>'
        '</office:document-content>'),
  });
}

List<int> _octets(String s) => utf8.encode(s);

void main() {
  Directory(dossierExemples).createSync(recursive: true);
  File('$dossierExemples/classeur_exemple.xlsx')
      .writeAsBytesSync(classeurXlsx());
  File('$dossierExemples/classeur_exemple.ods').writeAsBytesSync(classeurOds());
  stdout.writeln('Classeurs d\'exemple écrits dans $dossierExemples/.');
}
